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

# From here on a failed write must never be followed by an OK line
$ErrorActionPreference = 'Stop'
trap {
    Write-GulOSLog -Level WARN -Component 'branding' -Message ("Mode {0} failed: {1}" -f $Mode, $_.Exception.Message)
    exit 0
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
    Repair-CurrentUserEnvironment | Out-Null
    $sid = Get-InteractiveUserSid
    $deskKey = if (-not [string]::IsNullOrWhiteSpace($sid)) { "Registry::HKEY_USERS\$sid\Control Panel\Desktop" } else { '' }

    $perMonApplied = $false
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
                    $res = Ensure-AdaptedVisualAsset -AssetsDir $assetsDest -Kind $monKind -Preset $Resolution -ScreenWidth $m.Width -ScreenHeight $m.Height -OutputDir $assetsDest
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
                    if (-not [string]::IsNullOrWhiteSpace($deskKey)) {
                        if (-not (Test-Path -LiteralPath $deskKey)) { New-Item -Path $deskKey -Force | Out-Null }
                        New-ItemProperty -LiteralPath $deskKey -Name 'WallpaperStyle' -PropertyType String -Value '10' -Force | Out-Null
                        New-ItemProperty -LiteralPath $deskKey -Name 'TileWallpaper' -PropertyType String -Value '0' -Force | Out-Null
                    }
                    [GulOSNative.DisplayWall]::SetPerMonitor($ids.ToArray(), $paths.ToArray(), 4)
                    if (-not [string]::IsNullOrWhiteSpace($deskKey) -and -not [string]::IsNullOrWhiteSpace($primaryPath)) {
                        New-ItemProperty -LiteralPath $deskKey -Name 'WallPaper' -PropertyType String -Value $primaryPath -Force | Out-Null
                    }
                    Write-GulOSLog -Level OK -Component 'branding' -Message ("Applied per-monitor wallpaper on {0} display(s): {1}" -f $ids.Count, ($summary -join ', '))
                    $perMonApplied = $true
                }
            }
        } catch {
            Write-GulOSLog -Level INFO -Component 'branding' -Message ("Per-monitor wallpaper unavailable, falling back: {0}" -f $_.Exception.Message)
        }
    }

    if (-not $perMonApplied) {
        $scr = Get-PrimaryScreenResolution
        $resolved = Ensure-AdaptedVisualAsset -AssetsDir $assetsDest -Kind 'wallpaper' -Preset $Resolution -ScreenWidth $scr.Width -ScreenHeight $scr.Height -OutputDir $assetsDest
        $wpPath = $resolved.Path
        if (-not (Test-Path -LiteralPath $wpPath)) {
            Write-GulOSLog -Level WARN -Component 'branding' -Message 'wallpaper asset not found. Skipping wallpaper change.'
            exit 0
        }
        if ([string]::IsNullOrWhiteSpace($sid)) {
            Write-GulOSLog -Level WARN -Component 'branding' -Message 'Could not resolve interactive user SID; skipping wallpaper change.'
            exit 0
        }
        if (-not (Test-Path -LiteralPath $deskKey)) {
            New-Item -Path $deskKey -Force | Out-Null
        }
        New-ItemProperty -LiteralPath $deskKey -Name 'WallPaper' -PropertyType String -Value $wpPath -Force | Out-Null
        New-ItemProperty -LiteralPath $deskKey -Name 'WallpaperStyle' -PropertyType String -Value '10' -Force | Out-Null
        New-ItemProperty -LiteralPath $deskKey -Name 'TileWallpaper' -PropertyType String -Value '0' -Force | Out-Null

        try {
            if (Initialize-DisplayWallType) {
                [GulOSNative.DisplayWall]::SystemParametersInfo(0x0014, 0, $wpPath, 0x01 -bor 0x02) | Out-Null
            }
        } catch { }
        Write-GulOSLog -Level OK -Component 'branding' -Message ("Applied GulOS FOR WINDOWS wallpaper ({0}, detected {1}x{2} via {3}): {4}" -f $resolved.Preset, $scr.Width, $scr.Height, $scr.Source, $wpPath)
    }
    exit 0
}

if ($Mode -eq 'Lockscreen') {
    $scr = Get-PrimaryScreenResolution
    $resolved = Ensure-AdaptedVisualAsset -AssetsDir $assetsDest -Kind 'lockscreen' -Preset $Resolution -ScreenWidth $scr.Width -ScreenHeight $scr.Height -OutputDir $assetsDest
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
