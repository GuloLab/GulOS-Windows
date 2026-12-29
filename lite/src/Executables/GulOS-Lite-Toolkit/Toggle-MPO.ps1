# GulOS Lite Toolkit - Toggle DWM Multi-Plane Overlay (MPO)
# Helpful troubleshooting switch for flickering on older Intel/AMD iGPUs.

param(
    [ValidateSet('Status', 'Disable', 'Enable')]
    [string]$Action = 'Status',
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'
$dwmKey = 'HKLM:\SOFTWARE\Microsoft\Windows\Dwm'

if ($Action -eq 'Status') {
    $v = (Get-ItemProperty -LiteralPath $dwmKey -Name 'OverlayTestMode' -ErrorAction SilentlyContinue).OverlayTestMode
    Write-Host ("MPO state : {0}" -f $(if ($v -eq 5) { 'Disabled (OverlayTestMode=5)' } else { 'Default (Enabled)' }))
    exit 0
}

if (-not (Test-Path -LiteralPath $dwmKey)) { New-Item -Path $dwmKey -Force | Out-Null }
if ($Action -eq 'Disable') {
    New-ItemProperty -LiteralPath $dwmKey -Name 'OverlayTestMode' -PropertyType DWord -Value 5 -Force | Out-Null
    Write-Host 'MPO disabled (reboot required).'
} else {
    Remove-ItemProperty -LiteralPath $dwmKey -Name 'OverlayTestMode' -ErrorAction SilentlyContinue
    Write-Host 'MPO restored to default (reboot required).'
}
exit 0
