# GulOS FOR WINDOWS - Local AME Wizard / AME Beta Launcher (PowerShell 5.1)
# Pure ASCII. Never downloads or bundles third-party proprietary binaries.

param(
    [switch]$BuildIfMissing,
    [switch]$CheckOnly,
    [switch]$NoOpenDist
)

$ErrorActionPreference = 'Stop'
$scriptsDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
$repoRoot = Split-Path -Path $scriptsDir -Parent
$toolsRoot = Join-Path $repoRoot 'tools'
$toolsDir = Join-Path $toolsRoot 'AME-Wizard'
$distDir = Join-Path $repoRoot 'dist'
$apbxPattern = 'GulOS-Playbook-*.apbx'
$officialUrl = 'https://ameliorated.io/'

function Find-MatchingExe {
    param(
        [string]$Directory,
        [string[]]$Patterns,
        [switch]$Recurse
    )
    if (-not (Test-Path -LiteralPath $Directory)) {
        return $null
    }
    $found = New-Object System.Collections.Generic.List[System.IO.FileInfo]
    foreach ($pat in $Patterns) {
        if ($Recurse) {
            $items = Get-ChildItem -LiteralPath $Directory -Filter $pat -File -Recurse -ErrorAction SilentlyContinue
        } else {
            $items = Get-ChildItem -LiteralPath $Directory -Filter $pat -File -ErrorAction SilentlyContinue
        }
        foreach ($item in $items) {
            $found.Add($item) | Out-Null
        }
    }
    if ($found.Count -eq 0) {
        return $null
    }
    return ($found | Sort-Object -Property LastWriteTime -Descending | Select-Object -First 1)
}

function Find-AmeWizardBinary {
    $primaryPatterns = @('AME*Wizard*.exe', 'AME*Beta*.exe', '*AME*.exe')
    $downloadsPatterns = @('AME*Wizard*.exe', 'AME*Beta*.exe')

    # 1. tools\AME-Wizard (recursive)
    $hit = Find-MatchingExe -Directory $toolsDir -Patterns $primaryPatterns -Recurse
    if ($null -ne $hit) {
        return [pscustomobject]@{ File = $hit; Source = 'tools\AME-Wizard' }
    }

    # 2. tools\ (top-level)
    $hit = Find-MatchingExe -Directory $toolsRoot -Patterns $primaryPatterns
    if ($null -ne $hit) {
        return [pscustomobject]@{ File = $hit; Source = 'tools' }
    }

    # 2b. monorepo shared tools\AME-Wizard (parent directory)
    $sharedToolsDir = Join-Path (Split-Path -Path $repoRoot -Parent) 'tools\AME-Wizard'
    $hit = Find-MatchingExe -Directory $sharedToolsDir -Patterns $primaryPatterns -Recurse
    if ($null -ne $hit) {
        return [pscustomobject]@{ File = $hit; Source = '..\tools\AME-Wizard' }
    }

    # 3. %USERPROFILE%\Downloads (top-level + 1 level inside *AME* folders)
    $downloadsDir = Join-Path $env:USERPROFILE 'Downloads'
    if (Test-Path -LiteralPath $downloadsDir) {
        $hit = Find-MatchingExe -Directory $downloadsDir -Patterns $downloadsPatterns
        if ($null -ne $hit) {
            return [pscustomobject]@{ File = $hit; Source = 'Downloads' }
        }
        $ameSubDirs = Get-ChildItem -LiteralPath $downloadsDir -Directory -Filter '*AME*' -ErrorAction SilentlyContinue
        $subCandidates = New-Object System.Collections.Generic.List[System.IO.FileInfo]
        foreach ($sub in $ameSubDirs) {
            $subHit = Find-MatchingExe -Directory $sub.FullName -Patterns $downloadsPatterns
            if ($null -ne $subHit) {
                $subCandidates.Add($subHit) | Out-Null
            }
        }
        if ($subCandidates.Count -gt 0) {
            $best = $subCandidates | Sort-Object -Property LastWriteTime -Descending | Select-Object -First 1
            return [pscustomobject]@{ File = $best; Source = 'Downloads' }
        }
    }

    return $null
}

function Find-AmeWizardZip {
    $zipPatterns = @('AME*Wizard*.zip', 'AME*Beta*.zip')
    $searchDirs = @($toolsDir, (Join-Path $env:USERPROFILE 'Downloads'))
    $found = New-Object System.Collections.Generic.List[System.IO.FileInfo]
    foreach ($dir in $searchDirs) {
        if (-not (Test-Path -LiteralPath $dir)) {
            continue
        }
        foreach ($pat in $zipPatterns) {
            $items = Get-ChildItem -LiteralPath $dir -Filter $pat -File -ErrorAction SilentlyContinue
            foreach ($item in $items) {
                $found.Add($item) | Out-Null
            }
        }
    }
    if ($found.Count -eq 0) {
        return $null
    }
    return ($found | Sort-Object -Property LastWriteTime -Descending | Select-Object -First 1)
}

