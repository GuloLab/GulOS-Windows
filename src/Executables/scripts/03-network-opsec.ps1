# GulOS OSINT - 03 Network OPSEC Hardening
# Safe In-Place: DNS/DoH never touches VPN, virtual or static DNS adapters.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('PublicProfile', 'DisableNetBIOS', 'DisableIPv6', 'WifiMacRandom', 'DoH')]
    [string]$Mode,

    [ValidateSet('Mullvad', 'Quad9', 'Cloudflare')]
    [string]$Provider = 'Mullvad'
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-OsintDirs

if ($Mode -eq 'PublicProfile') {
    $profiles = Get-NetConnectionProfile -ErrorAction SilentlyContinue
    foreach ($p in $profiles) {
        try {
            Set-NetConnectionProfile -InterfaceIndex $p.InterfaceIndex -NetworkCategory Public -ErrorAction Stop
            Write-OsintLog -Level OK -Component 'net-opsec' -Message ("Set network profile to Public on: {0}" -f $p.InterfaceAlias)
        } catch {
            Write-OsintLog -Level WARN -Component 'net-opsec' -Message ("Failed setting Public profile on {0}: {1}" -f $p.InterfaceAlias, $_.Exception.Message)
        }
    }
    exit 0
}

if ($Mode -eq 'DisableNetBIOS') {
    $adapters = Get-CimInstance -ClassName Win32_NetworkAdapterConfiguration -Filter 'IPEnabled = True' -ErrorAction SilentlyContinue
    foreach ($ad in $adapters) {
        try {
            # 2 = Disable NetBIOS over TCP/IP
            $res = Invoke-CimMethod -InputObject $ad -MethodName SetTcpipNetbios -Arguments @{ TcpipNetbiosOptions = 2 } -ErrorAction Stop
            if ($res.ReturnValue -eq 0) {
                Write-OsintLog -Level OK -Component 'net-opsec' -Message ("Disabled NetBIOS over TCP/IP on: {0}" -f $ad.Description)
            }
        } catch {
            Write-OsintLog -Level WARN -Component 'net-opsec' -Message ("Failed disabling NetBIOS on {0}: {1}" -f $ad.Description, $_.Exception.Message)
        }
    }
    exit 0
}

if ($Mode -eq 'DisableIPv6') {
    $phys = Get-NetAdapter -Physical -ErrorAction SilentlyContinue
    foreach ($ad in $phys) {
        try {
            Disable-NetAdapterBinding -Name $ad.Name -ComponentID 'ms_tcpip6' -ErrorAction Stop
            Write-OsintLog -Level OK -Component 'net-opsec' -Message ("Disabled IPv6 binding on: {0}" -f $ad.Name)
        } catch {
            Write-OsintLog -Level WARN -Component 'net-opsec' -Message ("Failed disabling IPv6 on {0}: {1}" -f $ad.Name, $_.Exception.Message)
        }
    }
    exit 0
}

if ($Mode -eq 'WifiMacRandom') {
    $wifiAdapters = Get-NetAdapter -Physical -ErrorAction SilentlyContinue |
        Where-Object { $_.PhysicalMediaType -match '802\.11|Wireless' -or $_.MediaType -match 'Native 802\.11' }
    if ($null -eq $wifiAdapters -or @($wifiAdapters).Count -eq 0) {
        Write-OsintLog -Level INFO -Component 'net-opsec' -Message 'No physical Wi-Fi adapter detected.'
        exit 0
    }
    $classRoot = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}'
    $classKeys = Get-ChildItem -Path $classRoot -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^\d{4}$' }
    foreach ($ad in $wifiAdapters) {
        foreach ($ck in $classKeys) {
            $props = Get-ItemProperty -LiteralPath $ck.PSPath -ErrorAction SilentlyContinue
            if ($null -ne $props -and $props.NetCfgInstanceId -eq $ad.InterfaceGuid) {
                New-ItemProperty -LiteralPath $ck.PSPath -Name 'MacRandomizationEnabled' -PropertyType DWord -Value 1 -Force -ErrorAction SilentlyContinue | Out-Null
                Write-OsintLog -Level OK -Component 'net-opsec' -Message ("Enabled Wi-Fi MAC randomization on: {0}" -f $ad.Name)
                break
            }
        }
    }
    exit 0
}

