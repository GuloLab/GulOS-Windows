# GulOS Toolkit - Toggle GulOS FOR WINDOWS Visual Identity (Orange Dawn / Dusk)
# Safe In-Place: uses assets in C:\ProgramData\GulOS\Assets\ and allows full reset.

param(
    [ValidateSet('', 'Status', 'Apply', 'ApplyWallpaper', 'ApplyLockscreen', 'ClearLockscreen', 'ApplyAccent', 'Remove')][string]$Action = '',
    [ValidateSet('Auto', 'FHD', '2K', '4K', 'Wide', 'UltraWide')][string]$Preset = 'Auto',
    [switch]$NoPrompt
)

# A failed write stops here with exit code 1 instead of being followed by a success message
$ErrorActionPreference = 'Stop'
trap {
    Write-Host ("FAILED: {0}" -f $_.Exception.Message) -ForegroundColor Red
    if (-not $NoPrompt -and [string]::IsNullOrWhiteSpace($Action)) { Read-Host 'Press Enter to continue' | Out-Null }
    exit 1
}
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$p = New-Object Security.Principal.WindowsPrincipal($id)
if ($Action -ne 'Status' -and -not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Output 'Administrator privileges required.'
    if (-not $NoPrompt) { Read-Host 'Press Enter to continue' | Out-Null }
    exit 1
}

$assetsDir = 'C:\ProgramData\GulOS\Assets'
$cspKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP'

function Initialize-DisplayWallType {
    if ('GulOSNative.DisplayWall' -as [type]) { return $true }
    try {
        Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

namespace GulOSNative {
    [StructLayout(LayoutKind.Sequential)]
    public struct WpRect {
        public int Left;
        public int Top;
        public int Right;
        public int Bottom;
    }

    public class MonitorEntry {
        public string Id;
        public int Left;
        public int Top;
        public int Width;
        public int Height;
    }

    [ComImport]
    [Guid("B92B56A9-8B55-4E14-9A89-0199BBB6F93B")]
    [InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IDesktopWallpaper {
        void SetWallpaper([MarshalAs(UnmanagedType.LPWStr)] string monitorID, [MarshalAs(UnmanagedType.LPWStr)] string wallpaper);
        [return: MarshalAs(UnmanagedType.LPWStr)]
        string GetWallpaper([MarshalAs(UnmanagedType.LPWStr)] string monitorID);
        [return: MarshalAs(UnmanagedType.LPWStr)]
        string GetMonitorDevicePathAt(uint monitorIndex);
        uint GetMonitorDevicePathCount();
        void GetMonitorRECT([MarshalAs(UnmanagedType.LPWStr)] string monitorID, out WpRect displayRect);
        void SetBackgroundColor(uint color);
        uint GetBackgroundColor();
        void SetPosition(int position);
        int GetPosition();
        void SetSlideshow(IntPtr items);
        IntPtr GetSlideshow();
        void SetSlideshowOptions(int options, uint slideshowTick);
        void GetSlideshowOptions(out int options, out uint slideshowTick);
        void AdvanceSlideshow([MarshalAs(UnmanagedType.LPWStr)] string monitorID, int direction);
        int GetStatus();
        void Enable([MarshalAs(UnmanagedType.Bool)] bool enable);
    }

    public static class DisplayWall {
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        public struct DEVMODE {
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmDeviceName;
            public ushort dmSpecVersion, dmDriverVersion, dmSize, dmDriverExtra;
            public uint dmFields;
            public int dmPositionX, dmPositionY;
            public uint dmDisplayOrientation, dmDisplayFixedOutput;
            public short dmColor, dmDuplex, dmYResolution, dmTTOption, dmCollate;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmFormName;
            public ushort dmLogPixels;
            public uint dmBitsPerPel, dmPelsWidth, dmPelsHeight, dmDisplayFlags, dmDisplayFrequency;
            public uint dmICMMethod, dmICMIntent, dmMediaType, dmDitherType, dmReserved1, dmReserved2, dmPanningWidth, dmPanningHeight;
        }

        [DllImport("user32.dll")]
        private static extern bool SetProcessDpiAwarenessContext(IntPtr value);
        [DllImport("user32.dll")]
        private static extern bool SetProcessDPIAware();
        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        private static extern bool EnumDisplaySettingsW(string lpszDeviceName, int iModeNum, ref DEVMODE lpDevMode);
        [DllImport("user32.dll", CharSet = CharSet.Auto, SetLastError = true)]
        public static extern int SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni);

        public static void EnableDpiAwareness() {
            try {
                if (SetProcessDpiAwarenessContext((IntPtr)(-4))) return;
            } catch { }
            try { SetProcessDPIAware(); } catch { }
        }

        public static bool GetPrimaryPhysicalSize(out int width, out int height) {
            width = 0;
            height = 0;
            try {
                DEVMODE dm = new DEVMODE();
                dm.dmSize = (ushort)Marshal.SizeOf(typeof(DEVMODE));
                if (EnumDisplaySettingsW(null, -1, ref dm) && dm.dmPelsWidth >= 640 && dm.dmPelsHeight >= 480) {
                    width = (int)dm.dmPelsWidth;
                    height = (int)dm.dmPelsHeight;
                    return true;
                }
            } catch { }
            return false;
        }

        public static MonitorEntry[] GetMonitors() {
            Type t = Type.GetTypeFromCLSID(new Guid("C2CF3110-460E-4FC1-B9D0-8A1C0C9CC4BD"));
            IDesktopWallpaper dw = (IDesktopWallpaper)Activator.CreateInstance(t);
            try {
                uint cnt = dw.GetMonitorDevicePathCount();
                List<MonitorEntry> list = new List<MonitorEntry>();
                for (uint i = 0; i < cnt; i++) {
                    string id = dw.GetMonitorDevicePathAt(i);
                    WpRect rc;
                    try {
                        dw.GetMonitorRECT(id, out rc);
                    } catch {
                        continue;
                    }
                    int w = rc.Right - rc.Left;
                    int h = rc.Bottom - rc.Top;
                    if (w <= 0 || h <= 0) continue;
                    list.Add(new MonitorEntry { Id = id, Left = rc.Left, Top = rc.Top, Width = w, Height = h });
                }
                return list.ToArray();
            } finally {
                Marshal.ReleaseComObject(dw);
            }
        }

        public static void SetPerMonitor(string[] ids, string[] paths, int position) {
            Type t = Type.GetTypeFromCLSID(new Guid("C2CF3110-460E-4FC1-B9D0-8A1C0C9CC4BD"));
            IDesktopWallpaper dw = (IDesktopWallpaper)Activator.CreateInstance(t);
            try {
                dw.SetPosition(position);
                for (int i = 0; i < ids.Length && i < paths.Length; i++) {
                    dw.SetWallpaper(ids[i], paths[i]);
                }
            } finally {
                Marshal.ReleaseComObject(dw);
            }
        }
    }
}
'@ -ErrorAction Stop
        return $true
    } catch {
        return $false
    }
}

