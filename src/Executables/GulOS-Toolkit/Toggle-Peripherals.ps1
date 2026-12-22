# GulOS Toolkit - Toggle Peripherals (Printers, Bluetooth, Windows Search)

param(
    [ValidateSet('', 'Status', 'ToggleSpooler', 'ToggleBluetooth', 'ToggleSearch')][string]$Action = '',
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

function Switch-ServiceState {
    param(
        [string]$ServiceName,
        [string]$EnableStartup = 'Automatic'
    )
    $svc = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
    if ($null -eq $svc) {
        Write-Host ("Service not found: {0}" -f $ServiceName) -ForegroundColor Yellow
        return
    }
    $cim = Get-CimInstance -ClassName Win32_Service -Filter "Name='$ServiceName'" -ErrorAction SilentlyContinue
    if ($cim.StartMode -eq 'Disabled') {
        Set-Service -Name $ServiceName -StartupType $EnableStartup -ErrorAction SilentlyContinue
        Start-Service -Name $ServiceName -ErrorAction SilentlyContinue
        Write-Host ("Enabled and started {0} ({1})." -f $ServiceName, $EnableStartup) -ForegroundColor Green
    } else {
        Stop-Service -Name $ServiceName -Force -ErrorAction SilentlyContinue
        Set-Service -Name $ServiceName -StartupType Disabled -ErrorAction SilentlyContinue
        Write-Host ("Stopped and disabled {0}." -f $ServiceName) -ForegroundColor Yellow
    }
}

if (-not [string]::IsNullOrWhiteSpace($Action)) {
    switch ($Action) {
        'Status' {
            foreach ($pair in @(
                @{ Name = 'Spooler'; Label = 'Print Spooler' },
                @{ Name = 'bthserv'; Label = 'Bluetooth' },
                @{ Name = 'WSearch'; Label = 'Windows Search' }
            )) {
                $cim = Get-CimInstance -ClassName Win32_Service -Filter ("Name='{0}'" -f $pair.Name) -ErrorAction SilentlyContinue
                $info = if ($null -ne $cim) { "{0} / {1}" -f $cim.StartMode, $cim.State } else { 'Missing' }
                Write-Output ("{0,-16} ({1}): {2}" -f $pair.Label, $pair.Name, $info)
            }
        }
        'ToggleSpooler'   { Switch-ServiceState -ServiceName 'Spooler' -EnableStartup 'Automatic' }
        'ToggleBluetooth' { Switch-ServiceState -ServiceName 'bthserv' -EnableStartup 'Manual' }
        'ToggleSearch'    { Switch-ServiceState -ServiceName 'WSearch' -EnableStartup 'Automatic' }
    }
    exit 0
}

while ($true) {
    Write-Host ''
    Write-Host '--- Toggle Optional Peripherals ---' -ForegroundColor Cyan
    foreach ($pair in @(
        @{ Key = '1'; Name = 'Spooler'; Label = 'Print Spooler (Printers)' },
        @{ Key = '2'; Name = 'bthserv'; Label = 'Bluetooth Support' },
        @{ Key = '3'; Name = 'WSearch'; Label = 'Windows Search Indexing' }
    )) {
        $cim = Get-CimInstance -ClassName Win32_Service -Filter ("Name='{0}'" -f $pair.Name) -ErrorAction SilentlyContinue
        $info = if ($null -ne $cim) { "{0} / {1}" -f $cim.StartMode, $cim.State } else { 'Missing' }
        Write-Host ("  {0}. Toggle {1,-26} [{2}]" -f $pair.Key, $pair.Label, $info)
    }
    Write-Host '  0. Back'
    $c = Read-Host 'Select'

    switch ($c) {
        '1' { Switch-ServiceState -ServiceName 'Spooler' -EnableStartup 'Automatic' }
        '2' { Switch-ServiceState -ServiceName 'bthserv' -EnableStartup 'Manual' }
        '3' { Switch-ServiceState -ServiceName 'WSearch' -EnableStartup 'Automatic' }
        '0' { return }
        default { Write-Host 'Invalid choice.' -ForegroundColor Yellow }
    }
}
