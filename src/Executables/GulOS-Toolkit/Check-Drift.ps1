# GulOS Toolkit - Post-Windows Update Drift Check & Re-apply
# Pass -CheckOnly for strictly read-only inspection (zero writes).

param(
    [switch]$CheckOnly,
    [switch]$Reapply,
    [switch]$Quiet,
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'

$expectedReg = @(
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'AllowTelemetry'; Type = 'DWord'; Value = 0 },
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\SQMClient\Windows'; Name = 'CEIPEnable'; Type = 'DWord'; Value = 0 },
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Name = 'AITEnable'; Type = 'DWord'; Value = 0 },
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat'; Name = 'DisableInventory'; Type = 'DWord'; Value = 1 },
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableWindowsConsumerFeatures'; Type = 'DWord'; Value = 1 },
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo'; Name = 'DisabledByGroupPolicy'; Type = 'DWord'; Value = 1 },
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient'; Name = 'EnableMulticast'; Type = 'DWord'; Value = 0 },
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'ExcludeWUDriversInQualityUpdate'; Type = 'DWord'; Value = 1 },
    @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching'; Name = 'SearchOrderConfig'; Type = 'DWord'; Value = 0 },
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization'; Name = 'DODownloadMode'; Type = 'DWord'; Value = 0 },
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'; Name = 'TurnOffWindowsCopilot'; Type = 'DWord'; Value = 1 },
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name = 'DisableAIDataAnalysis'; Type = 'DWord'; Value = 1 },
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name = 'AllowRecallEnablement'; Type = 'DWord'; Value = 0 },
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarDa'; Type = 'DWord'; Value = 0 },
    @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters'; Name = 'SMB1'; Type = 'DWord'; Value = 0 }
)

# Toggle-WUDrivers writes an explicit 0 when the user allows driver updates: that is a choice, not a drift
$driversAllowed = (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -Name 'ExcludeWUDriversInQualityUpdate' -ErrorAction SilentlyContinue).ExcludeWUDriversInQualityUpdate -eq 0
if ($driversAllowed) {
    $expectedReg = @($expectedReg | Where-Object { @('ExcludeWUDriversInQualityUpdate', 'SearchOrderConfig') -notcontains $_.Name })
}

$expectedSvc = @(
    @{ Name = 'DiagTrack'; StartMode = 'Disabled'; StartupType = 'Disabled' },
    @{ Name = 'dmwappushservice'; StartMode = 'Disabled'; StartupType = 'Disabled' },
    @{ Name = 'MapsBroker'; StartMode = 'Disabled'; StartupType = 'Disabled' },
    @{ Name = 'RetailDemo'; StartMode = 'Disabled'; StartupType = 'Disabled' },
    @{ Name = 'RemoteRegistry'; StartMode = 'Disabled'; StartupType = 'Disabled' },
    @{ Name = 'WerSvc'; StartMode = 'Manual'; StartupType = 'Manual' }
)

$regDrift = @()
foreach ($r in $expectedReg) {
    $cur = $null
    if (Test-Path -LiteralPath $r.Path) {
        $cur = (Get-ItemProperty -LiteralPath $r.Path -Name $r.Name -ErrorAction SilentlyContinue).($r.Name)
    }
    if ($null -eq $cur -or ([string]$cur -ne [string]$r.Value)) {
        $regDrift += [PSCustomObject]@{ Spec = $r; Current = if ($null -eq $cur) { 'NotSet' } else { $cur } }
    }
}

$svcDrift = @()
$svcFilter = ($expectedSvc | ForEach-Object { "Name='$($_.Name)'" }) -join ' OR '
$svcRows = @{}
try {
    foreach ($row in @(Get-CimInstance -ClassName Win32_Service -Filter $svcFilter -ErrorAction Stop)) {
        $svcRows[$row.Name] = $row
    }
} catch { }
foreach ($s in $expectedSvc) {
    if ($svcRows.ContainsKey($s.Name)) {
        $curMode = $svcRows[$s.Name].StartMode
        if ($curMode -ne $s.StartMode) {
            $svcDrift += [PSCustomObject]@{ Spec = $s; Current = $curMode }
        }
    }
}