function Get-PrimaryScreenResolution {
    if (Initialize-DisplayWallType) {
        [GulOSNative.DisplayWall]::EnableDpiAwareness()
        [int]$pw = 0
        [int]$ph = 0
        if ([GulOSNative.DisplayWall]::GetPrimaryPhysicalSize([ref]$pw, [ref]$ph)) {
            return [PSCustomObject]@{ Width = $pw; Height = $ph; Source = 'Win32Physical' }
        }
    }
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

function Ensure-AdaptedVisualAsset {
    param(
        [Parameter(Mandatory = $true)][string]$AssetsDir,
        [Parameter(Mandatory = $true)][ValidateSet('wallpaper', 'lockscreen')][string]$Kind,
        [ValidateSet('Auto', 'FHD', '2K', '4K', 'Wide', 'UltraWide')][string]$Preset = 'Auto',
        [int]$ScreenWidth = 1920,
        [int]$ScreenHeight = 1080,
        [string]$OutputDir = ''
    )
    $resolved = Resolve-GulOSVisualAsset -AssetsDir $AssetsDir -Kind $Kind -Preset $Preset -ScreenWidth $ScreenWidth -ScreenHeight $ScreenHeight
    if ($Preset -ne 'Auto' -or $ScreenWidth -lt 320 -or $ScreenHeight -lt 200) {
        return $resolved
    }
    if (-not (Test-Path -LiteralPath $resolved.Path)) {
        return $resolved
    }
    if ([string]::IsNullOrWhiteSpace($OutputDir)) {
        $OutputDir = $AssetsDir
    }
    try {
        Add-Type -AssemblyName System.Drawing -ErrorAction Stop
        $chk = [System.Drawing.Image]::FromFile($resolved.Path)
        try {
            if ($chk.Width -eq $ScreenWidth -and $chk.Height -eq $ScreenHeight) {
                return $resolved
            }
        } finally {
            $chk.Dispose()
        }

        $targetRatio = [double]$ScreenWidth / [double]$ScreenHeight
        $masterName = if ($targetRatio -ge 2.9) {
            "{0}-5120x1440.jpg" -f $Kind
        } elseif ($targetRatio -ge 2.05) {
            "{0}-3440x1440.jpg" -f $Kind
        } else {
            "{0}-3840x2160.jpg" -f $Kind
        }
        $masterPath = Join-Path $AssetsDir $masterName
        if (-not (Test-Path -LiteralPath $masterPath)) {
            $masterPath = $resolved.Path
        }

        if (-not (Test-Path -LiteralPath $OutputDir)) {
            New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
        }
        $outName = "{0}-adapted-{1}x{2}.jpg" -f $Kind, $ScreenWidth, $ScreenHeight
        $outPath = Join-Path $OutputDir $outName
        if (Test-Path -LiteralPath $outPath) {
            $exImg = $null
            try {
                $exImg = [System.Drawing.Image]::FromFile($outPath)
                if ($exImg.Width -eq $ScreenWidth -and $exImg.Height -eq $ScreenHeight) {
                    return [PSCustomObject]@{ Path = $outPath; Preset = ("Adapted-{0}x{1}" -f $ScreenWidth, $ScreenHeight); FileName = $outName }
                }
            } catch {
            } finally {
                if ($null -ne $exImg) { $exImg.Dispose() }
            }
        }

        $srcImg = $null
        $dstBmp = $null
        $gfx = $null
        $encParams = $null
        try {
            $srcImg = [System.Drawing.Image]::FromFile($masterPath)
            $srcRatio = [double]$srcImg.Width / [double]$srcImg.Height
            if ($srcRatio -gt $targetRatio) {
                $cropH = $srcImg.Height
                $cropW = [int][Math]::Round($cropH * $targetRatio)
                $cropX = [int][Math]::Floor(($srcImg.Width - $cropW) / 2.0)
                $cropY = 0
            } else {
                $cropW = $srcImg.Width
                $cropH = [int][Math]::Round($cropW / $targetRatio)
                $cropX = 0
                $cropY = [int][Math]::Floor(($srcImg.Height - $cropH) / 2.0)
            }
            if ($cropW -lt 1) { $cropW = 1 }
            if ($cropH -lt 1) { $cropH = 1 }

            $dstBmp = New-Object System.Drawing.Bitmap($ScreenWidth, $ScreenHeight, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
            $gfx = [System.Drawing.Graphics]::FromImage($dstBmp)
            $gfx.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $gfx.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
            $gfx.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
            $gfx.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
            $srcRect = New-Object System.Drawing.Rectangle($cropX, $cropY, $cropW, $cropH)
            $dstRect = New-Object System.Drawing.Rectangle(0, 0, $ScreenWidth, $ScreenHeight)
            $gfx.DrawImage($srcImg, $dstRect, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)

            $jpgCodec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' } | Select-Object -First 1
            if ($null -ne $jpgCodec) {
                $encParams = New-Object System.Drawing.Imaging.EncoderParameters(1)
                $encParams.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]98)
                $dstBmp.Save($outPath, $jpgCodec, $encParams)
            } else {
                $dstBmp.Save($outPath, [System.Drawing.Imaging.ImageFormat]::Jpeg)
            }
        } finally {
            if ($null -ne $encParams) { $encParams.Dispose() }
            if ($null -ne $gfx) { $gfx.Dispose() }
            if ($null -ne $dstBmp) { $dstBmp.Dispose() }
            if ($null -ne $srcImg) { $srcImg.Dispose() }
        }
        return [PSCustomObject]@{ Path = $outPath; Preset = ("Adapted-{0}x{1}" -f $ScreenWidth, $ScreenHeight); FileName = $outName }
    } catch {
        return $resolved
    }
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
    if (Initialize-DisplayWallType) {
        [GulOSNative.DisplayWall]::EnableDpiAwareness()
        try {
            $monitors = @([GulOSNative.DisplayWall]::GetMonitors())
            if ($monitors.Count -ge 1) {
                $primaryIdx = 0
                for ($i = 0; $i -lt $monitors.Count; $i++) {
                    if ($monitors[$i].Left -eq 0 -and $monitors[$i].Top -eq 0) {
                        $primaryIdx = $i
                        break
                    }
                }
                $ids = New-Object System.Collections.Generic.List[string]
                $paths = New-Object System.Collections.Generic.List[string]
                $summary = New-Object System.Collections.Generic.List[string]
                $primaryPath = ''
                for ($i = 0; $i -lt $monitors.Count; $i++) {
                    $m = $monitors[$i]
                    $isPrimary = ($i -eq $primaryIdx)
                    $monKind = if ($isPrimary) { 'wallpaper' } else { 'lockscreen' }
                    $res = Ensure-AdaptedVisualAsset -AssetsDir $assetsDir -Kind $monKind -Preset $Preset -ScreenWidth $m.Width -ScreenHeight $m.Height -OutputDir $assetsDir
                    if (Test-Path -LiteralPath $res.Path) {
                        $ids.Add($m.Id)
                        $paths.Add($res.Path)
                        $role = if ($isPrimary) { 'primary' } else { 'secondary' }
                        $summary.Add(("{0}:{1}x{2}->{3}" -f $role, $m.Width, $m.Height, $res.FileName))
                        if ($isPrimary -or [string]::IsNullOrWhiteSpace($primaryPath)) {
                            $primaryPath = $res.Path
                        }
                    }
                }
                if ($ids.Count -ge 1) {
                    Set-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name 'WallpaperStyle' -Value '10'
                    Set-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name 'TileWallpaper' -Value '0'
                    [GulOSNative.DisplayWall]::SetPerMonitor($ids.ToArray(), $paths.ToArray(), 4)
                    if (-not [string]::IsNullOrWhiteSpace($primaryPath)) {
                        Set-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name 'WallPaper' -Value $primaryPath
                    }
                    Write-Host ("Applied per-monitor GulOS wallpaper on {0} display(s): {1}" -f $ids.Count, ($summary -join ', ')) -ForegroundColor Green
                    return
                }
            }
        } catch { }
    }
    $scr = Get-PrimaryScreenResolution
    $res = Ensure-AdaptedVisualAsset -AssetsDir $assetsDir -Kind 'wallpaper' -Preset $Preset -ScreenWidth $scr.Width -ScreenHeight $scr.Height -OutputDir $assetsDir
    $wpPath = $res.Path
    if (-not (Test-Path -LiteralPath $wpPath)) {
        throw ("Wallpaper asset not found: {0}" -f $wpPath)
    }
    Set-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name 'WallPaper' -Value $wpPath
    Set-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name 'WallpaperStyle' -Value '10'
    Set-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name 'TileWallpaper' -Value '0'
    try {
        if (Initialize-DisplayWallType) {
            [GulOSNative.DisplayWall]::SystemParametersInfo(0x0014, 0, $wpPath, 0x01 -bor 0x02) | Out-Null
        }
    } catch { }
    Write-Host ("Applied GulOS FOR WINDOWS wallpaper ({0}: {1})." -f $res.Preset, $res.FileName) -ForegroundColor Green
}

function Set-GulOSLockscreen {
    param([string]$Preset = 'Auto')
    $scr = Get-PrimaryScreenResolution
    $res = Ensure-AdaptedVisualAsset -AssetsDir $assetsDir -Kind 'lockscreen' -Preset $Preset -ScreenWidth $scr.Width -ScreenHeight $scr.Height -OutputDir $assetsDir
    $lsPath = $res.Path
    if (-not (Test-Path -LiteralPath $lsPath)) {
        throw ("Lockscreen asset not found: {0}" -f $lsPath)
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
        $present = (Get-Item -LiteralPath $cspKey).GetValueNames()
        foreach ($name in @('LockScreenImagePath', 'LockScreenImageUrl', 'LockScreenImageStatus')) {
            if ($present -contains $name) { Remove-ItemProperty -LiteralPath $cspKey -Name $name }
        }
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
