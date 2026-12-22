# GulOS Toolkit - Toggle VBS / HVCI (Core Isolation)
# Requires Administrator and a reboot to take effect.

param(
    [ValidateSet('', 'Status', 'Enable', 'Disable')][string]$Action = '',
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

$dgKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard'
$hvciKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity'

$vbsCur = (Get-ItemProperty -LiteralPath $dgKey -Name 'EnableVirtualizationBasedSecurity' -ErrorAction SilentlyContinue).EnableVirtualizationBasedSecurity
$hvciCur = (Get-ItemProperty -LiteralPath $hvciKey -Name 'Enabled' -ErrorAction SilentlyContinue).Enabled

Write-Host ''
Write-Host '--- VBS / HVCI (Core Isolation) ---' -ForegroundColor Cyan
Write-Host ("Current registry: VBS={0}, HVCI={1}" -f $vbsCur, $hvciCur)
Write-Host 'Note: Keeping VBS/HVCI ENABLED is recommended for kernel security and'
Write-Host '      anti-cheat compatibility (Riot Vanguard, FACEIT, etc.).'
if ($Action -eq 'Status') {
    Write-Output ("Registry VBS={0}, HVCI={1}" -f $vbsCur, $hvciCur)
    exit 0
}
if ($Action -eq 'Enable') {
    if (-not (Test-Path -LiteralPath $dgKey))   { New-Item -Path $dgKey -Force | Out-Null }
    if (-not (Test-Path -LiteralPath $hvciKey)) { New-Item -Path $hvciKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $dgKey -Name 'EnableVirtualizationBasedSecurity' -PropertyType DWord -Value 1 -Force | Out-Null
    New-ItemProperty -LiteralPath $hvciKey -Name 'Enabled' -PropertyType DWord -Value 1 -Force | Out-Null
    Write-Output 'VBS + HVCI enabled. Reboot Windows to apply.'
    exit 0
}
if ($Action -eq 'Disable') {
    if (-not (Test-Path -LiteralPath $dgKey))   { New-Item -Path $dgKey -Force | Out-Null }
    if (-not (Test-Path -LiteralPath $hvciKey)) { New-Item -Path $hvciKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $dgKey -Name 'EnableVirtualizationBasedSecurity' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $hvciKey -Name 'Enabled' -PropertyType DWord -Value 0 -Force | Out-Null
    Write-Output 'VBS + HVCI disabled. Reboot Windows to apply.'
    exit 0
}

Write-Host ''
Write-Host '  1. Enable VBS + HVCI (recommended)'
Write-Host '  2. Disable VBS + HVCI (less secure; reboot required)'
Write-Host '  0. Cancel'
$c = Read-Host 'Select'

if ($c -eq '1') {
    if (-not (Test-Path -LiteralPath $dgKey))   { New-Item -Path $dgKey -Force | Out-Null }
    if (-not (Test-Path -LiteralPath $hvciKey)) { New-Item -Path $hvciKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $dgKey -Name 'EnableVirtualizationBasedSecurity' -PropertyType DWord -Value 1 -Force | Out-Null
    New-ItemProperty -LiteralPath $hvciKey -Name 'Enabled' -PropertyType DWord -Value 1 -Force | Out-Null
    Write-Host 'VBS + HVCI enabled. Reboot Windows to apply.' -ForegroundColor Green
} elseif ($c -eq '2') {
    if (-not (Test-Path -LiteralPath $dgKey))   { New-Item -Path $dgKey -Force | Out-Null }
    if (-not (Test-Path -LiteralPath $hvciKey)) { New-Item -Path $hvciKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $dgKey -Name 'EnableVirtualizationBasedSecurity' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $hvciKey -Name 'Enabled' -PropertyType DWord -Value 0 -Force | Out-Null
    Write-Host 'VBS + HVCI disabled. Reboot Windows to apply.' -ForegroundColor Yellow
}

Read-Host 'Press Enter to continue' | Out-Null
