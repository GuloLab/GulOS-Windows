# GulOS Toolkit - Toggle GulOS FOR WINDOWS Visual Identity (Orange Dawn / Dusk)
# Safe In-Place: uses assets in C:\ProgramData\GulOS\Assets\ and allows full reset.

$ErrorActionPreference = 'Continue'
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$p = New-Object Security.Principal.WindowsPrincipal($id)
if (-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'Administrator privileges required.' -ForegroundColor Red
    Read-Host 'Press Enter to continue' | Out-Null
    exit 1
}

$assetsDir = 'C:\ProgramData\GulOS\Assets'
$wpPath = Join-Path $assetsDir 'wallpaper.png'
$lsPath = Join-Path $assetsDir 'lockscreen.png'
$cspKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP'

function Set-GulOSWallpaper {
    if (-not (Test-Path -LiteralPath $wpPath)) {
        Write-Host ("Wallpaper asset not found: {0}" -f $wpPath) -ForegroundColor Yellow
        return
    }
    Set-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name 'WallPaper' -Value $wpPath
    Set-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name 'WallpaperStyle' -Value '10'
    Set-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name 'TileWallpaper' -Value '0'
    try {
        if (-not ('GulOSNative.ToolkitWallpaper' -as [type])) {
            Add-Type -Namespace 'GulOSNative' -Name 'ToolkitWallpaper' -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("user32.dll", CharSet = System.Runtime.InteropServices.CharSet.Auto, SetLastError = true)]
public static extern int SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni);
'@ -ErrorAction Stop
        }
        [GulOSNative.ToolkitWallpaper]::SystemParametersInfo(0x0014, 0, $wpPath, 0x01 -bor 0x02) | Out-Null
    } catch {
        # Refresh at next sign-in
    }
    Write-Host 'Applied GulOS FOR WINDOWS wallpaper.' -ForegroundColor Green
}

function Set-GulOSLockscreen {
    if (-not (Test-Path -LiteralPath $lsPath)) {
        Write-Host ("Lockscreen asset not found: {0}" -f $lsPath) -ForegroundColor Yellow
        return
    }
    $edId = (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name 'EditionID' -ErrorAction SilentlyContinue).EditionID
    if ($edId -match '^(?i)Core') {
        Write-Host ("[NOTE] Windows 11 Home ({0}) ignores PersonalizationCSP lockscreen policy." -f $edId) -ForegroundColor Yellow
        Write-Host ("       Select manually in Settings -> Personalization -> Lock screen: {0}" -f $lsPath) -ForegroundColor Yellow
    }
    if (-not (Test-Path -LiteralPath $cspKey)) {
        New-Item -Path $cspKey -Force | Out-Null
    }
    New-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImagePath' -PropertyType String -Value $lsPath -Force | Out-Null
    New-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImageUrl' -PropertyType String -Value $lsPath -Force | Out-Null
    New-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImageStatus' -PropertyType DWord -Value 1 -Force | Out-Null
    Write-Host 'Applied GulOS FOR WINDOWS lockscreen.' -ForegroundColor Green
}

function Clear-GulOSLockscreen {
    if (Test-Path -LiteralPath $cspKey) {
        Remove-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImagePath' -ErrorAction SilentlyContinue
        Remove-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImageUrl' -ErrorAction SilentlyContinue
        Remove-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImageStatus' -ErrorAction SilentlyContinue
    }
    Write-Host 'Cleared PersonalizationCSP lockscreen override. Windows Settings now controls lockscreen.' -ForegroundColor Green
}

function Set-GulOSAccent {
    $accentAbgr = [BitConverter]::ToInt32([byte[]](0xFF, 0x7A, 0x2F, 0xFF), 0)
    $colorizationArgb = [BitConverter]::ToInt32([byte[]](0x2F, 0x7A, 0xFF, 0xC4), 0)
    [byte[]]$paletteBytes = @(
        0xFF, 0xE2, 0xC4, 0xFF,
        0xFF, 0xC5, 0x99, 0xFF,
        0xFF, 0xA9, 0x72, 0xFF,
        0xFF, 0x7A, 0x2F, 0xFF,
        0xD9, 0x5F, 0x1E, 0xFF,
        0xA6, 0x44, 0x15, 0xFF,
        0x6E, 0x2C, 0x12, 0xFF,
        0x35, 0x27, 0x4D, 0xFF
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

    $accentKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent'
    if (-not (Test-Path -LiteralPath $accentKey)) { New-Item -Path $accentKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $accentKey -Name 'AccentColorMenu' -PropertyType DWord -Value $accentAbgr -Force | Out-Null
    New-ItemProperty -LiteralPath $accentKey -Name 'StartColorMenu' -PropertyType DWord -Value $accentAbgr -Force | Out-Null
    New-ItemProperty -LiteralPath $accentKey -Name 'AccentPalette' -PropertyType Binary -Value $paletteBytes -Force | Out-Null

    Write-Host 'Applied dark mode and Horizon Orange (#FF7A2F) accent color. Sign out/in to refresh all shell elements.' -ForegroundColor Green
}

while ($true) {
    Write-Host ''
    Write-Host '--- GulOS FOR WINDOWS Visual Identity (Orange Dawn / Dusk) ---' -ForegroundColor Cyan
    Write-Host ("Assets folder: {0}" -f $assetsDir)
    Write-Host '  1. Apply ALL (Wallpaper + Lockscreen + Dark Mode & #FF7A2F Accent)'
    Write-Host '  2. Apply Desktop Wallpaper only (1920x1080 3D CGI)'
    Write-Host '  3. Apply Lockscreen only (1920x1080 Dawn/Dusk)'
    Write-Host '  4. Clear Lockscreen override (return control to Windows Settings)'
    Write-Host '  5. Apply Dark Mode + Horizon Orange (#FF7A2F) Accent'
    Write-Host '  0. Back'
    $c = Read-Host 'Select'

    switch ($c) {
        '1' {
            Set-GulOSWallpaper
            Set-GulOSLockscreen
            Set-GulOSAccent
        }
        '2' { Set-GulOSWallpaper }
        '3' { Set-GulOSLockscreen }
        '4' { Clear-GulOSLockscreen }
        '5' { Set-GulOSAccent }
        '0' { return }
        default { Write-Host 'Invalid choice.' -ForegroundColor Yellow }
    }
}
