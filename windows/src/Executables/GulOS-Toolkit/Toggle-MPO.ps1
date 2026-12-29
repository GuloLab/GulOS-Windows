# GulOS Toolkit - Toggle Multi-Plane Overlay (MPO)
# Default Windows state is MPO ON (OverlayTestMode absent). Value 5 disables MPO.

param(
    [ValidateSet('', 'Status', 'Disable', 'Enable')][string]$Action = '',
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

$dwmKey = 'HKLM:\SOFTWARE\Microsoft\Windows\Dwm'
$cur = (Get-ItemProperty -LiteralPath $dwmKey -Name 'OverlayTestMode' -ErrorAction SilentlyContinue).OverlayTestMode
$state = if ($cur -eq 5) { 'DISABLED (OverlayTestMode=5)' } else { 'ENABLED (Windows default)' }

Write-Host ''
Write-Host '--- Multi-Plane Overlay (MPO) ---' -ForegroundColor Cyan
Write-Host ("Current state: {0}" -f $state)
Write-Host 'Note: Disable MPO only if troubleshooting multi-monitor flickering/stuttering.'
if ($Action -eq 'Status') {
    Write-Output ("MPO state: {0}" -f $state)
    exit 0
}
if ($Action -eq 'Enable') {
    if ($null -ne $cur) { Remove-ItemProperty -LiteralPath $dwmKey -Name 'OverlayTestMode' }
    Write-Output 'MPO restored to default (enabled). Reboot to apply.'
    exit 0
}
if ($Action -eq 'Disable') {
    if (-not (Test-Path -LiteralPath $dwmKey)) { New-Item -Path $dwmKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $dwmKey -Name 'OverlayTestMode' -PropertyType DWord -Value 5 -Force | Out-Null
    Write-Output 'MPO disabled (OverlayTestMode=5). Reboot to apply.'
    exit 0
}

Write-Host ''
Write-Host '  1. Enable MPO (default / recommended)'
Write-Host '  2. Disable MPO (OverlayTestMode=5)'
Write-Host '  0. Cancel'
$c = Read-Host 'Select'

if ($c -eq '1') {
    if ($null -ne $cur) {
        Remove-ItemProperty -LiteralPath $dwmKey -Name 'OverlayTestMode'
    }
    Write-Host 'MPO restored to default (enabled). Reboot to apply.' -ForegroundColor Green
} elseif ($c -eq '2') {
    if (-not (Test-Path -LiteralPath $dwmKey)) { New-Item -Path $dwmKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $dwmKey -Name 'OverlayTestMode' -PropertyType DWord -Value 5 -Force | Out-Null
    Write-Host 'MPO disabled (OverlayTestMode=5). Reboot to apply.' -ForegroundColor Yellow
}

Read-Host 'Press Enter to continue' | Out-Null
