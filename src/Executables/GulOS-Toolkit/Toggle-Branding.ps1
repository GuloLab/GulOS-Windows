# GulOS Toolkit - Toggle GulOS FOR WINDOWS Visual Identity (Orange Dawn / Dusk)
# Safe In-Place: uses assets in C:\ProgramData\GulOS\Assets\ and allows full reset.

param(
    [ValidateSet('', 'Status', 'Apply', 'ApplyWallpaper', 'ApplyLockscreen', 'ClearLockscreen', 'ApplyAccent', 'Remove')][string]$Action = '',
    [ValidateSet('Auto', 'FHD', '2K', '4K', 'Wide', 'UltraWide')][string]$Preset = 'Auto',
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$p = New-Object Security.Principal.WindowsPrincipal($id)
if ($Action -ne 'Status' -and -not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Output 'Administrator privileges required.'
    if (-not $NoPrompt) { Read-Host 'Press Enter to continue' | Out-Null }
    exit 1
}

$assetsDir = 'C:\ProgramData\GulOS\Assets'
$cspKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP'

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

function Select-ResolutionPreset {
    $scr = Get-PrimaryScreenResolution
    Write-Host ''
    Write-Host ("Resolution (detected primary display: {0}x{1}):" -f $scr.Width, $scr.Height) -ForegroundColor Cyan
    Write-Host '  A. Auto (recommended)'
    Write-Host '  1. FHD        1920x1080 (16:9)'
    Write-Host '  2. 2K / QHD   2560x1440 (16:9)'
    Write-Host '  3. 4K / UHD   3840x2160 (16:9)'
    Write-Host '  4. Wide       3440x1440 (21:9)'
    Write-Host '  5. Ultra-Wide 5120x1440 (32:9)'
    $rc = (Read-Host 'Choice [A]').Trim().ToUpperInvariant()
    switch ($rc) {
        '1' { return 'FHD' }
        '2' { return '2K' }
        '3' { return '4K' }
        '4' { return 'Wide' }
        '5' { return 'UltraWide' }
        default { return 'Auto' }
    }
}

function Set-GulOSWallpaper {
    param([string]$Preset = 'Auto')
    $scr = Get-PrimaryScreenResolution
    $res = Resolve-GulOSVisualAsset -AssetsDir $assetsDir -Kind 'wallpaper' -Preset $Preset -ScreenWidth $scr.Width -ScreenHeight $scr.Height
    $wpPath = $res.Path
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
    Write-Host ("Applied GulOS FOR WINDOWS wallpaper ({0}: {1})." -f $res.Preset, $res.FileName) -ForegroundColor Green
}

function Set-GulOSLockscreen {
    param([string]$Preset = 'Auto')
    $scr = Get-PrimaryScreenResolution
    $res = Resolve-GulOSVisualAsset -AssetsDir $assetsDir -Kind 'lockscreen' -Preset $Preset -ScreenWidth $scr.Width -ScreenHeight $scr.Height
    $lsPath = $res.Path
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
    Write-Host ("Applied GulOS FOR WINDOWS lockscreen ({0}: {1})." -f $res.Preset, $res.FileName) -ForegroundColor Green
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

if (-not [string]::IsNullOrWhiteSpace($Action)) {
    switch ($Action) {
        'Status' {
            $scr = Get-PrimaryScreenResolution
            Write-Output ("Detected primary display: {0}x{1} ({2})" -f $scr.Width, $scr.Height, $scr.Source)
            Write-Output ("Assets directory: {0}" -f $assetsDir)
        }
        'Apply'           { Set-GulOSWallpaper -Preset $Preset; Set-GulOSLockscreen -Preset $Preset; Set-GulOSAccent }
        'ApplyWallpaper'  { Set-GulOSWallpaper -Preset $Preset }
        'ApplyLockscreen' { Set-GulOSLockscreen -Preset $Preset }
        'ClearLockscreen' { Clear-GulOSLockscreen }
        'ApplyAccent'     { Set-GulOSAccent }
        'Remove'          { Clear-GulOSLockscreen; Write-Output 'Cleared lockscreen override. Use Restore Baseline -> Appearance for full theme revert.' }
    }
    exit 0
}

while ($true) {
    Write-Host ''
    Write-Host '--- GulOS FOR WINDOWS Visual Identity (Orange Dawn / Dusk) ---' -ForegroundColor Cyan
    Write-Host ("Assets folder: {0}" -f $assetsDir)
    Write-Host '  1. Apply ALL (Wallpaper + Lockscreen + Dark Mode & #FF7A2F Accent)'
    Write-Host '  2. Apply Desktop Wallpaper only (FHD / 2K / 4K / Wide / Ultra-Wide)'
    Write-Host '  3. Apply Lockscreen only (FHD / 2K / 4K / Wide / Ultra-Wide)'
    Write-Host '  4. Clear Lockscreen override (return control to Windows Settings)'
    Write-Host '  5. Apply Dark Mode + Horizon Orange (#FF7A2F) Accent'
    Write-Host '  0. Back'
    $c = Read-Host 'Select'

    switch ($c) {
        '1' {
            $preset = Select-ResolutionPreset
            Set-GulOSWallpaper -Preset $preset
            Set-GulOSLockscreen -Preset $preset
            Set-GulOSAccent
        }
        '2' {
            $preset = Select-ResolutionPreset
            Set-GulOSWallpaper -Preset $preset
        }
        '3' {
            $preset = Select-ResolutionPreset
            Set-GulOSLockscreen -Preset $preset
        }
        '4' { Clear-GulOSLockscreen }
        '5' { Set-GulOSAccent }
        '0' { return }
        default { Write-Host 'Invalid choice.' -ForegroundColor Yellow }
    }
}
