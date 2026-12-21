# GulOS Toolkit - Read-only System Audit
# Safe to run as standard user or Administrator. Exports JSON when -OutputPath is given.

param(
    [string]$OutputPath = '',
    [string]$CompareWith = '',
    [switch]$Quiet,
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'

$targetServices = @(
    'DiagTrack',
    'dmwappushservice',
    'MapsBroker',
    'RetailDemo',
    'RemoteRegistry',
    'WerSvc',
    'Spooler',
    'bthserv',
    'WSearch'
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
            $item = Get-ItemProperty -LiteralPath $Path -Name $Name -ErrorAction Stop
            return $item.$Name
        }
    } catch {
        # Key or value absent
    }
    return $Default
}

# OS Info
$osCaption = 'Unknown'
$osBuild = 0
$osVersion = 'Unknown'
$totalRamMB = 0
$freeRamMB = 0
try {
    $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
    $osCaption = $os.Caption
    $osBuild = [int]$os.BuildNumber
    $osVersion = $os.Version
    $totalRamMB = [math]::Round($os.TotalVisibleMemorySize / 1024, 0)
    $freeRamMB = [math]::Round($os.FreePhysicalMemory / 1024, 0)
} catch {
    # Leave defaults
}
$usedRamMB = $totalRamMB - $freeRamMB

# Security: Defender
$defRealTime = 'Unknown'
$defAv = 'Unknown'
$defTamper = 'Unknown'
try {
    $mp = Get-MpComputerStatus -ErrorAction Stop
    $defRealTime = [bool]$mp.RealTimeProtectionEnabled
    $defAv = [bool]$mp.AntivirusEnabled
    $defTamper = [bool]$mp.IsTamperProtected
} catch {
    $defRealTime = 'Unavailable'
    $defAv = 'Unavailable'
    $defTamper = 'Unavailable'
}

# Security: Firewall
$fwDom = 'Unknown'
$fwPriv = 'Unknown'
$fwPub = 'Unknown'
try {
    $profiles = Get-NetFirewallProfile -ErrorAction Stop
    foreach ($p in $profiles) {
        if ($p.Name -eq 'Domain')  { $fwDom  = [string]$p.Enabled }
        if ($p.Name -eq 'Private') { $fwPriv = [string]$p.Enabled }
        if ($p.Name -eq 'Public')  { $fwPub  = [string]$p.Enabled }
    }
} catch {
    # Leave Unknown
}

# Security: UAC & VBS/HVCI
$uacEnabled = Get-RegValueSafe -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -Name 'EnableLUA' -Default 'Unknown'
$vbsReg = Get-RegValueSafe -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard' -Name 'EnableVirtualizationBasedSecurity' -Default 'Default'
$hvciReg = Get-RegValueSafe -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' -Name 'Enabled' -Default 'Default'

$vbsStatus = 'Unknown'
try {
    $dg = Get-CimInstance -Namespace 'root\Microsoft\Windows\DeviceGuard' -ClassName 'Win32_DeviceGuard' -ErrorAction Stop
    switch ([int]$dg.VirtualizationBasedSecurityStatus) {
        0 { $vbsStatus = 'NotEnabled' }
        1 { $vbsStatus = 'EnabledNotRunning' }
        2 { $vbsStatus = 'Running' }
        default { $vbsStatus = [string]$dg.VirtualizationBasedSecurityStatus }
    }
} catch {
    $vbsStatus = 'Unavailable'
}

# Windows Update & Delivery Optimization
$excludeWUDrivers = Get-RegValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -Name 'ExcludeWUDriversInQualityUpdate' -Default 'NotSet'
$doMode = Get-RegValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' -Name 'DODownloadMode' -Default 'NotSet'
$allowTelemetry = Get-RegValueSafe -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' -Name 'AllowTelemetry' -Default 'NotSet'

