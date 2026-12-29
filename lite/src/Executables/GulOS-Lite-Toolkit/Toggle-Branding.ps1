# GulOS Lite Toolkit - Per-Monitor Branding & Accent Toggle

param(
    [ValidateSet('Wallpaper', 'Lockscreen', 'Accent', 'All')]
    [string]$Mode = 'All',
    [ValidateSet('Auto', 'FHD', '2K', '4K', 'Wide', 'UltraWide')]
    [string]$Resolution = 'Auto',
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'
$tkDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $tkDir 'Toolkit-Common.ps1')
. (Join-Path $tkDir 'Visual-Assets.ps1')

$assetsDir = Get-LiteAssetsPath

if ($Mode -in @('Wallpaper', 'All')) {
    $applied = $false
    if (Initialize-DisplayWallType) {
        [GulOSLiteNative.DisplayWall]::EnableDpiAwareness()
        try {
            $monitors = @([GulOSLiteNative.DisplayWall]::GetMonitors())
            if ($monitors.Count -ge 1) {
                $primaryIdx = 0
                for ($i = 0; $i -lt $monitors.Count; $i++) {
                    if ($monitors[$i].Left -eq 0 -and $monitors[$i].Top -eq 0) { $primaryIdx = $i; break }
                }
                $ids = New-Object System.Collections.Generic.List[string]
                $paths = New-Object System.Collections.Generic.List[string]
                $primaryPath = ''
                for ($i = 0; $i -lt $monitors.Count; $i++) {
                    $m = $monitors[$i]
                    $isPrimary = ($i -eq $primaryIdx)
                    $monKind = if ($isPrimary) { 'wallpaper' } else { 'lockscreen' }
                    $res = Ensure-AdaptedVisualAsset -AssetsDir $assetsDir -Kind $monKind -Preset $Resolution -ScreenWidth $m.Width -ScreenHeight $m.Height -OutputDir $assetsDir
                    if (Test-Path -LiteralPath $res.Path) {
                        $ids.Add($m.Id)
                        $paths.Add($res.Path)
                        if ($isPrimary -or [string]::IsNullOrWhiteSpace($primaryPath)) { $primaryPath = $res.Path }
                        Write-Host ("  Display {0} ({1}x{2}) -> {3}" -f $(if ($isPrimary) { 'PRIMARY' } else { 'SECONDARY' }), $m.Width, $m.Height, $res.FileName)
                    }
                }
                if ($ids.Count -ge 1) {
                    $dk = 'HKCU:\Control Panel\Desktop'
                    New-ItemProperty -LiteralPath $dk -Name 'WallpaperStyle' -PropertyType String -Value '10' -Force | Out-Null
                    New-ItemProperty -LiteralPath $dk -Name 'TileWallpaper' -PropertyType String -Value '0' -Force | Out-Null
                    [GulOSLiteNative.DisplayWall]::SetPerMonitor($ids.ToArray(), $paths.ToArray(), 4)
                    if ($primaryPath) { New-ItemProperty -LiteralPath $dk -Name 'WallPaper' -PropertyType String -Value $primaryPath -Force | Out-Null }
                    $applied = $true
                }
            }
        } catch { }
    }
    if (-not $applied) {
        $scr = Get-PrimaryScreenResolution
        $res = Ensure-AdaptedVisualAsset -AssetsDir $assetsDir -Kind 'wallpaper' -Preset $Resolution -ScreenWidth $scr.Width -ScreenHeight $scr.Height -OutputDir $assetsDir
        if (Test-Path -LiteralPath $res.Path) {
            New-ItemProperty -LiteralPath 'HKCU:\Control Panel\Desktop' -Name 'WallPaper' -PropertyType String -Value $res.Path -Force | Out-Null
            New-ItemProperty -LiteralPath 'HKCU:\Control Panel\Desktop' -Name 'WallpaperStyle' -PropertyType String -Value '10' -Force | Out-Null
            New-ItemProperty -LiteralPath 'HKCU:\Control Panel\Desktop' -Name 'TileWallpaper' -PropertyType String -Value '0' -Force | Out-Null
            if (Initialize-DisplayWallType) { [GulOSLiteNative.DisplayWall]::SystemParametersInfo(0x0014, 0, $res.Path, 0x01 -bor 0x02) | Out-Null }
            Write-Host ("Wallpaper applied: {0}" -f $res.FileName)
        }
    }
}

