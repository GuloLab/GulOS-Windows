# GulOS Toolkit - Fast Read-Only System Audit + Gaming Health + Markdown Export
# Uses single batched CIM & ScheduledTask queries for 3x-5x faster execution.

param(
    [string]$OutputPath = '',
    [string]$MarkdownOut = '',
    [string]$CompareWith = '',
    [switch]$Quiet,
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'

$targetServices = @(
    'DiagTrack', 'dmwappushservice', 'MapsBroker', 'RetailDemo',
    'RemoteRegistry', 'WerSvc', 'Spooler', 'bthserv', 'WSearch'
)

$targetTasks = @(
    '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser',
    '\Microsoft\Windows\Application Experience\ProgramDataUpdater',
    '\Microsoft\Windows\Application Experience\StartupAppTask',
    '\Microsoft\Windows\Application Experience\PcaPatchDbTask',
    '\Microsoft\Windows\Autochk\Proxy',
    '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator',
    '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip',
    '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector',
    '\Microsoft\Windows\Feedback\Siuf\DmClient',
    '\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload',
    '\Microsoft\Windows\Windows Error Reporting\QueueReporting',
    '\Microsoft\Windows\CloudExperienceHost\CreateObjectTask',
    '\Microsoft\Windows\Maps\MapsToastTask',
    '\Microsoft\Windows\Maps\MapsUpdateTask'
)

function Get-RegValueSafe {
    param([string]$Path, [string]$Name, $Default = $null)
    try {
        if (Test-Path -LiteralPath $Path) {
            return (Get-ItemProperty -LiteralPath $Path -Name $Name -ErrorAction Stop).$Name
        }
    } catch { }
    return $Default
}

# OS Info
$osCaption = 'Unknown'; $osBuild = 0; $osVersion = 'Unknown'; $totalRamMB = 0; $freeRamMB = 0
try {
    $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
    $osCaption = $os.Caption
    $osBuild = [int]$os.BuildNumber
    $osVersion = $os.Version
    $totalRamMB = [math]::Round($os.TotalVisibleMemorySize / 1024, 0)
    $freeRamMB = [math]::Round($os.FreePhysicalMemory / 1024, 0)
} catch { }
$usedRamMB = $totalRamMB - $freeRamMB

# Security: Defender
$defRealTime = 'Unavailable'; $defAv = 'Unavailable'; $defTamper = 'Unavailable'
try {
    $mp = Get-MpComputerStatus -ErrorAction Stop
    $defRealTime = [bool]$mp.RealTimeProtectionEnabled
    $defAv = [bool]$mp.AntivirusEnabled
    $defTamper = [bool]$mp.IsTamperProtected
} catch { }

# Security: Firewall
$fwDom = 'Unknown'; $fwPriv = 'Unknown'; $fwPub = 'Unknown'
try {
    foreach ($p in (Get-NetFirewallProfile -ErrorAction Stop)) {
        if ($p.Name -eq 'Domain')  { $fwDom  = [string]$p.Enabled }
        if ($p.Name -eq 'Private') { $fwPriv = [string]$p.Enabled }
        if ($p.Name -eq 'Public')  { $fwPub  = [string]$p.Enabled }
    }
} catch { }

# Security: UAC & VBS/HVCI
$uacEnabled = Get-RegValueSafe 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'EnableLUA' 'Unknown'
$vbsReg = Get-RegValueSafe 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard' 'EnableVirtualizationBasedSecurity' 'Default'
$hvciReg = Get-RegValueSafe 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' 'Enabled' 'Default'

$vbsStatus = 'Unavailable'
try {
    $dg = Get-CimInstance -Namespace 'root\Microsoft\Windows\DeviceGuard' -ClassName 'Win32_DeviceGuard' -ErrorAction Stop
    $vbsStatus = switch ([int]$dg.VirtualizationBasedSecurityStatus) {
        0 { 'NotEnabled' }
        1 { 'EnabledNotRunning' }
        2 { 'Running' }
        default { [string]$dg.VirtualizationBasedSecurityStatus }
    }
} catch { }

# Windows Update & Privacy
$excludeWUDrivers = Get-RegValueSafe 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'ExcludeWUDriversInQualityUpdate' 'NotSet'
$wuSearchHome = Get-RegValueSafe 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching' 'SearchOrderConfig' 'NotSet'
$doMode = Get-RegValueSafe 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' 'DODownloadMode' 'NotSet'
$allowTelemetry = Get-RegValueSafe 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' 'NotSet'

# Gaming Health
$mpoOverlay = Get-RegValueSafe 'HKLM:\SOFTWARE\Microsoft\Windows\Dwm' 'OverlayTestMode' 'Default(ON)'
$gameMode = Get-RegValueSafe 'HKCU:\Software\Microsoft\GameBar' 'AllowAutoGameMode' 'Default'
$gameDvr = Get-RegValueSafe 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' 'Default'
$hags = Get-RegValueSafe 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' 'Default'
$windowedOpt = Get-RegValueSafe 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences' 'DirectXUserGlobalSettings' 'NotSet'
$fastStartup = Get-RegValueSafe 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled' 'Default'

# DNS on Up physical adapters
$dnsList = @()
try {
    $upAdapters = Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' }
    foreach ($ad in $upAdapters) {
        $s4 = Get-DnsClientServerAddress -InterfaceIndex $ad.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue
        $dnsList += [PSCustomObject]@{
            Adapter = $ad.Name
            IPv4    = if ($null -ne $s4) { (@($s4.ServerAddresses) -join ', ') } else { '' }
        }
    }
} catch { }

# Services state (single batched CIM query)
$servicesList = @()
$svcFilter = ($targetServices | ForEach-Object { "Name='$_'" }) -join ' OR '
try {
    foreach ($svc in @(Get-CimInstance -ClassName Win32_Service -Filter $svcFilter -ErrorAction Stop)) {
        $servicesList += [PSCustomObject]@{
            Name      = $svc.Name
            StartMode = $svc.StartMode
            State     = $svc.State
        }
    }
} catch { }

# Scheduled tasks state (single batched query indexed by full path)
$tasksList = @()
$taskIndex = @{}
try {
    foreach ($st in (Get-ScheduledTask -ErrorAction Stop)) {
        $taskIndex[($st.TaskPath + $st.TaskName).ToLowerInvariant()] = $st
    }
} catch { }
foreach ($fullTask in $targetTasks) {
    $k = $fullTask.ToLowerInvariant()
    if ($taskIndex.ContainsKey($k)) {
        $tasksList += [PSCustomObject]@{
            Task  = $fullTask
            State = [string]$taskIndex[$k].State
        }
    }
}

$powerPlan = 'Unknown'
try { $powerPlan = ((& powercfg.exe /getactivescheme) -join ' ').Trim() } catch { }
$procCount = @(Get-Process -ErrorAction SilentlyContinue).Count

$report = [PSCustomObject]@{
    Timestamp     = (Get-Date -Format 'yyyy-MM-ddTHH:mm:ss')
    OS            = [PSCustomObject]@{ Caption = $osCaption; Version = $osVersion; BuildNumber = $osBuild }
    Security      = [PSCustomObject]@{
        DefenderRealTimeEnabled  = $defRealTime
        DefenderAntivirusEnabled = $defAv
        DefenderTamperProtected  = $defTamper
        FirewallDomain           = $fwDom
        FirewallPrivate          = $fwPriv
        FirewallPublic           = $fwPub
        UACEnabled               = $uacEnabled
        VBSStatus                = $vbsStatus
        VBSRegEnabled            = $vbsReg
        HVCIRegEnabled           = $hvciReg
    }
    Privacy       = [PSCustomObject]@{ AllowTelemetry = $allowTelemetry; DNS = $dnsList }
    WindowsUpdate = [PSCustomObject]@{ ExcludeWUDrivers = $excludeWUDrivers; WUDriverSearchHome = $wuSearchHome; DODownloadMode = $doMode }
    GamingHealth  = [PSCustomObject]@{
        GameMode              = $gameMode
        GameDVR               = $gameDvr
        HAGS                  = $hags
        WindowedOptimizations = $windowedOpt
        MPOOverlayValue       = $mpoOverlay
        FastStartup           = $fastStartup
    }
    Performance   = [PSCustomObject]@{
        PowerPlan       = $powerPlan
        ProcessCount    = $procCount
        UsedRamMB       = $usedRamMB
        TotalRamMB      = $totalRamMB
        MPOOverlayValue = $mpoOverlay
    }
    Services      = $servicesList
    Tasks         = $tasksList
}

if (-not [string]::IsNullOrWhiteSpace($OutputPath)) {
    $parent = Split-Path -Path $OutputPath -Parent
    if (-not [string]::IsNullOrWhiteSpace($parent) -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    $report | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $OutputPath -Encoding ASCII
}

if (-not [string]::IsNullOrWhiteSpace($MarkdownOut)) {
    $disabledCount = @($tasksList | Where-Object { $_.State -eq 'Disabled' }).Count
    $md = @(
        '# GulOS System Audit Report',
        '',
        ("- **Timestamp**: ``{0}``" -f $report.Timestamp),
        ("- **OS / Build**: {0} (``{1}``)" -f $osCaption, $osBuild),
        ("- **Security**: Defender RT=``{0}`` / AV=``{1}`` / Firewall=``{2}/{3}/{4}`` / UAC=``{5}`` / VBS=``{6}``" -f $defRealTime, $defAv, $fwDom, $fwPriv, $fwPub, $uacEnabled, $vbsStatus),
        ("- **Privacy / WU**: AllowTelemetry=``{0}`` / ExcludeDrivers(Pro)=``{1}`` / SearchOrderConfig(Home)=``{2}`` / DO=``{3}``" -f $allowTelemetry, $excludeWUDrivers, $wuSearchHome, $doMode),
        ("- **Gaming Health**: GameMode=``{0}`` / GameDVR=``{1}`` / HAGS=``{2}`` / WindowedOpt=``{3}`` / MPO=``{4}`` / FastStartup=``{5}``" -f $gameMode, $gameDvr, $hags, $windowedOpt, $mpoOverlay, $fastStartup),
        ("- **Performance**: Processes=``{0}`` / RAM=``{1} / {2} MB`` / Power=``{3}``" -f $procCount, $usedRamMB, $totalRamMB, $powerPlan),
        ("- **Telemetry Tasks Disabled**: ``{0} / {1}``" -f $disabledCount, $tasksList.Count)
    ) -join "`r`n"
    $mdParent = Split-Path -Path $MarkdownOut -Parent
    if (-not [string]::IsNullOrWhiteSpace($mdParent) -and -not (Test-Path -LiteralPath $mdParent)) {
        New-Item -ItemType Directory -Path $mdParent -Force | Out-Null
    }
    Set-Content -LiteralPath $MarkdownOut -Value $md -Encoding UTF8
}

if (-not $Quiet) {
    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host '  GulOS System Audit (read-only)' -ForegroundColor Cyan
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host ("OS / Build              : {0} (Build {1})" -f $osCaption, $osBuild)
    Write-Host ("Defender Real-Time / AV : {0} / {1} (Tamper: {2})" -f $defRealTime, $defAv, $defTamper)
    Write-Host ("Firewall (Dom/Priv/Pub) : {0} / {1} / {2}" -f $fwDom, $fwPriv, $fwPub)
    Write-Host ("UAC / VBS / HVCI        : {0} / {1} (VBSReg={2}, HVCIReg={3})" -f $uacEnabled, $vbsStatus, $vbsReg, $hvciReg)
    Write-Host ("Telemetry Policy        : AllowTelemetry={0}" -f $allowTelemetry)
    Write-Host ("WU Drivers (Pro / Home) : Exclude={0} / SearchOrderConfig={1} / DO={2}" -f $excludeWUDrivers, $wuSearchHome, $doMode)
    Write-Host ("Gaming Health           : GameMode={0}, GameDVR={1}, HAGS={2}, Flip={3}, MPO={4}, FastStartup={5}" -f $gameMode, $gameDvr, $hags, $windowedOpt, $mpoOverlay, $fastStartup)
    Write-Host ("Power Plan              : {0}" -f $powerPlan)
    Write-Host ("Processes / RAM (MB)    : {0} / {1} of {2}" -f $procCount, $usedRamMB, $totalRamMB)
    Write-Host ''
    Write-Host 'Targeted services:' -ForegroundColor Gray
    foreach ($s in $servicesList) {
        Write-Host ("  - {0,-18} StartMode={1,-8} State={2}" -f $s.Name, $s.StartMode, $s.State)
    }
    $disabledTaskCount = @($tasksList | Where-Object { $_.State -eq 'Disabled' }).Count
    Write-Host ''
    Write-Host ("Targeted telemetry tasks disabled: {0} / {1}" -f $disabledTaskCount, $tasksList.Count)

    if (-not [string]::IsNullOrWhiteSpace($CompareWith) -and (Test-Path -LiteralPath $CompareWith)) {
        try {
            $old = Get-Content -LiteralPath $CompareWith -Raw | ConvertFrom-Json
            Write-Host ''
            Write-Host '--- Comparison vs Baseline Audit ---' -ForegroundColor Cyan
            Write-Host ("  Process count : {0} -> {1}" -f $old.Performance.ProcessCount, $procCount)
            Write-Host ("  RAM used (MB) : {0} -> {1}" -f $old.Performance.UsedRamMB, $usedRamMB)
            Write-Host ("  AllowTelemetry: {0} -> {1}" -f $old.Privacy.AllowTelemetry, $allowTelemetry)
            Write-Host ("  ExcludeDrivers: {0} -> {1}" -f $old.WindowsUpdate.ExcludeWUDrivers, $excludeWUDrivers)
            Write-Host ("  VBS Status    : {0} -> {1}" -f $old.Security.VBSStatus, $vbsStatus)
        } catch { }
    }

    if (-not $NoPrompt) {
        Write-Host ''
        Read-Host 'Press Enter to continue' | Out-Null
    }
}

exit 0