# Display / MPO
$mpoOverlay = Get-RegValueSafe -Path 'HKLM:\SOFTWARE\Microsoft\Windows\Dwm' -Name 'OverlayTestMode' -Default 'Default(ON)'

# DNS / DoH on Up physical adapters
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
} catch {
    # Ignore
}

# Services state
$servicesList = @()
foreach ($svcName in $targetServices) {
    $svc = Get-CimInstance -ClassName Win32_Service -Filter "Name='$svcName'" -ErrorAction SilentlyContinue
    if ($null -ne $svc) {
        $servicesList += [PSCustomObject]@{
            Name      = $svc.Name
            StartMode = $svc.StartMode
            State     = $svc.State
        }
    }
}

# Scheduled tasks state
$tasksList = @()
foreach ($fullTask in $targetTasks) {
    $lastSlash = $fullTask.LastIndexOf('\')
    $tPath = $fullTask.Substring(0, $lastSlash + 1)
    $tName = $fullTask.Substring($lastSlash + 1)
    $t = Get-ScheduledTask -TaskPath $tPath -TaskName $tName -ErrorAction SilentlyContinue
    if ($null -ne $t) {
        $tasksList += [PSCustomObject]@{
            Task  = $fullTask
            State = [string]$t.State
        }
    }
}

# Power plan & process count
$powerPlan = 'Unknown'
try {
    $powerPlan = ((& powercfg.exe /getactivescheme) -join ' ').Trim()
} catch {
    # Ignore
}
$procCount = @(Get-Process -ErrorAction SilentlyContinue).Count

$report = [PSCustomObject]@{
    Timestamp     = (Get-Date -Format 'yyyy-MM-ddTHH:mm:ss')
    OS            = [PSCustomObject]@{
        Caption     = $osCaption
        Version     = $osVersion
        BuildNumber = $osBuild
    }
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
    Privacy       = [PSCustomObject]@{
        AllowTelemetry = $allowTelemetry
        DNS            = $dnsList
    }
    WindowsUpdate = [PSCustomObject]@{
        ExcludeWUDrivers = $excludeWUDrivers
        DODownloadMode   = $doMode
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

if (-not $Quiet) {
    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host '  GulOS System Audit (read-only)' -ForegroundColor Cyan
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host ("OS / Build              : {0} (Build {1})" -f $osCaption, $osBuild)
    Write-Host ("Defender Real-Time / AV : {0} / {1} (Tamper: {2})" -f $defRealTime, $defAv, $defTamper)
    Write-Host ("Firewall (Dom/Priv/Pub) : {0} / {1} / {2}" -f $fwDom, $fwPriv, $fwPub)
    Write-Host ("UAC (EnableLUA)         : {0}" -f $uacEnabled)
    Write-Host ("VBS / HVCI              : {0} (VBSReg={1}, HVCIReg={2})" -f $vbsStatus, $vbsReg, $hvciReg)
    Write-Host ("Telemetry Policy        : AllowTelemetry={0}" -f $allowTelemetry)
    Write-Host ("WU Exclude Drivers / DO : {0} / DODownloadMode={1}" -f $excludeWUDrivers, $doMode)
    Write-Host ("MPO OverlayTestMode     : {0}" -f $mpoOverlay)
    Write-Host ("Power Plan              : {0}" -f $powerPlan)
    Write-Host ("Processes / RAM (MB)    : {0} / {1} of {2}" -f $procCount, $usedRamMB, $totalRamMB)
    Write-Host ''
    Write-Host 'Active physical DNS:' -ForegroundColor Gray
    foreach ($d in $dnsList) {
        Write-Host ("  - {0}: {1}" -f $d.Adapter, $d.IPv4)
    }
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
        } catch {
            Write-Host ("Could not parse comparison file: {0}" -f $_.Exception.Message) -ForegroundColor Yellow
        }
    }

    if (-not $NoPrompt) {
        Write-Host ''
        Read-Host 'Press Enter to continue' | Out-Null
    }
}

exit 0