$totalDrift = $regDrift.Count + $svcDrift.Count
if (-not $Quiet) {
    Write-Host ''
    Write-Host '--- GulOS Drift Check (Post-Windows Update) ---' -ForegroundColor Cyan
    Write-Host ("Registry checks : {0} ok / {1} drifted" -f ($expectedReg.Count - $regDrift.Count), $regDrift.Count)
    Write-Host ("Service checks  : {0} ok / {1} drifted" -f ($expectedSvc.Count - $svcDrift.Count), $svcDrift.Count)
    if ($driversAllowed) { Write-Host 'Driver updates  : allowed by you in the Toolkit, not checked' }
    if ($regDrift.Count -gt 0) {
        Write-Host "`nDrifted registry values:" -ForegroundColor Yellow
        foreach ($d in $regDrift) {
            Write-Host ("  - {0}\{1}: current={2}, expected={3}" -f $d.Spec.Path, $d.Spec.Name, $d.Current, $d.Spec.Value)
        }
    }
    if ($svcDrift.Count -gt 0) {
        Write-Host "`nDrifted services:" -ForegroundColor Yellow
        foreach ($d in $svcDrift) {
            Write-Host ("  - {0}: current={1}, expected={2}" -f $d.Spec.Name, $d.Current, $d.Spec.StartMode)
        }
    }
    if ($totalDrift -eq 0) {
        Write-Host "`nNo drift detected. GulOS base settings are intact." -ForegroundColor Green
    }
}

if ($CheckOnly) {
    exit 0
}

$failed = 0
if ($totalDrift -gt 0) {
    $doReapply = $false
    if ($Reapply) {
        $doReapply = $true
    } elseif (-not $NoPrompt) {
        $ans = Read-Host "`nPress [R] to re-apply drifted base settings, or Enter to cancel"
        $doReapply = ($ans.Trim().ToUpperInvariant() -eq 'R')
    }
    if ($doReapply) {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        $pr = New-Object Security.Principal.WindowsPrincipal($id)
        if (-not $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
            Write-Host 'Administrator privileges required to re-apply settings.' -ForegroundColor Red
            $failed = $totalDrift
        } else {
            foreach ($d in $regDrift) {
                try {
                    if (-not (Test-Path -LiteralPath $d.Spec.Path)) { New-Item -Path $d.Spec.Path -Force -ErrorAction Stop | Out-Null }
                    New-ItemProperty -LiteralPath $d.Spec.Path -Name $d.Spec.Name -PropertyType $d.Spec.Type -Value $d.Spec.Value -Force -ErrorAction Stop | Out-Null
                } catch {
                    $failed++
                    Write-Host ("  FAILED {0}\{1}: {2}" -f $d.Spec.Path, $d.Spec.Name, $_.Exception.Message) -ForegroundColor Yellow
                }
            }
            foreach ($d in $svcDrift) {
                try {
                    Set-Service -Name $d.Spec.Name -StartupType $d.Spec.StartupType -ErrorAction Stop
                    if ($d.Spec.StartupType -eq 'Disabled') { Stop-Service -Name $d.Spec.Name -Force -ErrorAction Stop }
                } catch {
                    $failed++
                    Write-Host ("  FAILED service {0}: {1}" -f $d.Spec.Name, $_.Exception.Message) -ForegroundColor Yellow
                }
            }
            Write-Host ("Re-applied {0} of {1} drifted setting(s)." -f ($totalDrift - $failed), $totalDrift) -ForegroundColor $(if ($failed -gt 0) { 'Yellow' } else { 'Green' })
        }
    }
}

if (-not $Quiet -and -not $NoPrompt) {
    Read-Host 'Press Enter to continue' | Out-Null
}
if ($failed -gt 0) { exit 1 }
exit 0
