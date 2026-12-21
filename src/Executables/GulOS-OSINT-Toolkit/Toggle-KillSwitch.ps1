# GulOS OSINT Toolkit - Reversible Windows Firewall VPN Kill-Switch
# All rules are strictly prefixed with 'GulOS-OSINT-KS-' for instant, safe removal.

$ErrorActionPreference = 'Continue'
$rulePrefix = 'GulOS-OSINT-KS-'

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$p = New-Object Security.Principal.WindowsPrincipal($id)
if (-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'Administrator privileges required.' -ForegroundColor Red
    Read-Host 'Press Enter to continue' | Out-Null
    exit 1
}

function Get-KillSwitchRules {
    return @(Get-NetFirewallRule -DisplayName "$rulePrefix*" -ErrorAction SilentlyContinue)
}

function Remove-KillSwitchRules {
    $rules = Get-KillSwitchRules
    foreach ($r in $rules) {
        Remove-NetFirewallRule -Name $r.Name -ErrorAction SilentlyContinue
    }
    Write-Host ("Removed {0} Kill-Switch firewall rule(s)." -f $rules.Count) -ForegroundColor Green
}

$existing = Get-KillSwitchRules
Write-Host ''
Write-Host '--- GulOS OSINT VPN Firewall Kill-Switch ---' -ForegroundColor Cyan
Write-Host ("Current status: {0} ({1} rule(s))" -f $(if ($existing.Count -gt 0) { 'ACTIVE' } else { 'OFF' }), $existing.Count)
Write-Host 'Note: Prefer your VPN client built-in Kill-Switch when available.'
Write-Host '      This firewall rule set blocks outbound traffic on non-VPN adapters.'
Write-Host ''
Write-Host '  1. Enable Kill-Switch (select active VPN adapter; allow LAN RFC1918)'
Write-Host '  2. Enable Kill-Switch STRICT (block LAN too)'
Write-Host '  3. Disable Kill-Switch (remove all GulOS-OSINT-KS-* rules)'
Write-Host '  0. Back'
$c = Read-Host 'Select'

if ($c -eq '3') {
    Remove-KillSwitchRules
    Read-Host 'Press Enter to continue' | Out-Null
    exit 0
}

if ($c -in @('1', '2')) {
    $allowLan = ($c -eq '1')
    $adapters = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' })
    if ($adapters.Count -eq 0) {
        Write-Host 'No active network adapters found.' -ForegroundColor Yellow
        Read-Host 'Press Enter to continue' | Out-Null
        exit 0
    }
    Write-Host ''
    Write-Host 'Select the non-VPN physical adapter(s) to block when VPN drops (usually Ethernet/Wi-Fi):'
    for ($i = 0; $i -lt $adapters.Count; $i++) {
        Write-Host ("  [{0}] {1} ({2})" -f ($i + 1), $adapters[$i].Name, $adapters[$i].InterfaceDescription)
    }
    $sel = Read-Host 'Enter adapter number to BLOCK non-VPN outbound traffic on'
    if (-not ($sel -match '^\d+$')) { exit 0 }
    $idx = [int]$sel - 1
    if ($idx -lt 0 -or $idx -ge $adapters.Count) { exit 0 }
    $blockAd = $adapters[$idx]

    $endpointIp = (Read-Host 'Enter your VPN server endpoint IP to allow (or leave blank to allow UDP 51820/1194)').Trim()

    Remove-KillSwitchRules

    # Allow loopback always
    New-NetFirewallRule -DisplayName ($rulePrefix + 'Allow-Loopback') -Direction Outbound -Action Allow -RemoteAddress '127.0.0.1', '::1' -Profile Any | Out-Null

    # Allow DHCP so interface keeps lease
    New-NetFirewallRule -DisplayName ($rulePrefix + 'Allow-DHCP') -Direction Outbound -Action Allow -Protocol UDP -LocalPort 68 -RemotePort 67 -InterfaceAlias $blockAd.Name -Profile Any | Out-Null

    # Allow LAN if requested
    if ($allowLan) {
        New-NetFirewallRule -DisplayName ($rulePrefix + 'Allow-LAN') -Direction Outbound -Action Allow -RemoteAddress '10.0.0.0/8', '172.16.0.0/12', '192.168.0.0/16' -InterfaceAlias $blockAd.Name -Profile Any | Out-Null
    }

    # Allow VPN handshake/tunnel endpoint
    if (-not [string]::IsNullOrWhiteSpace($endpointIp)) {
        New-NetFirewallRule -DisplayName ($rulePrefix + 'Allow-VPN-Endpoint') -Direction Outbound -Action Allow -RemoteAddress $endpointIp -InterfaceAlias $blockAd.Name -Profile Any | Out-Null
    } else {
        New-NetFirewallRule -DisplayName ($rulePrefix + 'Allow-VPN-Ports') -Direction Outbound -Action Allow -Protocol UDP -RemotePort 51820, 1194 -InterfaceAlias $blockAd.Name -Profile Any | Out-Null
    }

    # Block all other outbound traffic on the physical adapter
    New-NetFirewallRule -DisplayName ($rulePrefix + 'Block-NonVPN') -Direction Outbound -Action Block -InterfaceAlias $blockAd.Name -Profile Any | Out-Null

    Write-Host ("Kill-Switch enabled on '{0}'. Run option 3 anytime to remove all rules." -f $blockAd.Name) -ForegroundColor Green
}

Read-Host 'Press Enter to continue' | Out-Null
