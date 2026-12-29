# GulOS OSINT - 02 OPSEC System Settings (Timezone UTC & Location/Clipboard/Sync)

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('TimezoneUTC', 'LocationSyncOff')]
    [string]$Mode
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-OsintDirs

if ($Mode -eq 'TimezoneUTC') {
    try {
        Set-TimeZone -Id 'UTC' -ErrorAction Stop
        Write-OsintLog -Level OK -Component 'opsec' -Message 'System timezone set to UTC.'
    } catch {
        Write-OsintLog -Level WARN -Component 'opsec' -Message ("Failed to set timezone UTC: {0}" -f $_.Exception.Message)
    }
    exit 0
}

if ($Mode -eq 'LocationSyncOff') {
    # Disable system location & sensors
    $locPol = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors'
    if (-not (Test-Path -LiteralPath $locPol)) { New-Item -Path $locPol -Force | Out-Null }
    New-ItemProperty -LiteralPath $locPol -Name 'DisableLocation' -PropertyType DWord -Value 1 -Force | Out-Null
    New-ItemProperty -LiteralPath $locPol -Name 'DisableWindowsLocationProvider' -PropertyType DWord -Value 1 -Force | Out-Null

    # Disable clipboard history & cloud clipboard sync
    $sysPol = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'
    if (-not (Test-Path -LiteralPath $sysPol)) { New-Item -Path $sysPol -Force | Out-Null }
    New-ItemProperty -LiteralPath $sysPol -Name 'AllowClipboardHistory' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $sysPol -Name 'AllowCrossDeviceClipboard' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $sysPol -Name 'EnableCdp' -PropertyType DWord -Value 0 -Force | Out-Null

    # Disable Windows settings sync
    $syncPol = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\SettingSync'
    if (-not (Test-Path -LiteralPath $syncPol)) { New-Item -Path $syncPol -Force | Out-Null }
    New-ItemProperty -LiteralPath $syncPol -Name 'DisableSettingSync' -PropertyType DWord -Value 2 -Force | Out-Null
    New-ItemProperty -LiteralPath $syncPol -Name 'DisableSettingSyncUserOverride' -PropertyType DWord -Value 1 -Force | Out-Null

    Write-OsintLog -Level OK -Component 'opsec' -Message 'Disabled location, clipboard history and cloud sync policies.'
    exit 0
}

exit 0
