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
        return $false
    }
    $cim = Get-CimInstance -ClassName Win32_Service -Filter "Name='$ServiceName'" -ErrorAction SilentlyContinue
    try {
        if ($cim.StartMode -eq 'Disabled') {
            Set-Service -Name $ServiceName -StartupType $EnableStartup -ErrorAction Stop
            Start-Service -Name $ServiceName -ErrorAction Stop
            Write-Host ("Enabled and started {0} ({1})." -f $ServiceName, $EnableStartup) -ForegroundColor Green
        } else {
            # Disable first: a service that refuses to stop now will at least stay off after a reboot
            Set-Service -Name $ServiceName -StartupType Disabled -ErrorAction Stop
            Stop-Service -Name $ServiceName -Force -ErrorAction Stop
            Write-Host ("Stopped and disabled {0}." -f $ServiceName) -ForegroundColor Yellow
        }
        return $true
    } catch {
        $now = (Get-CimInstance -ClassName Win32_Service -Filter "Name='$ServiceName'" -ErrorAction SilentlyContinue)
        Write-Host ("FAILED on {0}: {1} Current state: {2} / {3}." -f $ServiceName, $_.Exception.Message, $now.StartMode, $now.State) -ForegroundColor Red
        return $false
    }
}

if (-not [string]::IsNullOrWhiteSpace($Action)) {
    $ok = $true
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
        'ToggleSpooler'   { $ok = Switch-ServiceState -ServiceName 'Spooler' -EnableStartup 'Automatic' }
        'ToggleBluetooth' { $ok = Switch-ServiceState -ServiceName 'bthserv' -EnableStartup 'Manual' }
        'ToggleSearch'    { $ok = Switch-ServiceState -ServiceName 'WSearch' -EnableStartup 'Automatic' }
    }
    if (-not $ok) { exit 1 }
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
        '1' { $null = Switch-ServiceState -ServiceName 'Spooler' -EnableStartup 'Automatic' }
        '2' { $null = Switch-ServiceState -ServiceName 'bthserv' -EnableStartup 'Manual' }
        '3' { $null = Switch-ServiceState -ServiceName 'WSearch' -EnableStartup 'Automatic' }
        '0' { return }
        default { Write-Host 'Invalid choice.' -ForegroundColor Yellow }
    }
}
