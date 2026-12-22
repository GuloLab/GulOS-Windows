# GulOS Toolkit - Display detection and wallpaper / lockscreen selection
# Dot-sourced by scripts\07-apply-branding.ps1 and Toggle-Branding.ps1. Never writes to the registry.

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
