# GulOS OSINT - 07 Apply Optional Official Visual Identity (Cobalt-Petrol & Cyan-Glacier)
# Safe In-Place: runs only when explicitly opted in by the user.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Wallpaper', 'Lockscreen', 'Accent')]
    [string]$Mode
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-OsintDirs
$assetsDest = $script:OsintAssetsDir

if ($Mode -eq 'Wallpaper') {
    $wpPath = Join-Path $assetsDest 'wallpaper.png'
    if (-not (Test-Path -LiteralPath $wpPath)) {
        Write-OsintLog -Level WARN -Component 'branding' -Message 'wallpaper.png missing; skipping.'
        exit 0
    }
    $sid = Get-InteractiveUserSid
    if ([string]::IsNullOrWhiteSpace($sid)) {
        Write-OsintLog -Level WARN -Component 'branding' -Message 'No interactive user SID; skipping wallpaper.'
        exit 0
    }
    $deskKey = "Registry::HKEY_USERS\$sid\Control Panel\Desktop"
    if (-not (Test-Path -LiteralPath $deskKey)) { New-Item -Path $deskKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $deskKey -Name 'WallPaper' -PropertyType String -Value $wpPath -Force | Out-Null
    New-ItemProperty -LiteralPath $deskKey -Name 'WallpaperStyle' -PropertyType String -Value '10' -Force | Out-Null
    New-ItemProperty -LiteralPath $deskKey -Name 'TileWallpaper' -PropertyType String -Value '0' -Force | Out-Null

    try {
        if (-not ('GulOSOsintNative.Wallpaper' -as [type])) {
            Add-Type -Namespace 'GulOSOsintNative' -Name 'Wallpaper' -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("user32.dll", CharSet = System.Runtime.InteropServices.CharSet.Auto, SetLastError = true)]
public static extern int SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni);
'@ -ErrorAction Stop
        }
        [GulOSOsintNative.Wallpaper]::SystemParametersInfo(0x0014, 0, $wpPath, 0x01 -bor 0x02) | Out-Null
    } catch { }
    Write-OsintLog -Level OK -Component 'branding' -Message ("Applied GulOS OSINT wallpaper: {0}" -f $wpPath)
    exit 0
}

if ($Mode -eq 'Lockscreen') {
    $lsPath = Join-Path $assetsDest 'lockscreen.png'
    if (-not (Test-Path -LiteralPath $lsPath)) {
        Write-OsintLog -Level WARN -Component 'branding' -Message 'lockscreen.png missing; skipping.'
        exit 0
    }
    $edId = (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name 'EditionID' -ErrorAction SilentlyContinue).EditionID
    if ($edId -match '^(?i)Core') {
        Write-OsintLog -Level WARN -Component 'branding' -Message ("Windows 11 Home ({0}) ignores PersonalizationCSP lockscreen policy. Set {1} manually in Settings." -f $edId, $lsPath)
    }
    $cspKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP'
    if (-not (Test-Path -LiteralPath $cspKey)) { New-Item -Path $cspKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImagePath' -PropertyType String -Value $lsPath -Force | Out-Null
    New-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImageUrl' -PropertyType String -Value $lsPath -Force | Out-Null
    New-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImageStatus' -PropertyType DWord -Value 1 -Force | Out-Null
    Write-OsintLog -Level OK -Component 'branding' -Message ("Applied GulOS OSINT lockscreen: {0}" -f $lsPath)
    exit 0
}

if ($Mode -eq 'Accent') {
    $sid = Get-InteractiveUserSid
    if ([string]::IsNullOrWhiteSpace($sid)) {
        Write-OsintLog -Level WARN -Component 'branding' -Message 'No interactive user SID; skipping accent.'
        exit 0
    }

    # Cyan-Glacier #18E8F5 (zero red/orange) safely converted for PS 5.1 REG_DWORD:
    # ABGR 0xFFF5E818 (LE bytes: 18, E8, F5, FF)
    # ARGB 0xC418E8F5 (LE bytes: F5, E8, 18, C4)
    $accentAbgr = [BitConverter]::ToInt32([byte[]](0x18, 0xE8, 0xF5, 0xFF), 0)
    $colorizationArgb = [BitConverter]::ToInt32([byte[]](0xF5, 0xE8, 0x18, 0xC4), 0)

    # 8-step Cobalt-Petrol & Cyan-Glacier AccentPalette (32 bytes RGBA) from DA-OSINT.md:
    # #E8FAFC, #91F2F9, #6FF7FF, #18E8F5, #11B8C7, #0E8399, #1B3F59, #0D2536
    [byte[]]$paletteBytes = @(
        0xE8, 0xFA, 0xFC, 0xFF,
        0x91, 0xF2, 0xF9, 0xFF,
        0x6F, 0xF7, 0xFF, 0xFF,
        0x18, 0xE8, 0xF5, 0xFF,
        0x11, 0xB8, 0xC7, 0xFF,
        0x0E, 0x83, 0x99, 0xFF,
        0x1B, 0x3F, 0x59, 0xFF,
        0x0D, 0x25, 0x36, 0xFF
    )

    $persKey = "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"
    if (-not (Test-Path -LiteralPath $persKey)) { New-Item -Path $persKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $persKey -Name 'AppsUseLightTheme' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $persKey -Name 'SystemUsesLightTheme' -PropertyType DWord -Value 0 -Force | Out-Null

    $dwmKey = "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\DWM"
    if (-not (Test-Path -LiteralPath $dwmKey)) { New-Item -Path $dwmKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $dwmKey -Name 'AccentColor' -PropertyType DWord -Value $accentAbgr -Force | Out-Null
    New-ItemProperty -LiteralPath $dwmKey -Name 'ColorizationColor' -PropertyType DWord -Value $colorizationArgb -Force | Out-Null
    New-ItemProperty -LiteralPath $dwmKey -Name 'ColorizationAfterglow' -PropertyType DWord -Value $colorizationArgb -Force | Out-Null
    New-ItemProperty -LiteralPath $dwmKey -Name 'ColorPrevalence' -PropertyType DWord -Value 1 -Force | Out-Null

    $accKey = "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent"
    if (-not (Test-Path -LiteralPath $accKey)) { New-Item -Path $accKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $accKey -Name 'AccentColorMenu' -PropertyType DWord -Value $accentAbgr -Force | Out-Null
    New-ItemProperty -LiteralPath $accKey -Name 'StartColorMenu' -PropertyType DWord -Value $accentAbgr -Force | Out-Null
    New-ItemProperty -LiteralPath $accKey -Name 'AccentPalette' -PropertyType Binary -Value $paletteBytes -Force | Out-Null

    Write-OsintLog -Level OK -Component 'branding' -Message 'Applied dark mode and Cyan-Glacier (#18E8F5) accent palette.'
}

exit 0
