# GulOS FOR WINDOWS - 07 Apply Brand Assets & Optional Visual Identity
# Safe In-Place: CopyAssets never alters desktop appearance. Wallpaper, Lockscreen
# and Accent modes run only when explicitly opted in by the user.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('CopyAssets', 'Wallpaper', 'Lockscreen', 'Accent')]
    [string]$Mode,
    [ValidateSet('Auto', 'FHD', '2K', '4K', 'Wide', 'UltraWide')]
    [string]$Resolution = 'Auto'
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

function Get-PrimaryScreenResolution {
    try {
        Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
        $bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
        if ($bounds.Width -ge 640 -and $bounds.Height -ge 480) {
            return [PSCustomObject]@{ Width = [int]$bounds.Width; Height = [int]$bounds.Height; Source = 'WinForms' }
        }
    } catch { }
    try {
        $vc = Get-CimInstance -ClassName Win32_VideoController -ErrorAction Stop |
            Where-Object { $null -ne $_.CurrentHorizontalResolution -and $_.CurrentHorizontalResolution -ge 640 } |
            Select-Object -First 1
        if ($null -ne $vc) {
            return [PSCustomObject]@{ Width = [int]$vc.CurrentHorizontalResolution; Height = [int]$vc.CurrentVerticalResolution; Source = 'CIM' }
        }
    } catch { }
    return [PSCustomObject]@{ Width = 1920; Height = 1080; Source = 'Default' }
}

function Resolve-GulOSVisualAsset {
    param(
        [Parameter(Mandatory = $true)][string]$AssetsDir,
        [Parameter(Mandatory = $true)][ValidateSet('wallpaper', 'lockscreen')][string]$Kind,
        [ValidateSet('Auto', 'FHD', '2K', '4K', 'Wide', 'UltraWide')][string]$Preset = 'Auto',
        [int]$ScreenWidth = 1920,
        [int]$ScreenHeight = 1080
    )
    $selected = $Preset
    if ($selected -eq 'Auto') {
        $ratio = if ($ScreenHeight -gt 0) { [double]$ScreenWidth / [double]$ScreenHeight } else { 1.7778 }
        if ($ratio -ge 3.0) { $selected = 'UltraWide' }
        elseif ($ratio -ge 2.1) { $selected = 'Wide' }
        elseif ($ScreenWidth -ge 3200 -or $ScreenHeight -ge 1800) { $selected = '4K' }
        elseif ($ScreenWidth -ge 2200 -or $ScreenHeight -ge 1200) { $selected = '2K' }
        else { $selected = 'FHD' }
    }
    $fileName = switch ($selected) {
        'UltraWide' { "{0}-5120x1440.jpg" -f $Kind }
        'Wide'      { "{0}-3440x1440.jpg" -f $Kind }
        '4K'        { "{0}-3840x2160.jpg" -f $Kind }
        '2K'        { "{0}-2560x1440.jpg" -f $Kind }
        default     { "{0}.png" -f $Kind }
    }
    $candidate = Join-Path $AssetsDir $fileName
    if (Test-Path -LiteralPath $candidate) {
        return [PSCustomObject]@{ Path = $candidate; Preset = $selected; FileName = $fileName }
    }
    $fallbackName = "{0}.png" -f $Kind
    return [PSCustomObject]@{ Path = (Join-Path $AssetsDir $fallbackName); Preset = 'FHD'; FileName = $fallbackName }
}

if ($Mode -eq 'Wallpaper') {
    $scr = Get-PrimaryScreenResolution
    $resolved = Resolve-GulOSVisualAsset -AssetsDir $assetsDest -Kind 'wallpaper' -Preset $Resolution -ScreenWidth $scr.Width -ScreenHeight $scr.Height
    $wpPath = $resolved.Path
    if (-not (Test-Path -LiteralPath $wpPath)) {
        Write-GulOSLog -Level WARN -Component 'branding' -Message 'wallpaper asset not found. Skipping wallpaper change.'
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
    Write-GulOSLog -Level OK -Component 'branding' -Message ("Applied GulOS FOR WINDOWS wallpaper ({0}, detected {1}x{2} via {3}): {4}" -f $resolved.Preset, $scr.Width, $scr.Height, $scr.Source, $wpPath)
    exit 0
}

if ($Mode -eq 'Lockscreen') {
    $scr = Get-PrimaryScreenResolution
    $resolved = Resolve-GulOSVisualAsset -AssetsDir $assetsDest -Kind 'lockscreen' -Preset $Resolution -ScreenWidth $scr.Width -ScreenHeight $scr.Height
    $lsPath = $resolved.Path
    if (-not (Test-Path -LiteralPath $lsPath)) {
        Write-GulOSLog -Level WARN -Component 'branding' -Message 'lockscreen asset not found. Skipping lockscreen change.'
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
    Write-GulOSLog -Level OK -Component 'branding' -Message ("Applied GulOS FOR WINDOWS lockscreen ({0}, detected {1}x{2} via {3}): {4}" -f $resolved.Preset, $scr.Width, $scr.Height, $scr.Source, $lsPath)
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
