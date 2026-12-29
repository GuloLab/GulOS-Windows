# GulOS OSINT Toolkit - Metadata Inspector & Safe Cleaner
# Uses ExifTool when installed; falls back to native SHA-256 + image properties.
# Cleaning ALWAYS writes a separate '_clean' copy so original evidence is never modified.

param(
    [ValidateSet('', 'Inspect', 'Clean')][string]$Action = '',
    [string]$FilePath = '',
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'
$exifTool = Get-Command -Name 'exiftool.exe' -ErrorAction SilentlyContinue
if ($null -eq $exifTool) { $exifTool = Get-Command -Name 'exiftool' -ErrorAction SilentlyContinue }

function Show-FileMetadata([string]$FilePath) {
    $item = Get-Item -LiteralPath $FilePath -ErrorAction SilentlyContinue
    if ($null -eq $item) { Write-Host 'File not found.' -ForegroundColor Red; return }
    $hash = (Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    Write-Host ''
    Write-Host ("File   : {0}" -f $item.FullName) -ForegroundColor Cyan
    Write-Host ("Size   : {0} bytes" -f $item.Length)
    Write-Host ("SHA256 : {0}" -f $hash)
    Write-Host ("ModUTC : {0}" -f $item.LastWriteTimeUtc.ToString('yyyy-MM-dd HH:mm:ssZ'))
    Write-Host ''
    if ($null -ne $exifTool) {
        & $exifTool.Source $item.FullName
    } else {
        Write-Host '[INFO] ExifTool not installed. Showing basic image metadata if applicable.' -ForegroundColor Yellow
        if ($item.Extension -match '(?i)\.(jpg|jpeg|png|tif|tiff|bmp|webp)$') {
            try {
                Add-Type -AssemblyName System.Drawing
                $img = [System.Drawing.Image]::FromFile($item.FullName)
                Write-Host ("Dimensions : {0}x{1}  Format={2}  EXIF tags={3}" -f $img.Width, $img.Height, $img.PixelFormat, $img.PropertyIdList.Count)
                $img.Dispose()
            } catch { }
        }
    }
}

function New-CleanMetadataCopy([string]$FilePath) {
    $item = Get-Item -LiteralPath $FilePath -ErrorAction SilentlyContinue
    if ($null -eq $item) { Write-Host 'File not found.' -ForegroundColor Red; return }
    $cleanPath = Join-Path $item.DirectoryName ("{0}_clean{1}" -f $item.BaseName, $item.Extension)
    Copy-Item -LiteralPath $item.FullName -Destination $cleanPath -Force

    if ($null -ne $exifTool) {
        & $exifTool.Source -all= -overwrite_original $cleanPath
        Write-Host ("Cleaned metadata copy created: {0}" -f $cleanPath) -ForegroundColor Green
    } elseif ($item.Extension -match '(?i)\.(jpg|jpeg|png|bmp)$') {
        try {
            Add-Type -AssemblyName System.Drawing
            $src = [System.Drawing.Image]::FromFile($item.FullName)
            $bmp = New-Object System.Drawing.Bitmap($src.Width, $src.Height)
            $g = [System.Drawing.Graphics]::FromImage($bmp)
            $g.DrawImage($src, 0, 0, $src.Width, $src.Height)
            $g.Dispose()
            $src.Dispose()
            $fmt = switch ($item.Extension.ToLowerInvariant()) {
                '.png' { [System.Drawing.Imaging.ImageFormat]::Png }
                '.bmp' { [System.Drawing.Imaging.ImageFormat]::Bmp }
                default { [System.Drawing.Imaging.ImageFormat]::Jpeg }
            }
            $bmp.Save($cleanPath, $fmt)
            $bmp.Dispose()
            Write-Host ("Stripped image metadata copy created (re-encoded): {0}" -f $cleanPath) -ForegroundColor Green
        } catch {
            Write-Host ("Failed stripping image metadata: {0}" -f $_.Exception.Message) -ForegroundColor Yellow
        }
    } else {
        Write-Host 'ExifTool is required to strip metadata from non-image files (PDF/DOCX/MP4).' -ForegroundColor Yellow
        Remove-Item -LiteralPath $cleanPath -Force -ErrorAction SilentlyContinue
    }
}

if (-not [string]::IsNullOrWhiteSpace($Action)) {
    $fp = ([string]$FilePath).Trim('"')
    if ([string]::IsNullOrWhiteSpace($fp)) { Write-Output 'No file path provided.'; exit 1 }
    if ($Action -eq 'Inspect') { Show-FileMetadata -FilePath $fp }
    elseif ($Action -eq 'Clean') { New-CleanMetadataCopy -FilePath $fp }
    exit 0
}

while ($true) {
    Write-Host ''
    Write-Host '--- Metadata Inspector & Safe Cleaner ---' -ForegroundColor Cyan
    Write-Host ("ExifTool detected: {0}" -f ($null -ne $exifTool))
    Write-Host '  1. Inspect metadata of a file'
    Write-Host '  2. Create metadata-stripped copy (_clean) — original untouched'
    Write-Host '  0. Back'
    $c = Read-Host 'Select'
    switch ($c) {
        '1' {
            $fp = (Read-Host 'Enter full file path').Trim('"')
            Show-FileMetadata -FilePath $fp
        }
        '2' {
            $fp = (Read-Host 'Enter full file path').Trim('"')
            New-CleanMetadataCopy -FilePath $fp
        }
        '0' { return }
        default { Write-Host 'Invalid choice.' -ForegroundColor Yellow }
    }
}
