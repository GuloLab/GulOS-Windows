# GulOS FOR WINDOWS - 07 Apply Brand Assets & Optional Visual Identity
# Safe In-Place: CopyAssets never alters desktop appearance. Wallpaper, Lockscreen
# and Accent modes run only when explicitly opted in by the user.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('CopyAssets', 'Wallpaper', 'Lockscreen', 'Accent')]
    [string]$Mode
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-GulOSDirs
$assetsDest = Join-Path $script:GulOSRoot 'Assets'
$execRoot = Split-Path -Path $scriptDir -Parent
$assetsSrc = Join-Path $execRoot 'GulOS-Assets'

function Copy-GulOSAssets {
    if (-not (Test-Path -LiteralPath $assetsDest)) {
        New-Item -ItemType Directory -Path $assetsDest -Force | Out-Null
    }
    if (Test-Path -LiteralPath $assetsSrc) {
        Get-ChildItem -LiteralPath $assetsSrc -Force | ForEach-Object {
            Copy-Item -LiteralPath $_.FullName -Destination $assetsDest -Force
        }
        Write-GulOSLog -Level OK -Component 'branding' -Message ("Brand assets deployed to: {0}" -f $assetsDest)
    } else {
        Write-GulOSLog -Level WARN -Component 'branding' -Message ("Brand assets source not found: {0}" -f $assetsSrc)
    }
}

if ($Mode -eq 'CopyAssets') {
    Copy-GulOSAssets
    exit 0
}

# Ensure assets are present before applying any visual mode
if (-not (Test-Path -LiteralPath (Join-Path $assetsDest 'wallpaper.png'))) {
    Copy-GulOSAssets
}

if ($Mode -eq 'Wallpaper') {
    $wpPath = Join-Path $assetsDest 'wallpaper.png'
    if (-not (Test-Path -LiteralPath $wpPath)) {
        Write-GulOSLog -Level WARN -Component 'branding' -Message 'wallpaper.png not found. Skipping wallpaper change.'
        exit 0
    }
    $sid = Get-InteractiveUserSid
    if ([string]::IsNullOrWhiteSpace($sid)) {
        Write-GulOSLog -Level WARN -Component 'branding' -Message 'Could not resolve interactive user SID; skipping wallpaper change.'
        exit 0
    }
    $deskKey = "Registry::HKEY_USERS\$sid\Control Panel\Desktop"
    if (-not (Test-Path -LiteralPath $deskKey)) {
        New-Item -Path $deskKey -Force | Out-Null
    }
    New-ItemProperty -LiteralPath $deskKey -Name 'WallPaper' -PropertyType String -Value $wpPath -Force | Out-Null
    New-ItemProperty -LiteralPath $deskKey -Name 'WallpaperStyle' -PropertyType String -Value '10' -Force | Out-Null
    New-ItemProperty -LiteralPath $deskKey -Name 'TileWallpaper' -PropertyType String -Value '0' -Force | Out-Null

    # Best-effort live desktop refresh
    try {
        if (-not ('GulOSNative.Wallpaper' -as [type])) {
            Add-Type -Namespace 'GulOSNative' -Name 'Wallpaper' -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("user32.dll", CharSet = System.Runtime.InteropServices.CharSet.Auto, SetLastError = true)]
public static extern int SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni);
'@ -ErrorAction Stop
        }
        [GulOSNative.Wallpaper]::SystemParametersInfo(0x0014, 0, $wpPath, 0x01 -bor 0x02) | Out-Null
    } catch {
        # Takes effect on next sign-in if running in non-interactive session
    }
    Write-GulOSLog -Level OK -Component 'branding' -Message ("Applied GulOS FOR WINDOWS wallpaper: {0}" -f $wpPath)
    exit 0
}

