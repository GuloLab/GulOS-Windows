# GulOS OSINT Toolkit - OPSEC & Leak Audit
# 100% OFFLINE by default. Outbound IP check runs ONLY when -OnlineCheck is explicitly passed.

param(
    [string]$OutputPath = '',
    [string]$CompareWith = '',
    [switch]$OnlineCheck,
    [switch]$Quiet,
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'

function Get-RegSafe([string]$Path, [string]$Name, $Default = $null) {
    try {
        if (Test-Path -LiteralPath $Path) {
            return (Get-ItemProperty -LiteralPath $Path -Name $Name -ErrorAction Stop).$Name
        }
    } catch { }
    return $Default
}

# OS
$osCaption = 'Unknown'; $osBuild = 0; $totalRamMB = 0; $usedRamMB = 0
try {
    $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
    $osCaption = $os.Caption
    $osBuild = [int]$os.BuildNumber
    $totalRamMB = [math]::Round($os.TotalVisibleMemorySize / 1024, 0)
    $usedRamMB = $totalRamMB - [math]::Round($os.FreePhysicalMemory / 1024, 0)
} catch { }

# Security
$defRT = 'Unavailable'; $defAV = 'Unavailable'
try {
    $mp = Get-MpComputerStatus -ErrorAction Stop
    $defRT = [bool]$mp.RealTimeProtectionEnabled
    $defAV = [bool]$mp.AntivirusEnabled
} catch { }

$fwDom = 'Unknown'; $fwPriv = 'Unknown'; $fwPub = 'Unknown'
try {
    foreach ($fp in (Get-NetFirewallProfile -ErrorAction Stop)) {
        if ($fp.Name -eq 'Domain')  { $fwDom  = [string]$fp.Enabled }
        if ($fp.Name -eq 'Private') { $fwPriv = [string]$fp.Enabled }
        if ($fp.Name -eq 'Public')  { $fwPub  = [string]$fp.Enabled }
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

# OPSEC / Network state
$tzId = 'Unknown'
try { $tzId = (Get-TimeZone -ErrorAction Stop).Id } catch { }

$ksRules = @()
try { $ksRules = @(Get-NetFirewallRule -DisplayName 'GulOS-OSINT-KS-*' -ErrorAction SilentlyContinue) } catch { }

$llmnr = Get-RegSafe 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' 'EnableMulticast' 'NotSet'
$mdns = Get-RegSafe 'HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters' 'EnableMDNS' 'NotSet'
$clipHist = Get-RegSafe 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'AllowClipboardHistory' 'NotSet'
$allowTel = Get-RegSafe 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' 'NotSet'
$locPol = Get-RegSafe 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors' 'DisableLocation' 'NotSet'

$vpnDetected = $false
$adaptersInfo = @()
try {
    foreach ($ad in (Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' })) {
        $isVpn = ($ad.Name -match '(?i)(WireGuard|Mullvad|Proton|OpenVPN|TAP|TUN|Wintun|NordLynx)' -or $ad.InterfaceDescription -match '(?i)(WireGuard|Mullvad|TAP|TUN|Wintun)')
        if ($isVpn) { $vpnDetected = $true }
        $s4 = Get-DnsClientServerAddress -InterfaceIndex $ad.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue
        $prof = Get-NetConnectionProfile -InterfaceIndex $ad.ifIndex -ErrorAction SilentlyContinue
        $adaptersInfo += [PSCustomObject]@{
            Name     = $ad.Name
            Mac      = $ad.MacAddress
            IsVpn    = $isVpn
            Profile  = if ($null -ne $prof) { [string]$prof.NetworkCategory } else { 'None' }
            DnsIPv4  = if ($null -ne $s4) { (@($s4.ServerAddresses) -join ', ') } else { '' }
        }
    }
} catch { }

$onlineResult = $null
if ($OnlineCheck) {
    try {
        $resp = Invoke-RestMethod -Uri 'https://ipinfo.io/json' -TimeoutSec 8 -ErrorAction Stop
        $onlineResult = [PSCustomObject]@{
            IP      = $resp.ip
            Country = $resp.country
            Org     = $resp.org
        }
    } catch {
        $onlineResult = [PSCustomObject]@{ Error = $_.Exception.Message }
    }
}

$procCount = @(Get-Process -ErrorAction SilentlyContinue).Count

$report = [PSCustomObject]@{
    Timestamp   = (Get-Date -Format 'yyyy-MM-ddTHH:mm:ssZ')
    OS          = [PSCustomObject]@{ Caption = $osCaption; BuildNumber = $osBuild }
    Security    = [PSCustomObject]@{
        DefenderRealTimeEnabled  = $defRT
        DefenderAntivirusEnabled = $defAV
        FirewallDomain           = $fwDom
        FirewallPrivate          = $fwPriv
        FirewallPublic           = $fwPub
        VBSStatus                = $vbsStatus
    }
    Opsec       = [PSCustomObject]@{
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
    Performance = [PSCustomObject]@{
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
    Write-Host ("Defender RT / AV        : {0} / {1}" -f $defRT, $defAV)
    Write-Host ("Firewall (Dom/Priv/Pub) : {0} / {1} / {2}" -f $fwDom, $fwPriv, $fwPub)
    Write-Host ("VBS Status              : {0}" -f $vbsStatus)
    Write-Host ("Timezone                : {0}" -f $tzId)
    Write-Host ("Policies (Tel/LLMNR/mDNS/Loc/Clip): {0} / {1} / {2} / {3} / {4}" -f $allowTel, $llmnr, $mdns, $locPol, $clipHist)
    Write-Host ("VPN Adapter Active      : {0}  |  Kill-Switch Rules: {1}" -f $vpnDetected, $ksRules.Count)
    Write-Host ("Processes / RAM (MB)    : {0} / {1} of {2}" -f $procCount, $usedRamMB, $totalRamMB)
    Write-Host ''
    Write-Host 'Active Adapters:' -ForegroundColor Gray
    foreach ($a in $adaptersInfo) {
        Write-Host ("  - {0,-14} MAC={1}  Profile={2,-7} VPN={3,-5} DNS={4}" -f $a.Name, $a.Mac, $a.Profile, $a.IsVpn, $a.DnsIPv4)
    }
    if ($OnlineCheck -and $null -ne $onlineResult) {
        Write-Host ''
        if ($null -ne $onlineResult.IP) {
            Write-Host ("Public Exit IP : {0} ({1} / {2})" -f $onlineResult.IP, $onlineResult.Country, $onlineResult.Org) -ForegroundColor Yellow
            if (-not $vpnDetected) {
                Write-Host '  [WARNING] No VPN tunnel detected! This may be your real IP.' -ForegroundColor Red
            }
        } else {
            Write-Host ("Online check failed: {0}" -f $onlineResult.Error) -ForegroundColor Yellow
        }
    }
    if (-not $NoPrompt) {
        Write-Host ''
        Read-Host 'Press Enter to continue' | Out-Null
    }
}

exit 0