if ($Mode -in @('Lockscreen', 'All')) {
    $scr = Get-PrimaryScreenResolution
    $res = Ensure-AdaptedVisualAsset -AssetsDir $assetsDir -Kind 'lockscreen' -Preset $Resolution -ScreenWidth $scr.Width -ScreenHeight $scr.Height -OutputDir $assetsDir
    if (Test-Path -LiteralPath $res.Path) {
        $cspKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP'
        if (-not (Test-Path -LiteralPath $cspKey)) { New-Item -Path $cspKey -Force | Out-Null }
        New-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImagePath' -PropertyType String -Value $res.Path -Force | Out-Null
        New-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImageUrl' -PropertyType String -Value $res.Path -Force | Out-Null
        New-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImageStatus' -PropertyType DWord -Value 1 -Force | Out-Null
        Write-Host ("Lockscreen applied: {0}" -f $res.FileName)
    }
}

if ($Mode -in @('Accent', 'All')) {
    $accentAbgr = [BitConverter]::ToInt32([byte[]](0x34, 0xD3, 0x99, 0xFF), 0)
    $colorizationArgb = [BitConverter]::ToInt32([byte[]](0x99, 0xD3, 0x34, 0xC4), 0)
    [byte[]]$paletteBytes = @(
        0xD1, 0xFA, 0xE5, 0xFF,
        0xA7, 0xF3, 0xD0, 0xFF,
        0x6E, 0xE7, 0xB7, 0xFF,
        0x34, 0xD3, 0x99, 0xFF,
        0x10, 0xB9, 0x81, 0xFF,
        0x05, 0x96, 0x69, 0xFF,
        0x04, 0x78, 0x57, 0xFF,
        0x0F, 0x14, 0x19, 0xFF
    )
    $persKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
    if (-not (Test-Path -LiteralPath $persKey)) { New-Item -Path $persKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $persKey -Name 'AppsUseLightTheme' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $persKey -Name 'SystemUsesLightTheme' -PropertyType DWord -Value 0 -Force | Out-Null

    $dwmKey = 'HKCU:\Software\Microsoft\Windows\DWM'
    if (-not (Test-Path -LiteralPath $dwmKey)) { New-Item -Path $dwmKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $dwmKey -Name 'AccentColor' -PropertyType DWord -Value $accentAbgr -Force | Out-Null
    New-ItemProperty -LiteralPath $dwmKey -Name 'ColorizationColor' -PropertyType DWord -Value $colorizationArgb -Force | Out-Null
    New-ItemProperty -LiteralPath $dwmKey -Name 'ColorizationAfterglow' -PropertyType DWord -Value $colorizationArgb -Force | Out-Null
    New-ItemProperty -LiteralPath $dwmKey -Name 'ColorPrevalence' -PropertyType DWord -Value 1 -Force | Out-Null

    $acKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent'
    if (-not (Test-Path -LiteralPath $acKey)) { New-Item -Path $acKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $acKey -Name 'AccentColorMenu' -PropertyType DWord -Value $accentAbgr -Force | Out-Null
    New-ItemProperty -LiteralPath $acKey -Name 'StartColorMenu' -PropertyType DWord -Value $accentAbgr -Force | Out-Null
    New-ItemProperty -LiteralPath $acKey -Name 'AccentPalette' -PropertyType Binary -Value $paletteBytes -Force | Out-Null
    Write-Host 'Applied dark mode and Mint/Emerald (#34D399) accent palette.'
}
exit 0
