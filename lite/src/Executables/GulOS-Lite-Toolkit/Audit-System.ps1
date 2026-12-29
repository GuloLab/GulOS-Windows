# GulOS Lite Toolkit - Read-only System Audit (JSON contract)

param(
    [string]$OutputPath = '',
    [switch]$Quiet,
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'
. (Join-Path (Split-Path -Path $MyInvocation.MyCommand.Path -Parent) 'Toolkit-Common.ps1')

$osInfo = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction SilentlyContinue
$cpuInfo = Get-CimInstance -ClassName Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
$diskInfo = Get-CimInstance -ClassName Win32_LogicalDisk -Filter ("DeviceID='{0}'" -f $env:SystemDrive) -ErrorAction SilentlyContinue

$mp = $null
try { $mp = Get-MpComputerStatus -ErrorAction Stop } catch { }

$fw = @{}
try {
    foreach ($p in (Get-NetFirewallProfile -ErrorAction Stop)) {
        $fw[$p.Name] = [bool]$p.Enabled
    }
} catch { }

$uac = (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -Name 'EnableLUA' -ErrorAction SilentlyContinue).EnableLUA
$dg = Get-CimInstance -Namespace 'root\Microsoft\Windows\DeviceGuard' -ClassName Win32_DeviceGuard -ErrorAction SilentlyContinue
$vbsReg = (Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard' -Name 'EnableVirtualizationBasedSecurity' -ErrorAction SilentlyContinue).EnableVirtualizationBasedSecurity
$hvciReg = (Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' -Name 'Enabled' -ErrorAction SilentlyContinue).Enabled

$allowTel = (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' -Name 'AllowTelemetry' -ErrorAction SilentlyContinue).AllowTelemetry
$wuExcl = (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -Name 'ExcludeWUDriversInQualityUpdate' -ErrorAction SilentlyContinue).ExcludeWUDriversInQualityUpdate
$doMode = (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' -Name 'DODownloadMode' -ErrorAction SilentlyContinue).DODownloadMode

$totalMb = if ($osInfo) { [math]::Round($osInfo.TotalVisibleMemorySize / 1KB, 0) } else { 0 }
$usedMb = if ($osInfo) { [math]::Round(($osInfo.TotalVisibleMemorySize - $osInfo.FreePhysicalMemory) / 1KB, 0) } else { 0 }
$freeGb = if ($diskInfo) { [math]::Round($diskInfo.FreeSpace / 1GB, 2) } else { 0.0 }
$totalGb = if ($diskInfo) { [math]::Round($diskInfo.Size / 1GB, 2) } else { 0.0 }
$plan = ((& powercfg.exe /getactivescheme 2>&1) -join ' ').Trim()

$vfx = (Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' -Name 'VisualFXSetting' -ErrorAction SilentlyContinue).VisualFXSetting
$transp = (Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name 'EnableTransparency' -ErrorAction SilentlyContinue).EnableTransparency

$svcNames = @('DiagTrack', 'dmwappushservice', 'MapsBroker', 'RetailDemo', 'RemoteRegistry', 'WerSvc', 'WSearch', 'SysMain', 'Spooler', 'bthserv')
$svcStates = @()
foreach ($n in $svcNames) {
    $s = Get-Service -Name $n -ErrorAction SilentlyContinue
    if ($null -ne $s) {
        $svcStates += [PSCustomObject]@{ Name = $n; Status = [string]$s.Status; StartType = [string]$s.StartType }
    }
}

$audit = [PSCustomObject]@{
    Timestamp = (Get-Date -Format 'o')
    OS = [PSCustomObject]@{
        Caption      = if ($osInfo) { [string]$osInfo.Caption } else { 'Unknown' }
        BuildNumber  = Get-LiteBuildNumber
        Architecture = if ($osInfo) { [string]$osInfo.OSArchitecture } else { 'Unknown' }
        CPU          = if ($cpuInfo) { [string]$cpuInfo.Name } else { 'Unknown' }
    }
    Security = [PSCustomObject]@{
        DefenderRealTimeEnabled  = if ($mp) { [bool]$mp.RealTimeProtectionEnabled } else { $null }
        DefenderAntivirusEnabled = if ($mp) { [bool]$mp.AntivirusEnabled } else { $null }
        FirewallDomain           = $fw['Domain']
        FirewallPrivate          = $fw['Private']
        FirewallPublic           = $fw['Public']
        UACEnabled               = if ($null -ne $uac) { [int]$uac -eq 1 } else { $null }
        VBSStatus                = if ($dg) { [int]$dg.VirtualizationBasedSecurityStatus } else { $null }
        VBSRegEnabled            = $vbsReg
        HVCIRegEnabled           = $hvciReg
    }
    Privacy = [PSCustomObject]@{
        AllowTelemetry = $allowTel
    }
    WindowsUpdate = [PSCustomObject]@{
        ExcludeWUDrivers = $wuExcl
        DODownloadMode   = $doMode
    }
    Storage = [PSCustomObject]@{
        SystemDrive = $env:SystemDrive
        DiskFreeGB  = $freeGb
        DiskTotalGB = $totalGb
        CompactOS   = Get-LiteCompactOS
        Hibernation = Get-LiteHibernation
    }
    Performance = [PSCustomObject]@{
        ProcessCount    = @(Get-Process -ErrorAction SilentlyContinue).Count
        ServiceCount    = @(Get-Service -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Running' }).Count
        UsedRamMB       = $usedMb
        TotalRamMB      = $totalMb
        PowerPlan       = $plan
        VisualFXSetting = $vfx
        Transparency    = $transp
    }
    Services = $svcStates
    Tasks    = @()
}

$json = $audit | ConvertTo-Json -Depth 5
if (-not [string]::IsNullOrWhiteSpace($OutputPath)) {
    $parent = Split-Path -Path $OutputPath -Parent
    if ($parent -and -not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    [System.IO.File]::WriteAllText($OutputPath, $json, (New-Object System.Text.UTF8Encoding($false)))
}

if (-not $Quiet) {
    Write-Host ("OS          : {0} (Build {1})" -f $audit.OS.Caption, $audit.OS.BuildNumber)
    Write-Host ("Security    : Defender RT={0} | UAC={1} | VBS={2}" -f $audit.Security.DefenderRealTimeEnabled, $audit.Security.UACEnabled, $audit.Security.VBSStatus)
    Write-Host ("Memory      : {0} MB / {1} MB used ({2} processes)" -f $audit.Performance.UsedRamMB, $audit.Performance.TotalRamMB, $audit.Performance.ProcessCount)
    Write-Host ("Storage     : {0} {1} GB free / {2} GB | CompactOS={3} | Hibernation={4}" -f $audit.Storage.SystemDrive, $audit.Storage.DiskFreeGB, $audit.Storage.DiskTotalGB, $audit.Storage.CompactOS, $audit.Storage.Hibernation)
}
exit 0
