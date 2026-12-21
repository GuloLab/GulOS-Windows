# GulOS Toolkit - Toggle Windows Update Driver Updates

$ErrorActionPreference = 'Continue'
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$p = New-Object Security.Principal.WindowsPrincipal($id)
if (-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'Administrator privileges required.' -ForegroundColor Red
    Read-Host 'Press Enter to continue' | Out-Null
    exit 1
}

$wuKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
$cur = (Get-ItemProperty -LiteralPath $wuKey -Name 'ExcludeWUDriversInQualityUpdate' -ErrorAction SilentlyContinue).ExcludeWUDriversInQualityUpdate

Write-Host ''
Write-Host '--- Windows Update Driver Delivery ---' -ForegroundColor Cyan
Write-Host ("Current ExcludeWUDriversInQualityUpdate: {0} (1 = drivers excluded, 0 = drivers allowed)" -f $cur)
Write-Host 'Security updates remain 100% active in both modes.'
Write-Host ''
Write-Host '  1. Exclude drivers from Windows Update (recommended for gaming)'
Write-Host '  2. Allow Windows Update to deliver driver updates'
Write-Host '  0. Cancel'
$c = Read-Host 'Select'

if ($c -eq '1') {
    if (-not (Test-Path -LiteralPath $wuKey)) { New-Item -Path $wuKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $wuKey -Name 'ExcludeWUDriversInQualityUpdate' -PropertyType DWord -Value 1 -Force | Out-Null
    Write-Host 'Drivers excluded from Windows Update.' -ForegroundColor Green
} elseif ($c -eq '2') {
    if (-not (Test-Path -LiteralPath $wuKey)) { New-Item -Path $wuKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $wuKey -Name 'ExcludeWUDriversInQualityUpdate' -PropertyType DWord -Value 0 -Force | Out-Null
    Write-Host 'Drivers allowed via Windows Update.' -ForegroundColor Green
}

Read-Host 'Press Enter to continue' | Out-Null
