# GulOS Lite - 05 Configure Lightweight Visual Effects
# Frees RAM and GPU/DWM cycles on low-spec systems while always preserving ClearType font smoothing.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Lite', 'Ultra', 'Default')]
    [string]$Profile
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

$sid = Get-InteractiveUserSid
if ([string]::IsNullOrWhiteSpace($sid)) {
    Write-GulOSLog -Level WARN -Component 'visuals' -Message 'Could not resolve interactive user SID; skipping visual preset.'
    exit 0
}

$persKey = "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"
$advKey = "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
$vfxKey = "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects"
$deskKey = "Registry::HKEY_USERS\$sid\Control Panel\Desktop"
$wmKey = "Registry::HKEY_USERS\$sid\Control Panel\Desktop\WindowMetrics"

foreach ($k in @($persKey, $advKey, $vfxKey, $deskKey, $wmKey)) {
    if (-not (Test-Path -LiteralPath $k)) { New-Item -Path $k -Force | Out-Null }
}

if ($Profile -eq 'Lite') {
    New-ItemProperty -LiteralPath $persKey -Name 'EnableTransparency' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $advKey -Name 'TaskbarAnimations' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $advKey -Name 'IconsOnly' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $vfxKey -Name 'VisualFXSetting' -PropertyType DWord -Value 3 -Force | Out-Null
    New-ItemProperty -LiteralPath $wmKey -Name 'MinAnimate' -PropertyType String -Value '0' -Force | Out-Null
    New-ItemProperty -LiteralPath $deskKey -Name 'MenuShowDelay' -PropertyType String -Value '50' -Force | Out-Null
    New-ItemProperty -LiteralPath $deskKey -Name 'FontSmoothing' -PropertyType String -Value '2' -Force | Out-Null
    Write-GulOSLog -Level OK -Component 'visuals' -Message 'Applied Lite visual profile (transparency/animations off, ClearType kept).'
} elseif ($Profile -eq 'Ultra') {
    New-ItemProperty -LiteralPath $persKey -Name 'EnableTransparency' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $advKey -Name 'TaskbarAnimations' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $advKey -Name 'IconsOnly' -PropertyType DWord -Value 1 -Force | Out-Null
    New-ItemProperty -LiteralPath $vfxKey -Name 'VisualFXSetting' -PropertyType DWord -Value 2 -Force | Out-Null
    New-ItemProperty -LiteralPath $wmKey -Name 'MinAnimate' -PropertyType String -Value '0' -Force | Out-Null
    New-ItemProperty -LiteralPath $deskKey -Name 'MenuShowDelay' -PropertyType String -Value '0' -Force | Out-Null
    New-ItemProperty -LiteralPath $deskKey -Name 'FontSmoothing' -PropertyType String -Value '2' -Force | Out-Null
    Write-GulOSLog -Level OK -Component 'visuals' -Message 'Applied Ultra visual profile (minimal DWM effects, ClearType kept).'
} else {
    New-ItemProperty -LiteralPath $persKey -Name 'EnableTransparency' -PropertyType DWord -Value 1 -Force | Out-Null
    New-ItemProperty -LiteralPath $advKey -Name 'TaskbarAnimations' -PropertyType DWord -Value 1 -Force | Out-Null
    New-ItemProperty -LiteralPath $advKey -Name 'IconsOnly' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $vfxKey -Name 'VisualFXSetting' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $wmKey -Name 'MinAnimate' -PropertyType String -Value '1' -Force | Out-Null
    New-ItemProperty -LiteralPath $deskKey -Name 'MenuShowDelay' -PropertyType String -Value '400' -Force | Out-Null
    New-ItemProperty -LiteralPath $deskKey -Name 'FontSmoothing' -PropertyType String -Value '2' -Force | Out-Null
    Write-GulOSLog -Level OK -Component 'visuals' -Message 'Restored Default visual profile.'
}
exit 0