if ($Mode -eq 'DoH') {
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

    $providers = @{
        'Mullvad'    = @{ V4 = @('194.242.2.4', '194.242.2.2'); V6 = @('2a07:e340::4', '2a07:e340::2'); Template = 'https://base.dns.mullvad.net/dns-query' }
        'Quad9'      = @{ V4 = @('9.9.9.9', '149.112.112.112'); V6 = @('2620:fe::fe', '2620:fe::9'); Template = 'https://dns.quad9.net/dns-query' }
        'Cloudflare' = @{ V4 = @('1.1.1.1', '1.0.0.1'); V6 = @('2606:4700:4700::1111', '2606:4700:4700::1001'); Template = 'https://cloudflare-dns.com/dns-query' }
    }
    $cfg = $providers[$Provider]
    $adapters = Get-ActivePhysicalDhcpAdapters
    if ($null -eq $adapters -or @($adapters).Count -eq 0) {
        Write-OsintLog -Level WARN -Component 'doh' -Message 'No eligible active physical DHCP adapters found.'
        exit 0
    }
    $dnsWasHealthy = Test-DnsResolutionHealthy -WaitSeconds 0
    if ($null -ne (Get-Command -Name 'Add-DnsClientDohServerAddress' -ErrorAction SilentlyContinue)) {
        foreach ($addr in ($cfg.V4 + $cfg.V6)) {
            $existing = Get-DnsClientDohServerAddress -ServerAddress $addr -ErrorAction SilentlyContinue
            if ($null -eq $existing) {
                Add-DnsClientDohServerAddress -ServerAddress $addr -DohTemplate $cfg.Template -AllowFallbackToUdp $true -AutoUpgrade $true -ErrorAction SilentlyContinue
            } else {
                Set-DnsClientDohServerAddress -ServerAddress $addr -DohTemplate $cfg.Template -AllowFallbackToUdp $true -AutoUpgrade $true -ErrorAction SilentlyContinue
            }
        }
    }
    foreach ($adapter in $adapters) {
        Set-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -ServerAddresses $cfg.V4 -ErrorAction SilentlyContinue
        Write-OsintLog -Level OK -Component 'doh' -Message ("Applied IPv4 DoH ({0}) to: {1}" -f $Provider, $adapter.Name)
        $v6Bind = Get-NetAdapterBinding -Name $adapter.Name -ComponentID 'ms_tcpip6' -ErrorAction SilentlyContinue
        if ($null -ne $v6Bind -and $v6Bind.Enabled) {
            $globalV6 = @(Get-NetIPAddress -InterfaceIndex $adapter.ifIndex -AddressFamily IPv6 -ErrorAction SilentlyContinue |
                Where-Object { $_.PrefixOrigin -ne 'WellKnown' -and $_.AddressState -eq 'Preferred' -and $_.IPAddress -notmatch '^fe80:' })
            if ($globalV6.Count -gt 0) {
                Set-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -ServerAddresses ($cfg.V4 + $cfg.V6) -ErrorAction SilentlyContinue
                Write-OsintLog -Level OK -Component 'doh' -Message ("Applied IPv6 DoH ({0}) to: {1}" -f $Provider, $adapter.Name)
            }
        }
        if ($dnsWasHealthy) {
            if (-not (Test-DnsResolutionHealthy -WaitSeconds 2)) {
                Set-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -ResetServerAddresses -ErrorAction SilentlyContinue
                Clear-DnsClientCache -ErrorAction SilentlyContinue
                Write-OsintLog -Level WARN -Component 'doh' -Message ("DNS verification failed after applying {0} on {1}; rolled back to DHCP DNS to preserve connectivity." -f $Provider, $adapter.Name)
            }
        } else {
            Write-OsintLog -Level INFO -Component 'doh' -Message ("System appears offline before DoH change; skipping live DNS verification for {0}." -f $adapter.Name)
        }
    }
}

exit 0
