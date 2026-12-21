# GulOS OSINT Toolkit - Comprehensive OPSEC & Leak Audit
# 100% OFFLINE by default. Outbound IPv4/IPv6 check runs ONLY with -OnlineCheck.

param(
    [string]$OutputPath = '',
    [string]$CompareWith = '',
    [switch]$OnlineCheck,
    [switch]$Quiet,
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'
$baselineMacFile = 'C:\ProgramData\GulOS-OSINT\Backups\baseline\mac.json'

function Get-RegSafe([string]$Path, [string]$Name, $Default = $null) {
    try {
        if (Test-Path -LiteralPath $Path) {
            return (Get-ItemProperty -LiteralPath $Path -Name $Name -ErrorAction Stop).$Name
        }
    } catch { }
    return $Default
}

# OS & VM detection
$osCaption = 'Unknown'; $osBuild = 0; $totalRamMB = 0; $usedRamMB = 0
$vmDetected = $false; $vmHint = 'BareMetal'
try {
    $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
    $osCaption = $os.Caption
    $osBuild = [int]$os.BuildNumber
    $totalRamMB = [math]::Round($os.TotalVisibleMemorySize / 1024, 0)
    $usedRamMB = $totalRamMB - [math]::Round($os.FreePhysicalMemory / 1024, 0)
} catch { }

try {
    $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
    $modelStr = "{0} {1}" -f $cs.Manufacturer, $cs.Model
    if ($modelStr -match '(?i)(Virtual|VMware|VirtualBox|Hyper-V|QEMU|KVM|Xen|Bochs)') {
        $vmDetected = $true
        $vmHint = $modelStr.Trim()
    }
} catch { }

# BitLocker status (read-only)
$bitLockerStatus = 'Unavailable'
try {
    $bl = Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction Stop
    $bitLockerStatus = ("{0} ({1})" -f $bl.VolumeStatus, $bl.ProtectionStatus)
} catch { }

# Security
$defRT = 'Unavailable'; $defAV = 'Unavailable'
try {
    $mp = Get-MpComputerStatus -ErrorAction Stop
    $defRT = [bool]$mp.RealTimeProtectionEnabled
    $defAV = [bool]$mp.AntivirusEnabled
} catch { }

$fwDom = 'Unknown'; $fwPriv = 'Unknown'; $fwPub = 'Unknown'; $fwOut = 'Unknown'
try {
    $fps = @(Get-NetFirewallProfile -ErrorAction Stop)
    foreach ($fp in $fps) {
        if ($fp.Name -eq 'Domain')  { $fwDom  = [string]$fp.Enabled }
        if ($fp.Name -eq 'Private') { $fwPriv = [string]$fp.Enabled }
        if ($fp.Name -eq 'Public')  { $fwPub  = [string]$fp.Enabled; $fwOut = [string]$fp.DefaultOutboundAction }
    }
} catch { }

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

# OPSEC / Policies
$tzId = 'Unknown'
try { $tzId = (Get-TimeZone -ErrorAction Stop).Id } catch { }
$ksRules = @()
try { $ksRules = @(Get-NetFirewallRule -DisplayName 'GulOS-OSINT-KS-*' -ErrorAction SilentlyContinue) } catch { }

$llmnr = Get-RegSafe 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' 'EnableMulticast' 'NotSet'
$mdns = Get-RegSafe 'HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters' 'EnableMDNS' 'NotSet'
$clipHist = Get-RegSafe 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'AllowClipboardHistory' 'NotSet'
$allowTel = Get-RegSafe 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' 'NotSet'
$locPol = Get-RegSafe 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors' 'DisableLocation' 'NotSet'

# Load baseline MACs for SPOOFED vs ORIGINAL detection
$baseMacs = @{}
if (Test-Path -LiteralPath $baselineMacFile) {
    try {
        foreach ($bm in (Get-Content -LiteralPath $baselineMacFile -Raw | ConvertFrom-Json)) {
            if (-not [string]::IsNullOrWhiteSpace($bm.InterfaceGuid)) {
                $baseMacs[$bm.InterfaceGuid] = $bm.OriginalMacAddress
            }
        }
    } catch { }
}

$vpnDetected = $false
$adaptersInfo = @()
try {
    foreach ($ad in (Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' })) {
        $isVpn = ($ad.Name -match '(?i)(WireGuard|Mullvad|Proton|OpenVPN|TAP|TUN|Wintun|NordLynx)' -or $ad.InterfaceDescription -match '(?i)(WireGuard|Mullvad|TAP|TUN|Wintun)')
        if ($isVpn) { $vpnDetected = $true }
        $s4 = Get-DnsClientServerAddress -InterfaceIndex $ad.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue
        $prof = Get-NetConnectionProfile -InterfaceIndex $ad.ifIndex -ErrorAction SilentlyContinue
        $macState = 'Unknown'
        if ($baseMacs.ContainsKey($ad.InterfaceGuid)) {
            $macState = if ($ad.MacAddress -ne $baseMacs[$ad.InterfaceGuid]) { 'SPOOFED' } else { 'ORIGINAL' }
        }
        $adaptersInfo += [PSCustomObject]@{
            Name      = $ad.Name
            Mac       = $ad.MacAddress
            MacStatus = $macState
            IsVpn     = $isVpn
            Profile   = if ($null -ne $prof) { [string]$prof.NetworkCategory } else { 'None' }
            DnsIPv4   = if ($null -ne $s4) { (@($s4.ServerAddresses) -join ', ') } else { '' }
        }
    }
} catch { }

# Listening TCP ports (offline)
$listeningPorts = @()
$exposedSensitive = @()
$sensitiveList = @(135, 139, 445, 3389, 5985, 5986)
try {
    $tcpListen = @(Get-NetTCPConnection -State Listen -ErrorAction Stop | Sort-Object LocalPort -Unique)
    $listeningPorts = @($tcpListen | ForEach-Object { [int]$_.LocalPort })
    foreach ($p in $sensitiveList) {
        if ($listeningPorts -contains $p) { $exposedSensitive += $p }
    }
} catch { }

# Optional online IPv4 + IPv6 exit check (strictly opt-in)
$onlineResult = $null
if ($OnlineCheck) {
    $v4Obj = $null
    $v6Ip = $null
    try {
        $resp = Invoke-RestMethod -Uri 'https://ipinfo.io/json' -TimeoutSec 6 -ErrorAction Stop
        $v4Obj = [PSCustomObject]@{ IP = $resp.ip; Country = $resp.country; Org = $resp.org }
    } catch {
        $v4Obj = [PSCustomObject]@{ Error = $_.Exception.Message }
    }
    try {
        $r6 = Invoke-RestMethod -Uri 'https://api6.ipify.org?format=json' -TimeoutSec 4 -ErrorAction Stop
        if ($null -ne $r6 -and -not [string]::IsNullOrWhiteSpace($r6.ip)) { $v6Ip = [string]$r6.ip }
    } catch { }
    $onlineResult = [PSCustomObject]@{ IPv4 = $v4Obj; IPv6 = $v6Ip }
}

$procCount = @(Get-Process -ErrorAction SilentlyContinue).Count

$report = [PSCustomObject]@{
    Timestamp      = (Get-Date -Format 'yyyy-MM-ddTHH:mm:ssZ')
    OS             = [PSCustomObject]@{ Caption = $osCaption; BuildNumber = $osBuild }
    VirtualMachine = [PSCustomObject]@{ Detected = $vmDetected; Info = $vmHint }
    BitLocker      = $bitLockerStatus
    Security       = [PSCustomObject]@{
        DefenderRealTimeEnabled  = $defRT
        DefenderAntivirusEnabled = $defAV
        FirewallDomain           = $fwDom
        FirewallPrivate          = $fwPriv
        FirewallPublic           = $fwPub
        DefaultOutboundPublic    = $fwOut
        VBSStatus                = $vbsStatus
    }
    Opsec          = [PSCustomObject]@{
        TimezoneId          = $tzId
        AllowTelemetry      = $allowTel
        LLMNR               = $llmnr
        mDNS                = $mdns
        LocationDisabled    = $locPol
        ClipboardHistoryPol = $clipHist
        VpnAdapterDetected  = $vpnDetected
        KillSwitchRuleCount = $ksRules.Count
        Adapters            = $adaptersInfo
        OnlineCheck         = $onlineResult
    }
    ListeningPorts = [PSCustomObject]@{
        Count                  = $listeningPorts.Count
        Ports                  = $listeningPorts
        ExposedSensitivePorts  = $exposedSensitive
    }
    Performance    = [PSCustomObject]@{
        ProcessCount = $procCount
        UsedRamMB    = $usedRamMB
        TotalRamMB   = $totalRamMB
    }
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
    Write-Host ("  GulOS OSINT Audit ({0})" -f $(if ($OnlineCheck) { 'ONLINE OPT-IN' } else { 'OFFLINE' })) -ForegroundColor Cyan
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host ("OS / Build              : {0} (Build {1})" -f $osCaption, $osBuild)
    Write-Host ("VM / BitLocker          : {0} ({1})  |  BitLocker={2}" -f $vmDetected, $vmHint, $bitLockerStatus)
    if ($vmDetected) {
        Write-Host '  [TIP] VM detected: verify shared clipboard & shared folders are disabled for OPSEC.' -ForegroundColor Yellow
    }
    Write-Host ("Defender RT / AV        : {0} / {1}" -f $defRT, $defAV)
    Write-Host ("Firewall (Dom/Priv/Pub) : {0} / {1} / {2}  (Pub Outbound={3})" -f $fwDom, $fwPriv, $fwPub, $fwOut)
    Write-Host ("VBS Status / Timezone   : {0}  |  {1}" -f $vbsStatus, $tzId)
    Write-Host ("Policies (Tel/LLMNR/mDNS/Loc/Clip): {0} / {1} / {2} / {3} / {4}" -f $allowTel, $llmnr, $mdns, $locPol, $clipHist)
    Write-Host ("VPN Active / KS Rules   : {0}  |  {1}" -f $vpnDetected, $ksRules.Count)
    Write-Host ("Listening TCP Ports     : {0} total | Sensitive exposed: {1}" -f $listeningPorts.Count, $(if ($exposedSensitive.Count -gt 0) { $exposedSensitive -join ', ' } else { 'none' }))
    Write-Host ("Processes / RAM (MB)    : {0} / {1} of {2}" -f $procCount, $usedRamMB, $totalRamMB)
    Write-Host ''
    Write-Host 'Active Adapters:' -ForegroundColor Gray
    foreach ($a in $adaptersInfo) {
        Write-Host ("  - {0,-14} MAC={1} ({2})  Profile={3,-7} VPN={4,-5} DNS={5}" -f $a.Name, $a.Mac, $a.MacStatus, $a.Profile, $a.IsVpn, $a.DnsIPv4)
    }
    if ($OnlineCheck -and $null -ne $onlineResult) {
        Write-Host ''
        if ($null -ne $onlineResult.IPv4.IP) {
            Write-Host ("Public IPv4 : {0} ({1} / {2})" -f $onlineResult.IPv4.IP, $onlineResult.IPv4.Country, $onlineResult.IPv4.Org) -ForegroundColor Yellow
            if (-not $vpnDetected) { Write-Host '  [WARNING] No VPN tunnel detected! This may be your real IP.' -ForegroundColor Red }
        }
        if (-not [string]::IsNullOrWhiteSpace($onlineResult.IPv6)) {
            Write-Host ("Public IPv6 : {0}" -f $onlineResult.IPv6) -ForegroundColor Yellow
            if (-not $vpnDetected) { Write-Host '  [WARNING] Public IPv6 exposed without VPN!' -ForegroundColor Red }
        }
    }
    if (-not $NoPrompt) {
        Write-Host ''
        Read-Host 'Press Enter to continue' | Out-Null
    }
}

exit 0
