# GulOS Lite - Build .apbx packages for EN and FR locales
# Uses 7z.exe with ZipCrypto (-tzip -pmalte) for AME Wizard compatibility.
# Version is read exclusively from <Version> in src\playbook.conf.template.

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
    throw '7z.exe is required to build encrypted AME Wizard .apbx archives.'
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
Write-Host ("  Building GulOS Lite Playbook v{0} (.apbx)" -f $Version) -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor Cyan

foreach ($lang in $Languages) {
    $langLower = $lang.ToLowerInvariant()
    $langUpper = $lang.ToUpperInvariant()
    $localeFile = Join-Path $localesDir ("{0}.json" -f $langLower)
    if (-not (Test-Path -LiteralPath $localeFile)) { throw ("Locale file not found: {0}" -f $localeFile) }

    $localeObj = Get-Content -LiteralPath $localeFile -Raw -Encoding UTF8 | ConvertFrom-Json
    $rendered = $templateText
    foreach ($prop in $localeObj.PSObject.Properties) {
        $escaped = [System.Security.SecurityElement]::Escape([string]$prop.Value)
        $rendered = $rendered.Replace(("{{{{{0}}}}}" -f $prop.Name), $escaped)
    }

    $stageDir = Join-Path ([IO.Path]::GetTempPath()) ("GulOS-Lite-stage-{0}-{1}" -f $langLower, [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $stageDir -Force | Out-Null
    try {
        Get-ChildItem -LiteralPath $srcDir -Force | ForEach-Object {
            Copy-Item -LiteralPath $_.FullName -Destination $stageDir -Recurse -Force
        }
        $stageTpl = Join-Path $stageDir 'playbook.conf.template'
        if (Test-Path -LiteralPath $stageTpl) { Remove-Item -LiteralPath $stageTpl -Force }

        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        [IO.File]::WriteAllText((Join-Path $stageDir 'playbook.conf'), $rendered, $utf8NoBom)

        $stageAssets = Join-Path $stageDir 'Executables\GulOS-Lite-Assets'
        if (-not (Test-Path -LiteralPath $stageAssets)) { New-Item -ItemType Directory -Path $stageAssets -Force | Out-Null }
        [IO.File]::WriteAllText((Join-Path $stageAssets 'lang.txt'), $langLower, $utf8NoBom)
        [IO.File]::WriteAllText((Join-Path $stageDir 'Executables\GulOS-Lite-Toolkit\version.txt'), $Version, $utf8NoBom)

        $outName = "GulOS-Lite-{0}-{1}.apbx" -f $Version, $langUpper
        $outPath = Join-Path $distDir $outName
        if (Test-Path -LiteralPath $outPath) { Remove-Item -LiteralPath $outPath -Force }

        Push-Location -LiteralPath $stageDir
        try {
            if ($null -ne $sevenZip) {
                if ($Unencrypted) {
                    & $sevenZip.Source a -tzip -mx=9 $outPath '*' | Out-Null
                } else {
                    & $sevenZip.Source a -tzip "-p$Password" -mx=9 $outPath '*' | Out-Null
                }
                if ($LASTEXITCODE -ne 0) { throw ("7z.exe failed for {0} (exit {1})" -f $outName, $LASTEXITCODE) }
            }
        } finally { Pop-Location }

        $info = Get-Item -LiteralPath $outPath
        $hash = (Get-FileHash -LiteralPath $outPath -Algorithm SHA256).Hash.ToLowerInvariant()
        $checksums.Add(("{0}  {1}" -f $hash, $outName)) | Out-Null
        Write-Host ("  [BUILT] {0} ({1} bytes)  SHA256: {2}" -f $outName, $info.Length, $hash) -ForegroundColor Green
    } finally {
        if (Test-Path -LiteralPath $stageDir) { Remove-Item -LiteralPath $stageDir -Recurse -Force -ErrorAction SilentlyContinue }
    }
}

$sumsPath = Join-Path $distDir 'SHA256SUMS.txt'
$checksums -join "`r`n" | Set-Content -LiteralPath $sumsPath -Encoding ASCII
Write-Host ("  [SUMS]  {0}" -f $sumsPath) -ForegroundColor Green
exit 0
