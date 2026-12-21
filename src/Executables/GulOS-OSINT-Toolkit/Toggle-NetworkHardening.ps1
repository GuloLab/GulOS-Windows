# GulOS OSINT Toolkit - Granular Network Hardening Toggles

$ErrorActionPreference = 'Continue'
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$p = New-Object Security.Principal.WindowsPrincipal($id)
if (-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'Administrator privileges required.' -ForegroundColor Red
    Read-Host 'Press Enter to continue' | Out-Null
    exit 1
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
