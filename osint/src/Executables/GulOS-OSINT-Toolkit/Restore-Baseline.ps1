# GulOS OSINT Toolkit - Full Baseline Restore
# Reads C:\ProgramData\GulOS-OSINT\Backups\baseline\ and safely reverts changes.

param(
    [ValidateSet('', 'All', 'KillSwitch', 'Mac', 'Timezone', 'Dns', 'NetProfiles', 'System', 'Appearance', 'SystemRestore')][string]$Action = '',
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'
$baselineDir = 'C:\ProgramData\GulOS-OSINT\Backups\baseline'
$classRoot = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}'

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$p = New-Object Security.Principal.WindowsPrincipal($id)
if (-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Output 'Administrator privileges required.'
    if (-not $NoPrompt) { Read-Host 'Press Enter to continue' | Out-Null }
    exit 1
}

function ConvertTo-RegDWordInt32 {
    param([Parameter(Mandatory = $true)]$Value)
    $raw = [int64]$Value
    $u32 = [uint32]($raw -band 0xFFFFFFFFL)
    return [BitConverter]::ToInt32([BitConverter]::GetBytes($u32), 0)
}

function Restore-KillSwitch {
    $rules = @(Get-NetFirewallRule -DisplayName 'GulOS-OSINT-KS-*' -ErrorAction SilentlyContinue)
    foreach ($r in $rules) { Remove-NetFirewallRule -Name $r.Name -ErrorAction SilentlyContinue }
    $ksState = 'C:\ProgramData\GulOS-OSINT\Backups\killswitch-state.json'
    if (Test-Path -LiteralPath $ksState) {
        try {
            $saved = Get-Content -LiteralPath $ksState -Raw | ConvertFrom-Json
            foreach ($row in $saved) {
                if ($row.DefaultOutboundAction -in @('Allow', 'Block', 'NotConfigured')) {
                    Set-NetFirewallProfile -Name $row.Name -DefaultOutboundAction $row.DefaultOutboundAction -ErrorAction SilentlyContinue
                }
            }
        } catch {
            Set-NetFirewallProfile -Profile Domain, Private, Public -DefaultOutboundAction Allow -ErrorAction SilentlyContinue
        }
        Remove-Item -LiteralPath $ksState -Force -ErrorAction SilentlyContinue
    } else {
        Set-NetFirewallProfile -Profile Domain, Private, Public -DefaultOutboundAction Allow -ErrorAction SilentlyContinue
    }
    Write-Host ("  Removed {0} Kill-Switch rule(s) and restored DefaultOutboundAction." -f $rules.Count) -ForegroundColor Green
}

function Restore-Mac {
    $file = Join-Path $baselineDir 'mac.json'
    if (-not (Test-Path -LiteralPath $file)) { Write-Host 'mac.json not found in baseline.' -ForegroundColor Yellow; return }
    $items = Get-Content -LiteralPath $file -Raw | ConvertFrom-Json
    foreach ($m in $items) {
        if ([string]::IsNullOrWhiteSpace($m.ClassSubKey)) { continue }
        $keyPath = Join-Path $classRoot $m.ClassSubKey
        if (-not (Test-Path -LiteralPath $keyPath)) { continue }
        if ([string]::IsNullOrWhiteSpace($m.OriginalNetworkAddress)) {
            Remove-ItemProperty -LiteralPath $keyPath -Name 'NetworkAddress' -ErrorAction SilentlyContinue
        } else {
            New-ItemProperty -LiteralPath $keyPath -Name 'NetworkAddress' -PropertyType String -Value $m.OriginalNetworkAddress -Force | Out-Null
        }
        if (-not [string]::IsNullOrWhiteSpace($m.Name)) {
            Restart-NetAdapter -Name $m.Name -Confirm:$false -ErrorAction SilentlyContinue
        }
        Write-Host ("  Restored MAC config for {0} (origin: {1})" -f $m.Name, $m.OriginalMacAddress) -ForegroundColor Green
    }
}

function Restore-Timezone {
    $file = Join-Path $baselineDir 'timezone.json'
    if (-not (Test-Path -LiteralPath $file)) { Write-Host 'timezone.json not found.' -ForegroundColor Yellow; return }
    $tz = Get-Content -LiteralPath $file -Raw | ConvertFrom-Json
    if (-not [string]::IsNullOrWhiteSpace($tz.Id)) {
        Set-TimeZone -Id $tz.Id -ErrorAction SilentlyContinue
        Write-Host ("  Restored timezone: {0}" -f $tz.Id) -ForegroundColor Green
    }
}

