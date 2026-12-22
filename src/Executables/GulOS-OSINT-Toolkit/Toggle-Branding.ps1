# GulOS OSINT Toolkit - Toggle Official Visual Identity (Cobalt-Petrol & Cyan-Glacier)
# Safe In-Place: uses assets in C:\ProgramData\GulOS-OSINT\Assets\ and allows full reset.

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

$assetsDir = 'C:\ProgramData\GulOS-OSINT\Assets'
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

function Set-OsintWallpaper {
    param([string]$Preset = 'Auto')
    $scr = Get-PrimaryScreenResolution
    $res = Resolve-OsintVisualAsset -AssetsDir $assetsDir -Kind 'wallpaper' -Preset $Preset -ScreenWidth $scr.Width -ScreenHeight $scr.Height
    $wpPath = $res.Path
    if (-not (Test-Path -LiteralPath $wpPath)) {
        Write-Host ("Wallpaper asset not found: {0}" -f $wpPath) -ForegroundColor Yellow
        return
    }
    Set-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name 'WallPaper' -Value $wpPath
    Set-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name 'WallpaperStyle' -Value '10'
    Set-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name 'TileWallpaper' -Value '0'
    try {
        if (-not ('GulOSOsintNative.ToolkitWallpaper' -as [type])) {
            Add-Type -Namespace 'GulOSOsintNative' -Name 'ToolkitWallpaper' -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("user32.dll", CharSet = System.Runtime.InteropServices.CharSet.Auto, SetLastError = true)]
public static extern int SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni);
'@ -ErrorAction Stop
        }
        [GulOSOsintNative.ToolkitWallpaper]::SystemParametersInfo(0x0014, 0, $wpPath, 0x01 -bor 0x02) | Out-Null
    } catch { }
    Write-Host ("Applied GulOS OSINT wallpaper ({0}: {1})." -f $res.Preset, $res.FileName) -ForegroundColor Cyan
}

function Set-OsintLockscreen {
    param([string]$Preset = 'Auto')
    $scr = Get-PrimaryScreenResolution
    $res = Resolve-OsintVisualAsset -AssetsDir $assetsDir -Kind 'lockscreen' -Preset $Preset -ScreenWidth $scr.Width -ScreenHeight $scr.Height
    $lsPath = $res.Path
    if (-not (Test-Path -LiteralPath $lsPath)) {
        Write-Host ("Lockscreen asset not found: {0}" -f $lsPath) -ForegroundColor Yellow
        return
    }
    $edId = (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name 'EditionID' -ErrorAction SilentlyContinue).EditionID
    if ($edId -match '^(?i)Core') {
        Write-Host ("[NOTE] Windows 11 Home ({0}) ignores PersonalizationCSP lockscreen policy." -f $edId) -ForegroundColor Yellow
        Write-Host ("       Set manually in Settings -> Personalization -> Lock screen: {0}" -f $lsPath) -ForegroundColor Yellow
    }
    if (-not (Test-Path -LiteralPath $cspKey)) { New-Item -Path $cspKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImagePath' -PropertyType String -Value $lsPath -Force | Out-Null
    New-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImageUrl' -PropertyType String -Value $lsPath -Force | Out-Null
    New-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImageStatus' -PropertyType DWord -Value 1 -Force | Out-Null
    Write-Host ("Applied GulOS OSINT lockscreen ({0}: {1})." -f $res.Preset, $res.FileName) -ForegroundColor Cyan
}

function Clear-OsintLockscreen {
    if (Test-Path -LiteralPath $cspKey) {
        Remove-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImagePath' -ErrorAction SilentlyContinue
        Remove-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImageUrl' -ErrorAction SilentlyContinue
        Remove-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImageStatus' -ErrorAction SilentlyContinue
    }
    Write-Host 'Cleared PersonalizationCSP lockscreen override.' -ForegroundColor Green
}

function Set-OsintAccent {
    $accentAbgr = [BitConverter]::ToInt32([byte[]](0x18, 0xE8, 0xF5, 0xFF), 0)
    $colorizationArgb = [BitConverter]::ToInt32([byte[]](0xF5, 0xE8, 0x18, 0xC4), 0)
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

    $accKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent'
    if (-not (Test-Path -LiteralPath $accKey)) { New-Item -Path $accKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $accKey -Name 'AccentColorMenu' -PropertyType DWord -Value $accentAbgr -Force | Out-Null
    New-ItemProperty -LiteralPath $accKey -Name 'StartColorMenu' -PropertyType DWord -Value $accentAbgr -Force | Out-Null
    New-ItemProperty -LiteralPath $accKey -Name 'AccentPalette' -PropertyType Binary -Value $paletteBytes -Force | Out-Null

    Write-Host 'Applied dark mode and Cyan-Glacier (#18E8F5) accent palette.' -ForegroundColor Cyan
}

if (-not [string]::IsNullOrWhiteSpace($Action)) {
    switch ($Action) {
        'Status' {
            $scr = Get-PrimaryScreenResolution
            Write-Output ("Detected primary display: {0}x{1} ({2})" -f $scr.Width, $scr.Height, $scr.Source)
            Write-Output ("Assets directory: {0}" -f $assetsDir)
        }
        'Apply'           { Set-OsintWallpaper -Preset $Preset; Set-OsintLockscreen -Preset $Preset; Set-OsintAccent }
        'ApplyWallpaper'  { Set-OsintWallpaper -Preset $Preset }
        'ApplyLockscreen' { Set-OsintLockscreen -Preset $Preset }
        'ClearLockscreen' { Clear-OsintLockscreen }
        'ApplyAccent'     { Set-OsintAccent }
        'Remove'          { Clear-OsintLockscreen; Write-Output 'Cleared lockscreen override. Use Restore Baseline -> Appearance for full theme revert.' }
    }
    exit 0
}

while ($true) {
    Write-Host ''
    Write-Host '--- GulOS OSINT Visual Identity (Cobalt-Petrol & Cyan-Glacier) ---' -ForegroundColor Cyan
    Write-Host '  1. Apply ALL (Wallpaper + Lockscreen + Dark Mode & #18E8F5 Accent)'
    Write-Host '  2. Apply Desktop Wallpaper only (FHD / 2K / 4K / Wide / Ultra-Wide)'
    Write-Host '  3. Apply Lockscreen only (FHD / 2K / 4K / Wide / Ultra-Wide)'
    Write-Host '  4. Clear Lockscreen override (return control to Windows Settings)'
    Write-Host '  5. Apply Dark Mode + Cyan-Glacier (#18E8F5) Accent'
    Write-Host '  0. Back'
    $c = Read-Host 'Select'

    switch ($c) {
        '1' {
            $preset = Select-ResolutionPreset
            Set-OsintWallpaper -Preset $preset
            Set-OsintLockscreen -Preset $preset
            Set-OsintAccent
        }
        '2' {
            $preset = Select-ResolutionPreset
            Set-OsintWallpaper -Preset $preset
        }
        '3' {
            $preset = Select-ResolutionPreset
            Set-OsintLockscreen -Preset $preset
        }
        '4' { Clear-OsintLockscreen }
        '5' { Set-OsintAccent }
        '0' { return }
        default { Write-Host 'Invalid choice.' -ForegroundColor Yellow }
    }
}
