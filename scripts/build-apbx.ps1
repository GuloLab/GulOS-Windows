# GulOS Playbook - Build .apbx packages for EN and FR locales
# Uses 7z.exe with ZipCrypto (-tzip -pmalte) for AME Wizard compatibility.
# The version comes from <Version> in src\playbook.conf.template, its only source.

param(
    [string[]]$Languages = @('en', 'fr'),
    [string]$Password = 'malte',
    [switch]$Unencrypted,
    [switch]$SkipValidation
)

$ErrorActionPreference = 'Stop'
$scriptsDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
$repoRoot = Split-Path -Path $scriptsDir -Parent
$srcDir = Join-Path $repoRoot 'src'
$localesDir = Join-Path $repoRoot 'locales'
$distDir = Join-Path $repoRoot 'dist'

if (-not $SkipValidation) {
    & (Join-Path $scriptsDir 'validate-playbook.ps1') -RepoRoot $repoRoot
    if ($LASTEXITCODE -ne 0) {
        Write-Host 'Build aborted because validation failed.' -ForegroundColor Red
        exit 1
    }
}

$sevenZip = Get-Command -Name '7z.exe' -ErrorAction SilentlyContinue
if ($null -eq $sevenZip -and -not $Unencrypted) {
    throw '7z.exe is required to build encrypted AME Wizard .apbx archives. Install 7-Zip or pass -Unencrypted.'
}

if (-not (Test-Path -LiteralPath $distDir)) {
    New-Item -ItemType Directory -Path $distDir -Force | Out-Null
}

$templatePath = Join-Path $srcDir 'playbook.conf.template'
$templateText = Get-Content -LiteralPath $templatePath -Raw -Encoding UTF8
$Version = ([xml]$templateText).Playbook.Version
if ($Version -notmatch '^\d+\.\d+\.\d+$') {
    throw ("Invalid <Version> in playbook.conf.template: '{0}'" -f $Version)
}

$checksums = New-Object System.Collections.Generic.List[string]
Write-Host ''
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host ("  Building GulOS Playbook v{0} (.apbx)" -f $Version) -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor Cyan

foreach ($lang in $Languages) {
    $langLower = $lang.ToLowerInvariant()
    $langUpper = $lang.ToUpperInvariant()
    $localeFile = Join-Path $localesDir ("{0}.json" -f $langLower)
    if (-not (Test-Path -LiteralPath $localeFile)) {
        throw ("Locale file not found: {0}" -f $localeFile)
    }

    $localeObj = Get-Content -LiteralPath $localeFile -Raw -Encoding UTF8 | ConvertFrom-Json
    $rendered = $templateText
    foreach ($prop in $localeObj.PSObject.Properties) {
        $escaped = [System.Security.SecurityElement]::Escape([string]$prop.Value)
        $rendered = $rendered.Replace(("{{{{{0}}}}}" -f $prop.Name), $escaped)
    }

    $stageDir = Join-Path ([System.IO.Path]::GetTempPath()) ("GulOS-stage-{0}-{1}" -f $langLower, [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $stageDir -Force | Out-Null

    try {
        # Copy src contents into staging folder
        Get-ChildItem -LiteralPath $srcDir -Force | ForEach-Object {
            Copy-Item -LiteralPath $_.FullName -Destination $stageDir -Recurse -Force
        }

        # Remove template and write rendered playbook.conf (UTF-8 without BOM)
        $stageTemplate = Join-Path $stageDir 'playbook.conf.template'
        if (Test-Path -LiteralPath $stageTemplate) {
            Remove-Item -LiteralPath $stageTemplate -Force
        }
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllText((Join-Path $stageDir 'playbook.conf'), $rendered, $utf8NoBom)

        # Inject active build language so GulOS Toolkit opens in the matching locale
        $stageAssetsDir = Join-Path $stageDir 'Executables\GulOS-Assets'
        if (-not (Test-Path -LiteralPath $stageAssetsDir)) {
            New-Item -ItemType Directory -Path $stageAssetsDir -Force | Out-Null
        }
        [System.IO.File]::WriteAllText((Join-Path $stageAssetsDir 'lang.txt'), $langLower, $utf8NoBom)

        # Inject the version shown by the Toolkit and written to logs and reports
        [System.IO.File]::WriteAllText((Join-Path $stageDir 'Executables\GulOS-Toolkit\version.txt'), $Version, $utf8NoBom)

        $outName = "GulOS-Playbook-{0}-{1}.apbx" -f $Version, $langUpper
        $outPath = Join-Path $distDir $outName
        if (Test-Path -LiteralPath $outPath) {
            Remove-Item -LiteralPath $outPath -Force
        }

        Push-Location -LiteralPath $stageDir
        try {
            if ($null -ne $sevenZip) {
                if ($Unencrypted) {
                    & $sevenZip.Source a -tzip -mx=9 $outPath '*' | Out-Null
                } else {
                    # AME Wizard requires ZipCrypto (7z default for -tzip -p); do NOT use -mem=AES256
                    & $sevenZip.Source a -tzip "-p$Password" -mx=9 $outPath '*' | Out-Null
                }
                if ($LASTEXITCODE -ne 0) {
                    throw ("7z.exe failed for {0} with exit code {1}" -f $outName, $LASTEXITCODE)
                }
            } else {
                $tmpZip = Join-Path $distDir ("{0}.zip" -f $outName)
                Compress-Archive -Path (Join-Path $stageDir '*') -DestinationPath $tmpZip -Force
                Move-Item -LiteralPath $tmpZip -Destination $outPath -Force
            }
        } finally {
            Pop-Location
        }

        $info = Get-Item -LiteralPath $outPath
        $hash = (Get-FileHash -LiteralPath $outPath -Algorithm SHA256).Hash.ToLowerInvariant()
        $checksums.Add(("{0}  {1}" -f $hash, $outName)) | Out-Null
        Write-Host ("  [BUILT] {0} ({1} bytes)  SHA256: {2}" -f $outName, $info.Length, $hash) -ForegroundColor Green
    } finally {
        if (Test-Path -LiteralPath $stageDir) {
            Remove-Item -LiteralPath $stageDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

$sumsPath = Join-Path $distDir 'SHA256SUMS.txt'
$checksums -join "`r`n" | Set-Content -LiteralPath $sumsPath -Encoding ASCII
Write-Host ("  [SUMS]  {0}" -f $sumsPath) -ForegroundColor Green
exit 0
