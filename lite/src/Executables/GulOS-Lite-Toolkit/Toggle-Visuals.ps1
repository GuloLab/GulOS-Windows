# GulOS Lite Toolkit - Visual Effects Profile Switcher

param(
    [ValidateSet('Lite', 'Ultra', 'Default', 'Status')]
    [string]$Action = 'Status',
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'
$tkDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
$scriptsDir = Join-Path (Split-Path -Path $tkDir -Parent) 'scripts'

if ($Action -eq 'Status') {
    $vfx = (Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' -Name 'VisualFXSetting' -ErrorAction SilentlyContinue).VisualFXSetting
    $tr = (Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name 'EnableTransparency' -ErrorAction SilentlyContinue).EnableTransparency
    $fs = (Get-ItemProperty -LiteralPath 'HKCU:\Control Panel\Desktop' -Name 'FontSmoothing' -ErrorAction SilentlyContinue).FontSmoothing
    Write-Host ("VisualFXSetting    : {0}" -f $vfx)
    Write-Host ("EnableTransparency : {0}" -f $tr)
    Write-Host ("FontSmoothing      : {0} (2 = ClearType ON)" -f $fs)
    exit 0
}

$targetScript = Join-Path $scriptsDir '05-configure-visuals.ps1'
if (Test-Path -LiteralPath $targetScript) {
    & $targetScript -Profile $Action
    exit 0
}

# Installed layout under C:\ProgramData\GulOS-Lite\Toolkit
$persKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
$advKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$vfxKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'
$deskKey = 'HKCU:\Control Panel\Desktop'
$wmKey = 'HKCU:\Control Panel\Desktop\WindowMetrics'
foreach ($k in @($persKey, $advKey, $vfxKey, $deskKey, $wmKey)) { if (-not (Test-Path -LiteralPath $k)) { New-Item -Path $k -Force | Out-Null } }
if ($Action -eq 'Lite') {
    New-ItemProperty -LiteralPath $persKey -Name 'EnableTransparency' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $advKey -Name 'TaskbarAnimations' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $advKey -Name 'IconsOnly' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $vfxKey -Name 'VisualFXSetting' -PropertyType DWord -Value 3 -Force | Out-Null
    New-ItemProperty -LiteralPath $wmKey -Name 'MinAnimate' -PropertyType String -Value '0' -Force | Out-Null
    New-ItemProperty -LiteralPath $deskKey -Name 'MenuShowDelay' -PropertyType String -Value '50' -Force | Out-Null
    New-ItemProperty -LiteralPath $deskKey -Name 'FontSmoothing' -PropertyType String -Value '2' -Force | Out-Null
} elseif ($Action -eq 'Ultra') {
    New-ItemProperty -LiteralPath $persKey -Name 'EnableTransparency' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $advKey -Name 'TaskbarAnimations' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $advKey -Name 'IconsOnly' -PropertyType DWord -Value 1 -Force | Out-Null
    New-ItemProperty -LiteralPath $vfxKey -Name 'VisualFXSetting' -PropertyType DWord -Value 2 -Force | Out-Null
    New-ItemProperty -LiteralPath $wmKey -Name 'MinAnimate' -PropertyType String -Value '0' -Force | Out-Null
    New-ItemProperty -LiteralPath $deskKey -Name 'MenuShowDelay' -PropertyType String -Value '0' -Force | Out-Null
    New-ItemProperty -LiteralPath $deskKey -Name 'FontSmoothing' -PropertyType String -Value '2' -Force | Out-Null
} else {
    New-ItemProperty -LiteralPath $persKey -Name 'EnableTransparency' -PropertyType DWord -Value 1 -Force | Out-Null
    New-ItemProperty -LiteralPath $advKey -Name 'TaskbarAnimations' -PropertyType DWord -Value 1 -Force | Out-Null
    New-ItemProperty -LiteralPath $advKey -Name 'IconsOnly' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $vfxKey -Name 'VisualFXSetting' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $wmKey -Name 'MinAnimate' -PropertyType String -Value '1' -Force | Out-Null
    New-ItemProperty -LiteralPath $deskKey -Name 'MenuShowDelay' -PropertyType String -Value '400' -Force | Out-Null
    New-ItemProperty -LiteralPath $deskKey -Name 'FontSmoothing' -PropertyType String -Value '2' -Force | Out-Null
}
Write-Host ("Visual profile set to {0} (ClearType preserved). Sign out/in or restart Explorer for full effect." -f $Action)
exit 0