if ($Mode -eq 'Lockscreen') {
    $lsPath = Join-Path $assetsDest 'lockscreen.png'
    if (-not (Test-Path -LiteralPath $lsPath)) {
        Write-GulOSLog -Level WARN -Component 'branding' -Message 'lockscreen.png not found. Skipping lockscreen change.'
        exit 0
    }
    $edId = (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name 'EditionID' -ErrorAction SilentlyContinue).EditionID
    if ($edId -match '^(?i)Core') {
        Write-GulOSLog -Level WARN -Component 'branding' -Message ("Windows 11 Home detected (EditionID={0}): PersonalizationCSP lockscreen policy is ignored by Windows on Home edition. You can set {1} manually in Settings -> Personalization -> Lock screen." -f $edId, $lsPath)
    }
    $cspKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP'
    if (-not (Test-Path -LiteralPath $cspKey)) {
        New-Item -Path $cspKey -Force | Out-Null
    }
    New-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImagePath' -PropertyType String -Value $lsPath -Force | Out-Null
    New-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImageUrl' -PropertyType String -Value $lsPath -Force | Out-Null
    New-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImageStatus' -PropertyType DWord -Value 1 -Force | Out-Null
    Write-GulOSLog -Level OK -Component 'branding' -Message ("Applied GulOS FOR WINDOWS lockscreen: {0}" -f $lsPath)
    exit 0
}

if ($Mode -eq 'Accent') {
    $sid = Get-InteractiveUserSid
    if ([string]::IsNullOrWhiteSpace($sid)) {
        Write-GulOSLog -Level WARN -Component 'branding' -Message 'Could not resolve interactive user SID; skipping accent/theme change.'
        exit 0
    }

    # Unsigned 32-bit colors converted safely for PowerShell 5.1 DWord writes:
    # Horizon Orange #FF7A2F -> ABGR 0xFF2F7AFF (bytes LE: FF, 7A, 2F, FF)
    # ColorizationColor      -> ARGB 0xC4FF7A2F (bytes LE: 2F, 7A, FF, C4)
    $accentAbgr = [BitConverter]::ToInt32([byte[]](0xFF, 0x7A, 0x2F, 0xFF), 0)
    $colorizationArgb = [BitConverter]::ToInt32([byte[]](0x2F, 0x7A, 0xFF, 0xC4), 0)

    # 8-step Orange Dawn/Dusk AccentPalette (32 bytes RGBA) aligned with DA-WINDOWS.md:
    # #FFE2C4, #FFC599, #FFA972, #FF7A2F, #D95F1E, #A64415, #6E2C12, #35274D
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

    $persKey = "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"
    if (-not (Test-Path -LiteralPath $persKey)) { New-Item -Path $persKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $persKey -Name 'AppsUseLightTheme' -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $persKey -Name 'SystemUsesLightTheme' -PropertyType DWord -Value 0 -Force | Out-Null

    $dwmUserKey = "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\DWM"
    if (-not (Test-Path -LiteralPath $dwmUserKey)) { New-Item -Path $dwmUserKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $dwmUserKey -Name 'AccentColor' -PropertyType DWord -Value $accentAbgr -Force | Out-Null
    New-ItemProperty -LiteralPath $dwmUserKey -Name 'ColorizationColor' -PropertyType DWord -Value $colorizationArgb -Force | Out-Null
    New-ItemProperty -LiteralPath $dwmUserKey -Name 'ColorizationAfterglow' -PropertyType DWord -Value $colorizationArgb -Force | Out-Null
    New-ItemProperty -LiteralPath $dwmUserKey -Name 'ColorPrevalence' -PropertyType DWord -Value 1 -Force | Out-Null

    $accentKey = "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent"
    if (-not (Test-Path -LiteralPath $accentKey)) { New-Item -Path $accentKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $accentKey -Name 'AccentColorMenu' -PropertyType DWord -Value $accentAbgr -Force | Out-Null
    New-ItemProperty -LiteralPath $accentKey -Name 'StartColorMenu' -PropertyType DWord -Value $accentAbgr -Force | Out-Null
    New-ItemProperty -LiteralPath $accentKey -Name 'AccentPalette' -PropertyType Binary -Value $paletteBytes -Force | Out-Null

    Write-GulOSLog -Level OK -Component 'branding' -Message 'Applied dark mode and Horizon Orange (#FF7A2F) accent palette.'
    exit 0
}

exit 0
