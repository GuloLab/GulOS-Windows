# GulOS OSINT - 07 Apply Optional Official Visual Identity (Cobalt-Petrol & Cyan-Glacier)
# Safe In-Place: runs only when explicitly opted in by the user.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Wallpaper', 'Lockscreen', 'Accent')]
    [string]$Mode,
    [ValidateSet('Auto', 'FHD', '2K', '4K', 'Wide', 'UltraWide')]
    [string]$Resolution = 'Auto'
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-OsintDirs
$assetsDest = $script:OsintAssetsDir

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

function Resolve-OsintVisualAsset {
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
    $resolved = Resolve-OsintVisualAsset -AssetsDir $assetsDest -Kind 'wallpaper' -Preset $Resolution -ScreenWidth $scr.Width -ScreenHeight $scr.Height
    $wpPath = $resolved.Path
    if (-not (Test-Path -LiteralPath $wpPath)) {
        Write-OsintLog -Level WARN -Component 'branding' -Message 'wallpaper asset missing; skipping.'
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
    Write-OsintLog -Level OK -Component 'branding' -Message ("Applied GulOS OSINT wallpaper ({0}, detected {1}x{2} via {3}): {4}" -f $resolved.Preset, $scr.Width, $scr.Height, $scr.Source, $wpPath)
    exit 0
}

if ($Mode -eq 'Lockscreen') {
    $scr = Get-PrimaryScreenResolution
    $resolved = Resolve-OsintVisualAsset -AssetsDir $assetsDest -Kind 'lockscreen' -Preset $Resolution -ScreenWidth $scr.Width -ScreenHeight $scr.Height
    $lsPath = $resolved.Path
    if (-not (Test-Path -LiteralPath $lsPath)) {
        Write-OsintLog -Level WARN -Component 'branding' -Message 'lockscreen asset missing; skipping.'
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
    Write-OsintLog -Level OK -Component 'branding' -Message ("Applied GulOS OSINT lockscreen ({0}, detected {1}x{2} via {3}): {4}" -f $resolved.Preset, $scr.Width, $scr.Height, $scr.Source, $lsPath)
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
