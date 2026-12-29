# GulOS Lite - 02 Configure Privacy DNS / DoH
# Win11 (build >= 22000): native DoH template + auto-upgrade.
# Win10 (19045): clean IPv4 DNS servers.
# Verifies DNS resolution via Resolve-DnsName and rolls back to DHCP on failure.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Quad9', 'Cloudflare', 'Mullvad')]
    [string]$Provider
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

$providers = @{
    Quad9      = @{ IPv4 = @('9.9.9.9', '149.112.112.112'); IPv6 = @('2620:fe::fe', '2620:fe::9'); Template = 'https://dns.quad9.net/dns-query' }
    Cloudflare = @{ IPv4 = @('1.1.1.1', '1.0.0.1');         IPv6 = @('2606:4700:4700::1111', '2606:4700:4700::1001'); Template = 'https://cloudflare-dns.com/dns-query' }
    Mullvad    = @{ IPv4 = @('194.242.2.4');                IPv6 = @('2a07:e340::4'); Template = 'https://base.dns.mullvad.net/dns-query' }
}

$cfg = $providers[$Provider]
$build = Get-WindowsBuildNumber
$isWin11 = ($build -ge 22000)

$adapters = @(Get-ActivePhysicalDhcpAdapters)
if ($adapters.Count -eq 0) {
    Write-GulOSLog -Level INFO -Component 'dns' -Message 'No eligible physical DHCP adapter found (VPN/static DNS preserved).'
    exit 0
}

# Register native DoH templates on Windows 11
if ($isWin11 -and (Get-Command -Name 'Set-DnsClientDohServerAddress' -ErrorAction SilentlyContinue)) {
    foreach ($ip in @($cfg.IPv4 + $cfg.IPv6)) {
        try {
            $existing = Get-DnsClientDohServerAddress -ServerAddress $ip -ErrorAction SilentlyContinue
            if ($null -ne $existing) {
                Set-DnsClientDohServerAddress -ServerAddress $ip -DohTemplate $cfg.Template -AllowFallbackToUdp $true -AutoUpgrade $true -ErrorAction Stop | Out-Null
            } else {
                Add-DnsClientDohServerAddress -ServerAddress $ip -DohTemplate $cfg.Template -AllowFallbackToUdp $true -AutoUpgrade $true -ErrorAction Stop | Out-Null
            }
        } catch {
            Write-GulOSLog -Level WARN -Component 'dns' -Message ("DoH registration failed for {0}: {1}" -f $ip, $_.Exception.Message)
        }
    }
}

foreach ($ad in $adapters) {
    try {
        Set-DnsClientServerAddress -InterfaceIndex $ad.ifIndex -ServerAddresses $cfg.IPv4 -ErrorAction Stop
        Clear-DnsClientCache -ErrorAction SilentlyContinue
        $probe = Resolve-DnsName -Name 'microsoft.com' -Type A -DnsOnly -QuickTimeout -ErrorAction Stop
        if ($null -eq $probe) { throw 'Empty DNS probe result' }
        $modeLabel = if ($isWin11) { 'DoH+IPv4' } else { 'IPv4-DNS' }
        Write-GulOSLog -Level OK -Component 'dns' -Message ("Applied {0} ({1}) on '{2}'." -f $Provider, $modeLabel, $ad.Name)
    } catch {
        Write-GulOSLog -Level WARN -Component 'dns' -Message ("DNS probe failed for {0} on '{1}' ({2}). Rolling back to DHCP." -f $Provider, $ad.Name, $_.Exception.Message)
        try {
            Set-DnsClientServerAddress -InterfaceIndex $ad.ifIndex -ResetServerAddresses -ErrorAction SilentlyContinue
            Clear-DnsClientCache -ErrorAction SilentlyContinue
        } catch { }
    }
}

exit 0
