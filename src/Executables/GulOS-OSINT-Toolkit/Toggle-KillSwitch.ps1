# GulOS OSINT Toolkit - Reversible WFP-Correct Windows Firewall VPN Kill-Switch
# Sets DefaultOutboundAction=Block on all profiles and uses Allow rules prefixed 'GulOS-OSINT-KS-'.
# Never mixes a catch-all Block rule with Allow rules (in WFP, Block overrides Allow).

$ErrorActionPreference = 'Continue'
$rulePrefix = 'GulOS-OSINT-KS-'
$stateFile = 'C:\ProgramData\GulOS-OSINT\Backups\killswitch-state.json'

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

function Save-FirewallDefaultsIfAbsent {
    if (Test-Path -LiteralPath $stateFile) { return }
    $parent = Split-Path -Path $stateFile -Parent
    if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    $rows = @()
    foreach ($prof in (Get-NetFirewallProfile -ErrorAction SilentlyContinue)) {
        $rows += [PSCustomObject]@{
            Name                  = [string]$prof.Name
            DefaultOutboundAction = [string]$prof.DefaultOutboundAction
        }
    }
    $rows | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath $stateFile -Encoding ASCII
}

function Disable-OsintKillSwitch {
    $rules = Get-KillSwitchRules
    foreach ($r in $rules) {
        Remove-NetFirewallRule -Name $r.Name -ErrorAction SilentlyContinue
    }
    if (Test-Path -LiteralPath $stateFile) {
        try {
            $saved = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json
            foreach ($row in $saved) {
                if ($row.DefaultOutboundAction -in @('Allow', 'Block', 'NotConfigured')) {
                    Set-NetFirewallProfile -Name $row.Name -DefaultOutboundAction $row.DefaultOutboundAction -ErrorAction SilentlyContinue
                }
            }
        } catch {
            Set-NetFirewallProfile -Profile Domain, Private, Public -DefaultOutboundAction Allow -ErrorAction SilentlyContinue
        }
        Remove-Item -LiteralPath $stateFile -Force -ErrorAction SilentlyContinue
    } else {
        Set-NetFirewallProfile -Profile Domain, Private, Public -DefaultOutboundAction Allow -ErrorAction SilentlyContinue
    }
    Write-Host ("Kill-Switch disabled ({0} rule(s) removed, DefaultOutboundAction restored)." -f $rules.Count) -ForegroundColor Green
}

$existing = Get-KillSwitchRules
$isActive = ($existing.Count -gt 0) -or (Test-Path -LiteralPath $stateFile)
Write-Host ''
Write-Host '--- GulOS OSINT VPN Firewall Kill-Switch (WFP-Safe) ---' -ForegroundColor Cyan
Write-Host ("Current status: {0} ({1} rule(s))" -f $(if ($isActive) { 'ACTIVE' } else { 'OFF' }), $existing.Count)
Write-Host 'Uses DefaultOutboundAction=Block + explicit Allow rules (VPN tunnel, endpoint, DHCP, loopback).'
Write-Host ''
Write-Host '  1. Enable Kill-Switch (allow LAN RFC1918)'
Write-Host '  2. Enable Kill-Switch STRICT (block LAN too)'
Write-Host '  3. Disable Kill-Switch (remove rules & restore DefaultOutboundAction)'
Write-Host '  0. Back'
$c = Read-Host 'Select'

if ($c -eq '3') {
    Disable-OsintKillSwitch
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
    Write-Host 'Active adapters:'
    for ($i = 0; $i -lt $adapters.Count; $i++) {
        Write-Host ("  [{0}] {1} ({2})" -f ($i + 1), $adapters[$i].Name, $adapters[$i].InterfaceDescription)
    }

    $selVpn = Read-Host 'Select your VPN tunnel adapter number (e.g. WireGuard/Mullvad/TAP)'
    if (-not ($selVpn -match '^\d+$')) { exit 0 }
    $vIdx = [int]$selVpn - 1
    if ($vIdx -lt 0 -or $vIdx -ge $adapters.Count) { exit 0 }
    $vpnAd = $adapters[$vIdx]

    $endpointIp = (Read-Host 'Enter your VPN server endpoint IP to allow (or leave blank to allow UDP 51820/1194)').Trim()

    # Save baseline firewall DefaultOutboundAction BEFORE switching to Block
    Save-FirewallDefaultsIfAbsent

    # Clear previous GulOS rules before re-creating
    foreach ($r in (Get-KillSwitchRules)) {
        Remove-NetFirewallRule -Name $r.Name -ErrorAction SilentlyContinue
    }

    # 1. Always allow loopback
    New-NetFirewallRule -DisplayName ($rulePrefix + 'Allow-Loopback') -Direction Outbound -Action Allow -RemoteAddress '127.0.0.1', '::1' -Profile Any | Out-Null

    # 2. Allow DHCP lease renewal
    New-NetFirewallRule -DisplayName ($rulePrefix + 'Allow-DHCP') -Direction Outbound -Action Allow -Protocol UDP -LocalPort 68 -RemotePort 67 -Profile Any | Out-Null

    # 3. Allow ALL outbound traffic on the VPN tunnel interface
    New-NetFirewallRule -DisplayName ($rulePrefix + 'Allow-VPN-Interface') -Direction Outbound -Action Allow -InterfaceAlias $vpnAd.Name -Profile Any | Out-Null

    # 4. Allow VPN handshake/endpoint on physical interfaces
    if (-not [string]::IsNullOrWhiteSpace($endpointIp)) {
        New-NetFirewallRule -DisplayName ($rulePrefix + 'Allow-VPN-Endpoint') -Direction Outbound -Action Allow -RemoteAddress $endpointIp -Profile Any | Out-Null
    } else {
        New-NetFirewallRule -DisplayName ($rulePrefix + 'Allow-VPN-Ports') -Direction Outbound -Action Allow -Protocol UDP -RemotePort 51820, 1194 -Profile Any | Out-Null
    }

    # 5. Optionally allow RFC1918 LAN traffic
    if ($allowLan) {
        New-NetFirewallRule -DisplayName ($rulePrefix + 'Allow-LAN') -Direction Outbound -Action Allow -RemoteAddress '10.0.0.0/8', '172.16.0.0/12', '192.168.0.0/16' -Profile Any | Out-Null
    }

    # 6. Switch default outbound policy to Block (WFP-correct: Allow rules now take effect)
    Set-NetFirewallProfile -Profile Domain, Private, Public -DefaultOutboundAction Block | Out-Null

    Write-Host ("Kill-Switch ACTIVE (VPN interface allowed: '{0}'). Run option 3 anytime to restore." -f $vpnAd.Name) -ForegroundColor Green
}

Read-Host 'Press Enter to continue' | Out-Null