function Restore-NetProfiles {
    $file = Join-Path $baselineDir 'netprofiles.json'
    if (-not (Test-Path -LiteralPath $file)) { Write-Host 'netprofiles.json not found.' -ForegroundColor Yellow; return }
    $items = Get-Content -LiteralPath $file -Raw | ConvertFrom-Json
    foreach ($np in $items) {
        if ($np.NetworkCategory -in @('Public', 'Private')) {
            Set-NetConnectionProfile -InterfaceIndex ([int]$np.InterfaceIndex) -NetworkCategory $np.NetworkCategory -ErrorAction SilentlyContinue
            Write-Host ("  Restored profile on {0} -> {1}" -f $np.InterfaceAlias, $np.NetworkCategory) -ForegroundColor Green
        }
    }
}

function Restore-Dns {
    $file = Join-Path $baselineDir 'dns.json'
    if (-not (Test-Path -LiteralPath $file)) { Write-Host 'dns.json not found.' -ForegroundColor Yellow; return }
    $items = Get-Content -LiteralPath $file -Raw | ConvertFrom-Json
    foreach ($d in $items) {
        $ad = Get-NetAdapter -InterfaceIndex ([int]$d.InterfaceIndex) -ErrorAction SilentlyContinue
        if ($null -eq $ad) { continue }
        if ([string]::IsNullOrWhiteSpace([string]$d.StaticNameServerV4)) {
            Set-DnsClientServerAddress -InterfaceIndex $ad.ifIndex -ResetServerAddresses -ErrorAction SilentlyContinue
            Write-Host ("  Reset DNS to DHCP on {0}" -f $ad.Name) -ForegroundColor Green
        } else {
            $servers = @($d.StaticNameServerV4 -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' })
            if (-not [string]::IsNullOrWhiteSpace([string]$d.StaticNameServerV6)) {
                $servers += @($d.StaticNameServerV6 -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' })
            }
            if ($servers.Count -gt 0) {
                Set-DnsClientServerAddress -InterfaceIndex $ad.ifIndex -ServerAddresses $servers -ErrorAction SilentlyContinue
                Write-Host ("  Restored static DNS on {0}" -f $ad.Name) -ForegroundColor Green
            }
        }
    }
}

function Restore-Services {
    $file = Join-Path $baselineDir 'services.json'
    if (-not (Test-Path -LiteralPath $file)) { return }
    foreach ($s in (Get-Content -LiteralPath $file -Raw | ConvertFrom-Json)) {
        $st = switch ($s.StartMode) { 'Auto' { 'Automatic' } 'Manual' { 'Manual' } 'Disabled' { 'Disabled' } default { 'Manual' } }
        Set-Service -Name $s.Name -StartupType $st -ErrorAction SilentlyContinue
        if ($s.State -eq 'Running') { Start-Service -Name $s.Name -ErrorAction SilentlyContinue }
        Write-Host ("  Restored service {0} -> {1}" -f $s.Name, $st) -ForegroundColor Green
    }
}

function Restore-Tasks {
    $file = Join-Path $baselineDir 'tasks.json'
    if (-not (Test-Path -LiteralPath $file)) { return }
    foreach ($t in (Get-Content -LiteralPath $file -Raw | ConvertFrom-Json)) {
        if ($t.State -eq 'Disabled') { Disable-ScheduledTask -TaskPath $t.TaskPath -TaskName $t.TaskName -ErrorAction SilentlyContinue | Out-Null }
        else { Enable-ScheduledTask -TaskPath $t.TaskPath -TaskName $t.TaskName -ErrorAction SilentlyContinue | Out-Null }
    }
    Write-Host '  Restored baseline scheduled tasks.' -ForegroundColor Green
}

function Restore-Registry {
    $regDir = Join-Path $baselineDir 'registry'
    if (Test-Path -LiteralPath $regDir) {
        Get-ChildItem -LiteralPath $regDir -Filter '*.reg' | ForEach-Object {
            & reg.exe import $_.FullName | Out-Null
        }
        Write-Host '  Re-imported baseline .reg exports.' -ForegroundColor Green
    }
    $mf = Join-Path $baselineDir 'registry-manifest.json'
    if (Test-Path -LiteralPath $mf) {
        foreach ($entry in (Get-Content -LiteralPath $mf -Raw | ConvertFrom-Json)) {
            if ($entry.Existed -eq $false -and $entry.IsPolicyKey -eq $true -and ($entry.Path -like 'HKLM\SOFTWARE\Policies\*')) {
                $ps = $entry.Path -replace '^HKLM\\', 'HKLM:\'
                if (Test-Path -LiteralPath $ps) {
                    Remove-Item -LiteralPath $ps -Recurse -Force -ErrorAction SilentlyContinue
                    Write-Host ("  Removed added policy key: {0}" -f $entry.Path) -ForegroundColor Green
                }
            }
        }
    }
}

function Restore-Appearance {
    $file = Join-Path $baselineDir 'appearance.json'
    if (-not (Test-Path -LiteralPath $file)) { Write-Host 'appearance.json not found in baseline.' -ForegroundColor Yellow; return }
    $ap = Get-Content -LiteralPath $file -Raw | ConvertFrom-Json
    $rootUser = if (-not [string]::IsNullOrWhiteSpace($ap.UserSid) -and (Test-Path -LiteralPath ("Registry::HKEY_USERS\{0}" -f $ap.UserSid))) {
        "Registry::HKEY_USERS\{0}" -f $ap.UserSid
    } else { 'HKCU:' }

    if (-not [string]::IsNullOrWhiteSpace($ap.WallPaper)) {
        $deskKey = Join-Path $rootUser 'Control Panel\Desktop'
        if (Test-Path -LiteralPath $deskKey) {
            Set-ItemProperty -LiteralPath $deskKey -Name 'WallPaper' -Value $ap.WallPaper -ErrorAction SilentlyContinue
            if ($null -ne $ap.WallpaperStyle) { Set-ItemProperty -LiteralPath $deskKey -Name 'WallpaperStyle' -Value $ap.WallpaperStyle -ErrorAction SilentlyContinue }
            if ($null -ne $ap.TileWallpaper) { Set-ItemProperty -LiteralPath $deskKey -Name 'TileWallpaper' -Value $ap.TileWallpaper -ErrorAction SilentlyContinue }
        }
    }
    $persKey = Join-Path $rootUser 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
    if (Test-Path -LiteralPath $persKey) {
        if ($null -ne $ap.AppsUseLightTheme) { New-ItemProperty -LiteralPath $persKey -Name 'AppsUseLightTheme' -PropertyType DWord -Value ([int]$ap.AppsUseLightTheme) -Force -ErrorAction SilentlyContinue | Out-Null }
        if ($null -ne $ap.SystemUsesLightTheme) { New-ItemProperty -LiteralPath $persKey -Name 'SystemUsesLightTheme' -PropertyType DWord -Value ([int]$ap.SystemUsesLightTheme) -Force -ErrorAction SilentlyContinue | Out-Null }
    }
    if ($null -ne $ap.AccentColor) {
        $accInt = ConvertTo-RegDWordInt32 -Value $ap.AccentColor
        $dwmKey = Join-Path $rootUser 'Software\Microsoft\Windows\DWM'
        if (Test-Path -LiteralPath $dwmKey) { New-ItemProperty -LiteralPath $dwmKey -Name 'AccentColor' -PropertyType DWord -Value $accInt -Force -ErrorAction SilentlyContinue | Out-Null }
        $accKey = Join-Path $rootUser 'Software\Microsoft\Windows\CurrentVersion\Explorer\Accent'
        if (Test-Path -LiteralPath $accKey) { New-ItemProperty -LiteralPath $accKey -Name 'AccentColorMenu' -PropertyType DWord -Value $accInt -Force -ErrorAction SilentlyContinue | Out-Null }
    }
    if ($null -ne $ap.ColorizationColor) {
        $colInt = ConvertTo-RegDWordInt32 -Value $ap.ColorizationColor
        $dwmKey = Join-Path $rootUser 'Software\Microsoft\Windows\DWM'
        if (Test-Path -LiteralPath $dwmKey) { New-ItemProperty -LiteralPath $dwmKey -Name 'ColorizationColor' -PropertyType DWord -Value $colInt -Force -ErrorAction SilentlyContinue | Out-Null }
    }
    $cspKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP'
    if ([string]::IsNullOrWhiteSpace($ap.LockScreenImagePath)) {
        if (Test-Path -LiteralPath $cspKey) {
            Remove-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImagePath' -ErrorAction SilentlyContinue
            Remove-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImageUrl' -ErrorAction SilentlyContinue
            Remove-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImageStatus' -ErrorAction SilentlyContinue
        }
    } else {
        if (-not (Test-Path -LiteralPath $cspKey)) { New-Item -Path $cspKey -Force | Out-Null }
        New-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImagePath' -PropertyType String -Value $ap.LockScreenImagePath -Force -ErrorAction SilentlyContinue | Out-Null
        New-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImageUrl' -PropertyType String -Value $ap.LockScreenImagePath -Force -ErrorAction SilentlyContinue | Out-Null
        New-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImageStatus' -PropertyType DWord -Value 1 -Force -ErrorAction SilentlyContinue | Out-Null
    }
    if (@($ap.PSObject.Properties.Name) -contains 'TaskbarEndTask') {
        $tbDevKey = Join-Path $rootUser 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings'
        if ($null -eq $ap.TaskbarEndTask) {
            if (Test-Path -LiteralPath $tbDevKey) {
                Remove-ItemProperty -LiteralPath $tbDevKey -Name 'TaskbarEndTask' -ErrorAction SilentlyContinue
            }
        } else {
            if (-not (Test-Path -LiteralPath $tbDevKey)) { New-Item -Path $tbDevKey -Force | Out-Null }
            $endTaskInt = ConvertTo-RegDWordInt32 -Value $ap.TaskbarEndTask
            New-ItemProperty -LiteralPath $tbDevKey -Name 'TaskbarEndTask' -PropertyType DWord -Value $endTaskInt -Force -ErrorAction SilentlyContinue | Out-Null
        }
    }
    Write-Host '  Restored appearance baseline.' -ForegroundColor Green
}

if (-not [string]::IsNullOrWhiteSpace($Action)) {
    switch ($Action) {
        'All'           { Restore-KillSwitch; Restore-Mac; Restore-Timezone; Restore-NetProfiles; Restore-Dns; Restore-Services; Restore-Tasks; Restore-Registry; Restore-Appearance }
        'KillSwitch'    { Restore-KillSwitch }
        'Mac'           { Restore-Mac }
        'Timezone'      { Restore-Timezone }
        'Dns'           { Restore-Dns }
        'NetProfiles'   { Restore-NetProfiles }
        'System'        { Restore-Services; Restore-Tasks; Restore-Registry }
        'Appearance'    { Restore-Appearance }
        'SystemRestore' { Start-Process rstrui.exe; Write-Output 'Launched Windows System Restore (rstrui.exe).' }
    }
    exit 0
}

Write-Host ''
Write-Host '--- GulOS OSINT Baseline Restore ---' -ForegroundColor Cyan
Write-Host ("Baseline path: {0}" -f $baselineDir)
Write-Host '  1. Restore ALL (Kill-Switch, MAC, TZ, Profiles, DNS, Services, Tasks, Registry, Appearance)'
Write-Host '  2. Remove Kill-Switch rules only'
Write-Host '  3. Restore original hardware MACs only'
Write-Host '  4. Restore original timezone only'
Write-Host '  5. Restore DNS settings only'
Write-Host '  6. Restore network profiles only'
Write-Host '  7. Restore services, tasks & registry only'
Write-Host '  8. Restore appearance only (wallpaper / theme / accent / lockscreen)'
Write-Host '  9. Launch Windows System Restore (rstrui.exe)'
Write-Host '  0. Back'
$c = Read-Host 'Select'

switch ($c) {
    '1' { Restore-KillSwitch; Restore-Mac; Restore-Timezone; Restore-NetProfiles; Restore-Dns; Restore-Services; Restore-Tasks; Restore-Registry; Restore-Appearance }
    '2' { Restore-KillSwitch }
    '3' { Restore-Mac }
    '4' { Restore-Timezone }
    '5' { Restore-Dns }
    '6' { Restore-NetProfiles }
    '7' { Restore-Services; Restore-Tasks; Restore-Registry }
    '8' { Restore-Appearance }
    '9' { Start-Process rstrui.exe }
    default { }
}

Read-Host 'Press Enter to continue' | Out-Null
