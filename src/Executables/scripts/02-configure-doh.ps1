# GulOS Playbook - 02 Configure DNS-over-HTTPS (DoH)
# Safe In-Place: applies only to active physical DHCP adapters without static DNS.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Quad9', 'Cloudflare', 'Mullvad')]
    [string]$Provider
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-GulOSDirs
Write-GulOSLog -Component 'doh' -Message ("Configuring DoH provider: {0}" -f $Provider)

$providers = @{
    'Quad9' = @{
        V4       = @('9.9.9.9', '149.112.112.112')
        V6       = @('2620:fe::fe', '2620:fe::9')
        Template = 'https://dns.quad9.net/dns-query'
    }
    'Cloudflare' = @{
        V4       = @('1.1.1.1', '1.0.0.1')
        V6       = @('2606:4700:4700::1111', '2606:4700:4700::1001')
        Template = 'https://cloudflare-dns.com/dns-query'
    }
    'Mullvad' = @{
        V4       = @('194.242.2.4', '194.242.2.2')
        V6       = @('2a07:e340::4', '2a07:e340::2')
        Template = 'https://base.dns.mullvad.net/dns-query'
    }
}

$cfg = $providers[$Provider]
$adapters = Get-ActivePhysicalDhcpAdapters

if ($null -eq $adapters -or @($adapters).Count -eq 0) {
    Write-GulOSLog -Level WARN -Component 'doh' -Message 'No eligible active physical DHCP adapters found. DNS left untouched.'
    exit 0
}

function Test-DnsResolutionHealthy {
    param([int]$WaitSeconds = 0)
    if ($WaitSeconds -gt 0) {
        Clear-DnsClientCache -ErrorAction SilentlyContinue
        Start-Sleep -Seconds $WaitSeconds
    }
    foreach ($hostName in @('github.com', 'one.one.one.one')) {
        try {
            $res = @(Resolve-DnsName -Name $hostName -Type A -ErrorAction Stop |
                Where-Object { $_.Type -eq 'A' -and -not [string]::IsNullOrWhiteSpace($_.IPAddress) })
            if ($res.Count -gt 0) { return $true }
        } catch { }
    }
    return $false
}

$dnsWasHealthy = Test-DnsResolutionHealthy -WaitSeconds 0

# Register DoH server templates (Windows 11 native DoH cmdlets)
if ($null -ne (Get-Command -Name 'Add-DnsClientDohServerAddress' -ErrorAction SilentlyContinue)) {
    foreach ($addr in ($cfg.V4 + $cfg.V6)) {
        try {
            $existing = Get-DnsClientDohServerAddress -ServerAddress $addr -ErrorAction SilentlyContinue
            if ($null -eq $existing) {
                Add-DnsClientDohServerAddress -ServerAddress $addr -DohTemplate $cfg.Template -AllowFallbackToUdp $true -AutoUpgrade $true -ErrorAction Stop
            } else {
                Set-DnsClientDohServerAddress -ServerAddress $addr -DohTemplate $cfg.Template -AllowFallbackToUdp $true -AutoUpgrade $true -ErrorAction SilentlyContinue
            }
        } catch {
            Write-GulOSLog -Level WARN -Component 'doh' -Message ("DoH template registration failed for {0}: {1}" -f $addr, $_.Exception.Message)
        }
    }
} else {
    Write-GulOSLog -Level WARN -Component 'doh' -Message 'Add-DnsClientDohServerAddress cmdlet not available.'
}

foreach ($adapter in $adapters) {
    try {
        Set-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -ServerAddresses $cfg.V4 -ErrorAction Stop
        Write-GulOSLog -Level OK -Component 'doh' -Message ("Applied IPv4 DoH DNS ({0}) to: {1}" -f $Provider, $adapter.Name)
    } catch {
        Write-GulOSLog -Level WARN -Component 'doh' -Message ("Failed to set IPv4 DNS on {0}: {1}" -f $adapter.Name, $_.Exception.Message)
    }

    # Apply IPv6 DNS only if IPv6 binding is enabled AND adapter has a routable unicast IPv6 address
    try {
        $v6Bind = Get-NetAdapterBinding -Name $adapter.Name -ComponentID 'ms_tcpip6' -ErrorAction SilentlyContinue
        if ($null -ne $v6Bind -and $v6Bind.Enabled) {
            $globalV6 = @(Get-NetIPAddress -InterfaceIndex $adapter.ifIndex -AddressFamily IPv6 -ErrorAction SilentlyContinue |
                Where-Object { $_.PrefixOrigin -ne 'WellKnown' -and $_.AddressState -eq 'Preferred' -and $_.IPAddress -notmatch '^fe80:' })
            if ($globalV6.Count -gt 0) {
                Set-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -ServerAddresses ($cfg.V4 + $cfg.V6) -ErrorAction SilentlyContinue
                Write-GulOSLog -Level OK -Component 'doh' -Message ("Applied IPv6 DoH DNS ({0}) to: {1}" -f $Provider, $adapter.Name)
            } else {
                Write-GulOSLog -Level INFO -Component 'doh' -Message ("No routable IPv6 address on {0}; IPv4-only DoH DNS configured." -f $adapter.Name)
            }
        }
    } catch {
        Write-GulOSLog -Level WARN -Component 'doh' -Message ("Skipped IPv6 DNS on {0}: {1}" -f $adapter.Name, $_.Exception.Message)
    }

    if ($dnsWasHealthy) {
        if (-not (Test-DnsResolutionHealthy -WaitSeconds 2)) {
            Set-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -ResetServerAddresses -ErrorAction SilentlyContinue
            Clear-DnsClientCache -ErrorAction SilentlyContinue
            Write-GulOSLog -Level WARN -Component 'doh' -Message ("DNS verification failed after applying {0} on {1}; rolled back to DHCP DNS to preserve connectivity." -f $Provider, $adapter.Name)
        }
    } else {
        Write-GulOSLog -Level INFO -Component 'doh' -Message ("System appears offline before DoH change; skipping live DNS verification for {0}." -f $adapter.Name)
    }
}

exit 0
