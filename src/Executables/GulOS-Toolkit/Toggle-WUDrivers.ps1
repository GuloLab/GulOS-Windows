# GulOS Toolkit - Toggle Windows Update Driver Updates

param(
    [ValidateSet('', 'Status', 'Block', 'Allow')][string]$Action = '',
    [switch]$NoPrompt
)

# A failed write stops here with exit code 1 instead of being followed by a success message
$ErrorActionPreference = 'Stop'
trap {
    Write-Host ("FAILED: {0}" -f $_.Exception.Message) -ForegroundColor Red
    if (-not $NoPrompt -and [string]::IsNullOrWhiteSpace($Action)) { Read-Host 'Press Enter to continue' | Out-Null }
    exit 1
}
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$p = New-Object Security.Principal.WindowsPrincipal($id)
if ($Action -ne 'Status' -and -not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Output 'Administrator privileges required.'
    if (-not $NoPrompt) { Read-Host 'Press Enter to continue' | Out-Null }
    exit 1
}

$wuKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
$dsKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching'
$dmKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Device Metadata'
$cur = (Get-ItemProperty -LiteralPath $wuKey -Name 'ExcludeWUDriversInQualityUpdate' -ErrorAction SilentlyContinue).ExcludeWUDriversInQualityUpdate
$curHome = (Get-ItemProperty -LiteralPath $dsKey -Name 'SearchOrderConfig' -ErrorAction SilentlyContinue).SearchOrderConfig

Write-Host ''
Write-Host '--- Windows Update Driver Delivery (Home & Pro) ---' -ForegroundColor Cyan
Write-Host ("Pro Policy  ExcludeWUDriversInQualityUpdate : {0} (1 = excluded, 0 = allowed)" -f $cur)
Write-Host ("Home Parity DriverSearching\SearchOrderConfig : {0} (0 = excluded, 1 = allowed)" -f $curHome)
Write-Host 'Security updates remain 100% active in both modes.'
if ($Action -eq 'Status') {
    Write-Output ("ExcludeWUDriversInQualityUpdate={0} (1=excluded), SearchOrderConfig={1} (0=excluded)" -f $cur, $curHome)
    exit 0
}
if ($Action -eq 'Block') {
    if (-not (Test-Path -LiteralPath $wuKey)) { New-Item -Path $wuKey -Force | Out-Null }
    if (-not (Test-Path -LiteralPath $dsKey)) { New-Item -Path $dsKey -Force | Out-Null }
    if (-not (Test-Path -LiteralPath $dmKey)) { New-Item -Path $dmKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $wuKey -Name 'ExcludeWUDriversInQualityUpdate' -PropertyType DWord -Value 1 -Force | Out-Null
    New-ItemProperty -LiteralPath $dsKey -Name 'SearchOrderConfig' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $dmKey -Name 'PreventDeviceMetadataFromNetwork' -PropertyType DWord -Value 1 -Force | Out-Null
    Write-Output 'Drivers excluded from Windows Update (Home & Pro keys updated).'
    exit 0
}
if ($Action -eq 'Allow') {
    if (-not (Test-Path -LiteralPath $wuKey)) { New-Item -Path $wuKey -Force | Out-Null }
    if (-not (Test-Path -LiteralPath $dsKey)) { New-Item -Path $dsKey -Force | Out-Null }
    if (-not (Test-Path -LiteralPath $dmKey)) { New-Item -Path $dmKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $wuKey -Name 'ExcludeWUDriversInQualityUpdate' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $dsKey -Name 'SearchOrderConfig' -PropertyType DWord -Value 1 -Force | Out-Null
    New-ItemProperty -LiteralPath $dmKey -Name 'PreventDeviceMetadataFromNetwork' -PropertyType DWord -Value 0 -Force | Out-Null
    Write-Output 'Drivers allowed via Windows Update (Home & Pro keys updated).'
    exit 0
}

Write-Host ''
Write-Host '  1. Exclude drivers from Windows Update (recommended for gaming)'
Write-Host '  2. Allow Windows Update to deliver driver updates'
Write-Host '  0. Cancel'
$c = Read-Host 'Select'

if ($c -eq '1') {
    if (-not (Test-Path -LiteralPath $wuKey)) { New-Item -Path $wuKey -Force | Out-Null }
    if (-not (Test-Path -LiteralPath $dsKey)) { New-Item -Path $dsKey -Force | Out-Null }
    if (-not (Test-Path -LiteralPath $dmKey)) { New-Item -Path $dmKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $wuKey -Name 'ExcludeWUDriversInQualityUpdate' -PropertyType DWord -Value 1 -Force | Out-Null
    New-ItemProperty -LiteralPath $dsKey -Name 'SearchOrderConfig' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $dmKey -Name 'PreventDeviceMetadataFromNetwork' -PropertyType DWord -Value 1 -Force | Out-Null
    Write-Host 'Drivers excluded from Windows Update (Home & Pro keys updated).' -ForegroundColor Green
} elseif ($c -eq '2') {
    if (-not (Test-Path -LiteralPath $wuKey)) { New-Item -Path $wuKey -Force | Out-Null }
    if (-not (Test-Path -LiteralPath $dsKey)) { New-Item -Path $dsKey -Force | Out-Null }
    if (-not (Test-Path -LiteralPath $dmKey)) { New-Item -Path $dmKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $wuKey -Name 'ExcludeWUDriversInQualityUpdate' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $dsKey -Name 'SearchOrderConfig' -PropertyType DWord -Value 1 -Force | Out-Null
    New-ItemProperty -LiteralPath $dmKey -Name 'PreventDeviceMetadataFromNetwork' -PropertyType DWord -Value 0 -Force | Out-Null
    Write-Host 'Drivers allowed via Windows Update (Home & Pro keys updated).' -ForegroundColor Green
}

Read-Host 'Press Enter to continue' | Out-Null
