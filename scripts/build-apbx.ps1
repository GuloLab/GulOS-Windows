# GulOS OSINT - Build EN & FR .apbx archives (ZipCrypto -tzip -pmalte)

param(
    [string[]]$Languages = @('en', 'fr'),
    [string]$Version = '0.2.0',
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
    if ($LASTEXITCODE -ne 0) { exit 1 }
}

$sevenZip = Get-Command -Name '7z.exe' -ErrorAction SilentlyContinue
if ($null -eq $sevenZip -and -not $Unencrypted) {
    throw '7z.exe is required to build encrypted AME Wizard .apbx archives.'
}

if (-not (Test-Path -LiteralPath $distDir)) { New-Item -ItemType Directory -Path $distDir -Force | Out-Null }
$templateText = Get-Content -LiteralPath (Join-Path $srcDir 'playbook.conf.template') -Raw -Encoding UTF8
$checksums = New-Object System.Collections.Generic.List[string]
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

Write-Host ''
Write-Host ("Building GulOS OSINT v{0} (.apbx)..." -f $Version) -ForegroundColor Cyan

foreach ($lang in $Languages) {
    $ll = $lang.ToLowerInvariant()
    $lu = $lang.ToUpperInvariant()
    $locObj = Get-Content -LiteralPath (Join-Path $localesDir ("{0}.json" -f $ll)) -Raw -Encoding UTF8 | ConvertFrom-Json
    $rendered = $templateText
    foreach ($prop in $locObj.PSObject.Properties) {
        $rendered = $rendered.Replace(("{{{{{0}}}}}" -f $prop.Name), [System.Security.SecurityElement]::Escape([string]$prop.Value))
    }

    $stage = Join-Path ([System.IO.Path]::GetTempPath()) ("GulOS-OSINT-stage-{0}-{1}" -f $ll, [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $stage -Force | Out-Null
    try {
        Get-ChildItem -LiteralPath $srcDir -Force | ForEach-Object {
            Copy-Item -LiteralPath $_.FullName -Destination $stage -Recurse -Force
        }
        Remove-Item -LiteralPath (Join-Path $stage 'playbook.conf.template') -Force
        [System.IO.File]::WriteAllText((Join-Path $stage 'playbook.conf'), $rendered, $utf8NoBom)
        [System.IO.File]::WriteAllText((Join-Path $stage 'Executables\GulOS-OSINT-Assets\lang.txt'), $ll, $utf8NoBom)

        $outName = "GulOS-OSINT-{0}-{1}.apbx" -f $Version, $lu
        $outPath = Join-Path $distDir $outName
        if (Test-Path -LiteralPath $outPath) { Remove-Item -LiteralPath $outPath -Force }

        Push-Location -LiteralPath $stage
        try {
            if ($Unencrypted) { & $sevenZip.Source a -tzip -mx=9 $outPath '*' | Out-Null }
            else { & $sevenZip.Source a -tzip "-p$Password" -mx=9 $outPath '*' | Out-Null }
            if ($LASTEXITCODE -ne 0) { throw ("7z failed for {0}" -f $outName) }
        } finally { Pop-Location }

        $hash = (Get-FileHash -LiteralPath $outPath -Algorithm SHA256).Hash.ToLowerInvariant()
        $size = (Get-Item -LiteralPath $outPath).Length
        $checksums.Add(("{0}  {1}" -f $hash, $outName)) | Out-Null
        Write-Host ("  [BUILT] {0} ({1} bytes)  SHA256: {2}" -f $outName, $size, $hash) -ForegroundColor Green
    } finally {
        if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue }
    }
}

$sums = Join-Path $distDir 'SHA256SUMS.txt'
$checksums -join "`r`n" | Set-Content -LiteralPath $sums -Encoding ASCII
Write-Host ("  [SUMS]  {0}" -f $sums) -ForegroundColor Green
exit 0
