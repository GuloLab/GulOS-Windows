# GulOS OSINT Toolkit - Granular Network Hardening Toggles

param(
    [ValidateSet('', 'Status', 'PublicOn', 'PublicOff', 'Ipv6Off', 'Ipv6On', 'NetBiosOff', 'NetBiosOn', 'MdnsOff', 'MdnsOn', 'FlushDns', 'DohMullvad', 'DohQuad9', 'DohCloudflare', 'DohReset')][string]$Action = '',
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$p = New-Object Security.Principal.WindowsPrincipal($id)
if ($Action -ne 'Status' -and -not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Output 'Administrator privileges required.'
    if (-not $NoPrompt) { Read-Host 'Press Enter to continue' | Out-Null }
    exit 1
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

function Set-OsintDohProvider {
    param([ValidateSet('Mullvad', 'Quad9', 'Cloudflare')][string]$Provider)
    $providers = @{
        'Mullvad'    = @{ V4 = @('194.242.2.4', '194.242.2.2'); Template = 'https://base.dns.mullvad.net/dns-query' }
        'Quad9'      = @{ V4 = @('9.9.9.9', '149.112.112.112'); Template = 'https://dns.quad9.net/dns-query' }
        'Cloudflare' = @{ V4 = @('1.1.1.1', '1.0.0.1'); Template = 'https://cloudflare-dns.com/dns-query' }
    }
    $cfg = $providers[$Provider]
    $excludePat = '(?i)(TAP|TUN|Wintun|WireGuard|Tailscale|ZeroTier|OpenVPN|Hyper-V|vEthernet|WSL|Loopback|VMware|VirtualBox|Bluetooth|Cisco|Fortinet|AnyConnect|NordLynx|Proton|Mullvad)'
    $adapters = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object {
        $_.Status -eq 'Up' -and $_.Name -notmatch $excludePat -and $_.InterfaceDescription -notmatch $excludePat
    })
    if ($adapters.Count -eq 0) {
        Write-Output 'No active physical non-VPN adapter found.'
        return
    }
    $wasHealthy = Test-DnsResolutionHealthy -WaitSeconds 0
    if ($null -ne (Get-Command -Name 'Add-DnsClientDohServerAddress' -ErrorAction SilentlyContinue)) {
        foreach ($addr in $cfg.V4) {
            $ex = Get-DnsClientDohServerAddress -ServerAddress $addr -ErrorAction SilentlyContinue
            if ($null -eq $ex) {
                Add-DnsClientDohServerAddress -ServerAddress $addr -DohTemplate $cfg.Template -AllowFallbackToUdp $true -AutoUpgrade $true -ErrorAction SilentlyContinue | Out-Null
            } else {
                Set-DnsClientDohServerAddress -ServerAddress $addr -DohTemplate $cfg.Template -AllowFallbackToUdp $true -AutoUpgrade $true -ErrorAction SilentlyContinue | Out-Null
            }
        }
    }
    foreach ($ad in $adapters) {
        Set-DnsClientServerAddress -InterfaceIndex $ad.ifIndex -ServerAddresses $cfg.V4 -ErrorAction SilentlyContinue
        Write-Output ("Applied DoH ({0}) to {1} ({2})." -f $Provider, $ad.Name, ($cfg.V4 -join ', '))
        if ($wasHealthy) {
            if (-not (Test-DnsResolutionHealthy -WaitSeconds 2)) {
                Set-DnsClientServerAddress -InterfaceIndex $ad.ifIndex -ResetServerAddresses -ErrorAction SilentlyContinue
                Clear-DnsClientCache -ErrorAction SilentlyContinue
                Write-Output ("WARN: DNS check failed after applying {0} on {1}; rolled back to DHCP DNS." -f $Provider, $ad.Name)
            } else {
                Write-Output ("DNS verification OK on {0}." -f $ad.Name)
            }
        } else {
            Write-Output ("System appeared offline before DoH change; skipped live DNS verification on {0}." -f $ad.Name)
        }
    }
}

function Invoke-NetHardeningAction([string]$Mode) {
    switch ($Mode) {
        'Status' {
            $profs = @(Get-NetConnectionProfile -ErrorAction SilentlyContinue | ForEach-Object { "{0}={1}" -f $_.InterfaceAlias, $_.NetworkCategory })
            Write-Output ("Profiles : {0}" -f ($profs -join ', '))
            $v6 = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | ForEach-Object {
                $b = Get-NetAdapterBinding -Name $_.Name -ComponentID 'ms_tcpip6' -ErrorAction SilentlyContinue
                "{0}={1}" -f $_.Name, $(if ($b -and $b.Enabled) { 'ON' } else { 'OFF' })
            })
            Write-Output ("IPv6     : {0}" -f ($v6 -join ', '))
            $dnsRows = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | ForEach-Object {
                $ds = (Get-DnsClientServerAddress -InterfaceIndex $_.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue).ServerAddresses
                "{0}=[{1}]" -f $_.Name, (($ds | ForEach-Object { [string]$_ }) -join ', ')
            })
            Write-Output ("DNS IPv4 : {0}" -f ($dnsRows -join '; '))
            $mdns = (Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters' -Name 'EnableMDNS' -ErrorAction SilentlyContinue).EnableMDNS
            Write-Output ("mDNS     : {0}" -f $(if ($mdns -eq 0) { 'OFF' } else { 'DEFAULT' }))
        }
        'PublicOn' {
            Get-NetConnectionProfile -ErrorAction SilentlyContinue | ForEach-Object {
                Set-NetConnectionProfile -InterfaceIndex $_.InterfaceIndex -NetworkCategory Public -ErrorAction SilentlyContinue
            }
            Write-Output 'Active profiles set to Public.'
        }
        'PublicOff' {
            Get-NetConnectionProfile -ErrorAction SilentlyContinue | ForEach-Object {
                Set-NetConnectionProfile -InterfaceIndex $_.InterfaceIndex -NetworkCategory Private -ErrorAction SilentlyContinue
            }
            Write-Output 'Active profiles set to Private.'
        }
        'Ipv6Off' {
            Get-NetAdapter -Physical -ErrorAction SilentlyContinue | ForEach-Object {
                Disable-NetAdapterBinding -Name $_.Name -ComponentID 'ms_tcpip6' -ErrorAction SilentlyContinue
            }
            Write-Output 'IPv6 binding disabled on physical adapters.'
        }
        'Ipv6On' {
            Get-NetAdapter -Physical -ErrorAction SilentlyContinue | ForEach-Object {
                Enable-NetAdapterBinding -Name $_.Name -ComponentID 'ms_tcpip6' -ErrorAction SilentlyContinue
            }
            Write-Output 'IPv6 binding enabled on physical adapters.'
        }
        'NetBiosOff' {
            Get-CimInstance Win32_NetworkAdapterConfiguration -Filter 'IPEnabled = True' -ErrorAction SilentlyContinue | ForEach-Object {
                Invoke-CimMethod -InputObject $_ -MethodName SetTcpipNetbios -Arguments @{ TcpipNetbiosOptions = 2 } | Out-Null
            }
            Write-Output 'NetBIOS over TCP/IP disabled.'
        }
        'NetBiosOn' {
            Get-CimInstance Win32_NetworkAdapterConfiguration -Filter 'IPEnabled = True' -ErrorAction SilentlyContinue | ForEach-Object {
                Invoke-CimMethod -InputObject $_ -MethodName SetTcpipNetbios -Arguments @{ TcpipNetbiosOptions = 0 } | Out-Null
            }
            Write-Output 'NetBIOS over TCP/IP restored to default.'
        }
        'MdnsOff' {
            $k = 'HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters'
            New-ItemProperty -LiteralPath $k -Name 'EnableMDNS' -PropertyType DWord -Value 0 -Force | Out-Null
            Write-Output 'Windows mDNS disabled (EnableMDNS=0).'
        }
        'MdnsOn' {
            $k = 'HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters'
            Remove-ItemProperty -LiteralPath $k -Name 'EnableMDNS' -ErrorAction SilentlyContinue
            Write-Output 'Windows mDNS restored to default.'
        }
        'FlushDns' {
            & ipconfig.exe /flushdns | Out-Null
            & arp.exe -d * 2>&1 | Out-Null
            Write-Output 'DNS cache and ARP table flushed.'
        }
        'DohMullvad'    { Set-OsintDohProvider -Provider 'Mullvad' }
        'DohQuad9'      { Set-OsintDohProvider -Provider 'Quad9' }
        'DohCloudflare' { Set-OsintDohProvider -Provider 'Cloudflare' }
        'DohReset' {
            Get-NetAdapter -Physical -ErrorAction SilentlyContinue | ForEach-Object {
                Set-DnsClientServerAddress -InterfaceIndex $_.ifIndex -ResetServerAddresses -ErrorAction SilentlyContinue
                Write-Output ("Reset DNS to DHCP on {0}." -f $_.Name)
            }
            Clear-DnsClientCache -ErrorAction SilentlyContinue
        }
    }
}

