# GulOS Lite Toolkit - Toggle Windows Update Driver Inclusion

param(
    [ValidateSet('Status', 'Exclude', 'Include')]
    [string]$Action = 'Status',
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'
$wuKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
$dsKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching'
$dmKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Device Metadata'

if ($Action -eq 'Status') {
    $v = (Get-ItemProperty -LiteralPath $wuKey -Name 'ExcludeWUDriversInQualityUpdate' -ErrorAction SilentlyContinue).ExcludeWUDriversInQualityUpdate
    Write-Host ("ExcludeWUDriversInQualityUpdate : {0}" -f $(if ($null -eq $v) { 'not set (drivers included)' } else { $v }))
    exit 0
}

foreach ($k in @($wuKey, $dsKey, $dmKey)) { if (-not (Test-Path -LiteralPath $k)) { New-Item -Path $k -Force | Out-Null } }
if ($Action -eq 'Exclude') {
    New-ItemProperty -LiteralPath $wuKey -Name 'ExcludeWUDriversInQualityUpdate' -PropertyType DWord -Value 1 -Force | Out-Null
    New-ItemProperty -LiteralPath $dsKey -Name 'SearchOrderConfig' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $dmKey -Name 'PreventDeviceMetadataFromNetwork' -PropertyType DWord -Value 1 -Force | Out-Null
    Write-Host 'Drivers excluded from Windows Update (security patches remain active).'
} else {
    New-ItemProperty -LiteralPath $wuKey -Name 'ExcludeWUDriversInQualityUpdate' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $dsKey -Name 'SearchOrderConfig' -PropertyType DWord -Value 1 -Force | Out-Null
    New-ItemProperty -LiteralPath $dmKey -Name 'PreventDeviceMetadataFromNetwork' -PropertyType DWord -Value 0 -Force | Out-Null
    Write-Host 'Drivers included in Windows Update again.'
}
exit 0
