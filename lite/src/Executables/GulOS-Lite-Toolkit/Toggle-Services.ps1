# GulOS Lite Toolkit - Optional Non-Security Services Toggle

param(
    [ValidateSet('Status', 'WSearch', 'SysMain', 'Spooler', 'bthserv')]
    [string]$Service = 'Status',
    [switch]$StatusOnly,
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'

$managed = @('WSearch', 'SysMain', 'Spooler', 'bthserv')

function Switch-LiteService {
    param([Parameter(Mandatory = $true)][string]$ServiceName)
    $svc = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
    if ($null -eq $svc) {
        Write-Host ("Service not found: {0}" -f $ServiceName)
        return $false
    }
    $cim = Get-CimInstance -ClassName Win32_Service -Filter ("Name='{0}'" -f $ServiceName) -ErrorAction SilentlyContinue
    $isDisabled = ($null -ne $cim -and $cim.StartMode -eq 'Disabled')
    try {
        if ($isDisabled) {
            Set-Service -Name $ServiceName -StartupType Automatic -ErrorAction Stop
            Start-Service -Name $ServiceName -ErrorAction SilentlyContinue
            Write-Host ("Enabled and started: {0}" -f $ServiceName)
        } else {
            Set-Service -Name $ServiceName -StartupType Disabled -ErrorAction Stop
            if ($svc.Status -eq 'Running') { Stop-Service -Name $ServiceName -Force -ErrorAction SilentlyContinue }
            Write-Host ("Stopped and disabled: {0}" -f $ServiceName)
        }
        return $true
    } catch {
        Write-Host ("Failed to toggle {0}: {1}" -f $ServiceName, $_.Exception.Message) -ForegroundColor Red
        return $false
    }
}

if ($StatusOnly -or $Service -eq 'Status') {
    foreach ($name in $managed) {
        $s = Get-Service -Name $name -ErrorAction SilentlyContinue
        if ($null -eq $s) {
            Write-Host ("{0,-10} : absent" -f $name)
        } else {
            $c = Get-CimInstance -ClassName Win32_Service -Filter ("Name='{0}'" -f $name) -ErrorAction SilentlyContinue
            $mode = if ($c) { $c.StartMode } else { '?' }
            Write-Host ("{0,-10} : Status={1}, StartMode={2}" -f $name, $s.Status, $mode)
        }
    }
    exit 0
}

$ok = Switch-LiteService -ServiceName $Service
exit $(if ($ok) { 0 } else { 1 })
