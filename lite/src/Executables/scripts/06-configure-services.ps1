# GulOS Lite - 06 Configure Non-Security Services
# Never disables Defender, Firewall, Security Center, BitLocker, Windows Update or UCPD.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Core', 'WSearch', 'SysMain', 'Spooler', 'Bluetooth')]
    [string]$Group
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

$groups = @{
    Core      = @('DiagTrack', 'dmwappushservice', 'MapsBroker', 'RetailDemo', 'RemoteRegistry', 'WerSvc')
    WSearch   = @('WSearch')
    SysMain   = @('SysMain')
    Spooler   = @('Spooler')
    Bluetooth = @('bthserv')
}

foreach ($svcName in $groups[$Group]) {
    $svc = Get-Service -Name $svcName -ErrorAction SilentlyContinue
    if ($null -eq $svc) {
        Write-GulOSLog -Level INFO -Component 'services' -Message ("Service absent on this OS: {0}" -f $svcName)
        continue
    }
    try {
        Set-Service -Name $svcName -StartupType Disabled -ErrorAction Stop
        if ($svc.Status -eq 'Running') {
            Stop-Service -Name $svcName -Force -ErrorAction SilentlyContinue
        }
        Write-GulOSLog -Level OK -Component 'services' -Message ("Disabled non-security service: {0}" -f $svcName)
    } catch {
        Write-GulOSLog -Level WARN -Component 'services' -Message ("Could not disable service {0}: {1}" -f $svcName, $_.Exception.Message)
    }
}
exit 0