function Get-ApbxFiles {
    if (-not (Test-Path -LiteralPath $distDir)) {
        return @()
    }
    return @(Get-ChildItem -LiteralPath $distDir -Filter $apbxPattern -File -ErrorAction SilentlyContinue | Sort-Object -Property Name)
}

$wizardInfo = Find-AmeWizardBinary
$zipHint = $null
if ($null -eq $wizardInfo) {
    $zipHint = Find-AmeWizardZip
}
$apbxFiles = Get-ApbxFiles

Write-Host '============================================================' -ForegroundColor Cyan
Write-Host '  GulOS FOR WINDOWS - AME Wizard / AME Beta Launcher' -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor Cyan

if ($CheckOnly) {
    Write-Host ("  Target folder : {0}" -f $toolsDir)
    if ($null -ne $wizardInfo) {
        Write-Host ("  Wizard binary : FOUND ({0}) -> {1}" -f $wizardInfo.Source, $wizardInfo.File.FullName) -ForegroundColor Green
    } else {
        Write-Host '  Wizard binary : NOT FOUND' -ForegroundColor Yellow
        if ($null -ne $zipHint) {
            Write-Host ("  Zip archive   : FOUND -> {0} (extract it into tools\AME-Wizard\)" -f $zipHint.FullName) -ForegroundColor Yellow
        }
        Write-Host ("  Official URL  : {0}" -f $officialUrl)
    }
    if ($apbxFiles.Count -gt 0) {
        $names = ($apbxFiles | ForEach-Object { $_.Name }) -join ', '
        Write-Host ("  APBX packages : {0} found ({1})" -f $apbxFiles.Count, $names) -ForegroundColor Green
    } else {
        Write-Host ("  APBX packages : 0 found in {0}" -f $distDir) -ForegroundColor Yellow
    }
    exit 0
}

# Ensure .apbx packages exist in dist\
if ($apbxFiles.Count -eq 0) {
    Write-Host ("No {0} packages found in {1}." -f $apbxPattern, $distDir) -ForegroundColor Yellow
    $shouldBuild = $false
    if ($BuildIfMissing) {
        $shouldBuild = $true
    } else {
        $answer = Read-Host 'Build .apbx packages now? [Y/n]'
        if ([string]::IsNullOrWhiteSpace($answer) -or $answer.Trim().ToLowerInvariant() -ne 'n') {
            $shouldBuild = $true
        }
    }
    if ($shouldBuild) {
        & (Join-Path $scriptsDir 'build-apbx.ps1')
        if ($LASTEXITCODE -ne 0) {
            exit $LASTEXITCODE
        }
        $apbxFiles = Get-ApbxFiles
    }
}

# If Wizard executable is not found, guide the user cleanly
if ($null -eq $wizardInfo) {
    Write-Host ''
    Write-Host 'AME Wizard / AME Beta executable was not found.' -ForegroundColor Yellow
    Write-Host 'It is not bundled in this Git repository because Ameliorated prohibits'
    Write-Host 'third-party redistribution of the proprietary GUI binary (GPL-3.0 / SECURITY.md).'
    Write-Host ''
    Write-Host ("Place the extracted executable inside: {0}" -f $toolsDir) -ForegroundColor Cyan
    Write-Host 'Everything inside tools\AME-Wizard\ (except README.txt) is ignored by Git.'
    if ($null -ne $zipHint) {
        Write-Host ''
        Write-Host ("Detected archive: {0}" -f $zipHint.FullName) -ForegroundColor Green
        Write-Host ("Extract it into:  {0}" -f $toolsDir)
    }
    Write-Host ''
    $openAnswer = Read-Host ("Open {0} in your browser now? [Y/n]" -f $officialUrl)
    if ([string]::IsNullOrWhiteSpace($openAnswer) -or $openAnswer.Trim().ToLowerInvariant() -ne 'n') {
        Start-Process -FilePath $officialUrl
    }
    exit 0
}

# Wizard found: display path & SHA-256 for transparency
$wizardFile = $wizardInfo.File
$hash = (Get-FileHash -LiteralPath $wizardFile.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
Write-Host ("  Wizard binary : {0}" -f $wizardFile.FullName) -ForegroundColor Green
Write-Host ("  SHA-256       : {0}" -f $hash)
if ($wizardInfo.Source -eq 'Downloads') {
    Write-Host ("  Tip           : You can move it into {0} to keep it inside the project (gitignored)." -f $toolsDir) -ForegroundColor DarkGray
}
if ($apbxFiles.Count -gt 0) {
    $names = ($apbxFiles | ForEach-Object { $_.Name }) -join ', '
    Write-Host ("  APBX ready    : {0}" -f $names) -ForegroundColor Green
}

if (-not $NoOpenDist -and (Test-Path -LiteralPath $distDir)) {
    Write-Host ("  Opening dist  : {0}" -f $distDir)
    Start-Process -FilePath 'explorer.exe' -ArgumentList $distDir
}

Write-Host '  Launching AME Wizard...' -ForegroundColor Cyan
Start-Process -FilePath $wizardFile.FullName -WorkingDirectory $wizardFile.DirectoryName
exit 0