if (-not [string]::IsNullOrWhiteSpace($Action)) {
    Invoke-NetHardeningAction -Mode $Action
    exit 0
}

while ($true) {
    Write-Host ''
    Write-Host '--- Network Hardening Toggles ---' -ForegroundColor Cyan
    Write-Host '  1. Set active network profiles to Public (block discovery/shares)'
    Write-Host '  2. Set active network profiles to Private'
    Write-Host '  3. Disable IPv6 binding on physical adapters'
    Write-Host '  4. Enable IPv6 binding on physical adapters'
    Write-Host '  5. Disable NetBIOS over TCP/IP'
    Write-Host '  6. Enable NetBIOS over TCP/IP (default)'
    Write-Host '  7. Disable Windows mDNS (EnableMDNS=0)'
    Write-Host '  8. Enable Windows mDNS (default)'
    Write-Host '  9. Flush DNS cache & ARP table'
    Write-Host '  0. Back'
    $c = Read-Host 'Select'

    switch ($c) {
        '1' {
            Get-NetConnectionProfile -ErrorAction SilentlyContinue | ForEach-Object {
                Set-NetConnectionProfile -InterfaceIndex $_.InterfaceIndex -NetworkCategory Public -ErrorAction SilentlyContinue
            }
            Write-Host 'Active profiles set to Public.' -ForegroundColor Green
        }
        '2' {
            Get-NetConnectionProfile -ErrorAction SilentlyContinue | ForEach-Object {
                Set-NetConnectionProfile -InterfaceIndex $_.InterfaceIndex -NetworkCategory Private -ErrorAction SilentlyContinue
            }
            Write-Host 'Active profiles set to Private.' -ForegroundColor Green
        }
        '3' {
            Get-NetAdapter -Physical -ErrorAction SilentlyContinue | ForEach-Object {
                Disable-NetAdapterBinding -Name $_.Name -ComponentID 'ms_tcpip6' -ErrorAction SilentlyContinue
            }
            Write-Host 'IPv6 binding disabled on physical adapters.' -ForegroundColor Yellow
        }
        '4' {
            Get-NetAdapter -Physical -ErrorAction SilentlyContinue | ForEach-Object {
                Enable-NetAdapterBinding -Name $_.Name -ComponentID 'ms_tcpip6' -ErrorAction SilentlyContinue
            }
            Write-Host 'IPv6 binding enabled on physical adapters.' -ForegroundColor Green
        }
        '5' {
            Get-CimInstance Win32_NetworkAdapterConfiguration -Filter 'IPEnabled = True' -ErrorAction SilentlyContinue | ForEach-Object {
                Invoke-CimMethod -InputObject $_ -MethodName SetTcpipNetbios -Arguments @{ TcpipNetbiosOptions = 2 } | Out-Null
            }
            Write-Host 'NetBIOS over TCP/IP disabled.' -ForegroundColor Green
        }
        '6' {
            Get-CimInstance Win32_NetworkAdapterConfiguration -Filter 'IPEnabled = True' -ErrorAction SilentlyContinue | ForEach-Object {
                Invoke-CimMethod -InputObject $_ -MethodName SetTcpipNetbios -Arguments @{ TcpipNetbiosOptions = 0 } | Out-Null
            }
            Write-Host 'NetBIOS over TCP/IP restored to default.' -ForegroundColor Green
        }
        '7' {
            $k = 'HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters'
            New-ItemProperty -LiteralPath $k -Name 'EnableMDNS' -PropertyType DWord -Value 0 -Force | Out-Null
            Write-Host 'Windows mDNS disabled (EnableMDNS=0).' -ForegroundColor Green
        }
        '8' {
            $k = 'HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\Parameters'
            Remove-ItemProperty -LiteralPath $k -Name 'EnableMDNS' -ErrorAction SilentlyContinue
            Write-Host 'Windows mDNS restored to default.' -ForegroundColor Green
        }
        '9' {
            & ipconfig.exe /flushdns | Out-Null
            & arp.exe -d * 2>&1 | Out-Null
            Write-Host 'DNS cache and ARP table flushed.' -ForegroundColor Green
        }
        '0' { return }
        default { Write-Host 'Invalid choice.' -ForegroundColor Yellow }
    }
}
