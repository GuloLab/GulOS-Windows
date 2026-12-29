# GulOS OSINT Toolkit - Isolated Python OSINT Virtual Environment Manager
# Keeps all OSINT Python tools inside C:\OSINT-Tools\venv without polluting global Python.

param(
    [ValidateSet('', 'Status', 'Setup', 'InstallCore', 'InstallPackages', 'OpenShell')][string]$Action = '',
    [string[]]$PackageNames = @(),
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'
$toolsRoot = 'C:\OSINT-Tools'
$venvDir = Join-Path $toolsRoot 'venv'
$venvPython = Join-Path $venvDir 'Scripts\python.exe'
$venvPip = Join-Path $venvDir 'Scripts\pip.exe'

$pyCmd = Get-Command -Name 'python.exe' -ErrorAction SilentlyContinue
if ($null -eq $pyCmd) { $pyCmd = Get-Command -Name 'py.exe' -ErrorAction SilentlyContinue }

if ($Action -eq 'Status') {
    Write-Output ("Python found: {0}" -f $(if ($null -ne $pyCmd) { $pyCmd.Source } else { 'NO' }))
    Write-Output ("Venv path   : {0}" -f $venvDir)
    Write-Output ("Venv status : {0}" -f $(if (Test-Path -LiteralPath $venvPython) { 'READY' } else { 'NOT CREATED' }))
    exit 0
}

if ($null -eq $pyCmd) {
    Write-Output 'Python 3 is not installed. Install Python 3.12 via Packages first (Python.Python.3.12).'
    if (-not $NoPrompt) { Read-Host 'Press Enter to continue' | Out-Null }
    exit 0
}

function Initialize-OsintVenv {
    if (-not (Test-Path -LiteralPath $toolsRoot)) { New-Item -ItemType Directory -Path $toolsRoot -Force | Out-Null }
    if (-not (Test-Path -LiteralPath $venvPython)) {
        Write-Host ("Creating isolated venv at {0}..." -f $venvDir) -ForegroundColor Cyan
        & $pyCmd.Source -m venv $venvDir
    }
    if (Test-Path -LiteralPath $venvPython) {
        & $venvPython -m pip install --upgrade pip
        Write-Host 'Isolated OSINT Python venv is ready.' -ForegroundColor Green
    }
}

$packages = @(
    @{ Key = '2'; Name = 'sherlock-project'; Desc = 'Username enumeration across public sites' },
    @{ Key = '3'; Name = 'maigret';          Desc = 'Extended public username OSINT' },
    @{ Key = '4'; Name = 'holehe';           Desc = 'Public email account check' },
    @{ Key = '5'; Name = 'oletools';         Desc = 'Office document metadata/macro inspection' },
    @{ Key = '6'; Name = 'dnspython';        Desc = 'DNS query library' },
    @{ Key = '7'; Name = 'python-whois';     Desc = 'Domain WHOIS queries' },
    @{ Key = '8'; Name = 'exifread';         Desc = 'Read EXIF metadata in Python' }
)

if ($Action -eq 'Setup') {
    Initialize-OsintVenv
    exit 0
}
if ($Action -eq 'InstallCore') {
    if (-not (Test-Path -LiteralPath $venvPip)) { Initialize-OsintVenv }
    foreach ($pkgName in @('dnspython', 'python-whois', 'exifread', 'oletools')) {
        Write-Output ("Installing {0}..." -f $pkgName)
        & $venvPip install --upgrade $pkgName
    }
    Write-Output 'Core OSINT Python packages installed.'
    exit 0
}
if ($Action -eq 'InstallPackages') {
    $allowed = @($packages | ForEach-Object { [string]$_.Name })
    $expanded = @()
    foreach ($raw in $PackageNames) {
        foreach ($tok in ($raw -split ',')) {
            $t = $tok.Trim()
            if (-not [string]::IsNullOrWhiteSpace($t)) { $expanded += $t }
        }
    }
    if ($expanded.Count -eq 0) { Write-Output 'No package selected.'; exit 0 }
    if (-not (Test-Path -LiteralPath $venvPip)) { Initialize-OsintVenv }
    foreach ($pk in $expanded) {
        if ($allowed -contains $pk) {
            Write-Output ("Installing {0}..." -f $pk)
            & $venvPip install --upgrade $pk
        } else {
            Write-Output ("Skipped unknown package: {0}" -f $pk)
        }
    }
    Write-Output 'Selected Python packages finished.'
    exit 0
}
if ($Action -eq 'OpenShell') {
    if (-not (Test-Path -LiteralPath $venvPython)) { Initialize-OsintVenv }
    $activate = Join-Path $venvDir 'Scripts\Activate.ps1'
    if (Test-Path -LiteralPath $activate) {
        Start-Process powershell.exe -ArgumentList ('-NoExit -NoProfile -ExecutionPolicy Bypass -Command "& ''{0}''"' -f $activate)
        Write-Output 'Opened PowerShell inside OSINT venv.'
    } else {
        Write-Output 'Activate.ps1 not found.'
    }
    exit 0
}

while ($true) {
    Write-Host ''
    Write-Host '--- Isolated OSINT Python Venv (C:\OSINT-Tools\venv) ---' -ForegroundColor Cyan
    Write-Host ("Venv status: {0}" -f $(if (Test-Path -LiteralPath $venvPython) { 'READY' } else { 'NOT CREATED' }))
    Write-Host '  1. Create / upgrade isolated venv'
    foreach ($pk in $packages) {
        Write-Host ("  {0}. Install {1,-18} ({2})" -f $pk.Key, $pk.Name, $pk.Desc)
    }
    Write-Host '  9. Open PowerShell inside venv'
    Write-Host '  0. Back'
    $c = Read-Host 'Select'

    if ($c -eq '0') { return }
    if ($c -eq '1') { Initialize-OsintVenv; continue }
    if ($c -eq '9') {
        if (-not (Test-Path -LiteralPath $venvPython)) { Initialize-OsintVenv }
        $activate = Join-Path $venvDir 'Scripts\Activate.ps1'
        if (Test-Path -LiteralPath $activate) {
            Start-Process powershell.exe -ArgumentList ('-NoExit -NoProfile -ExecutionPolicy Bypass -Command "& ''{0}''"' -f $activate)
        }
        continue
    }
    $chosen = $packages | Where-Object { $_.Key -eq $c } | Select-Object -First 1
    if ($null -ne $chosen) {
        if (-not (Test-Path -LiteralPath $venvPip)) { Initialize-OsintVenv }
        Write-Host ("Installing {0} into isolated venv..." -f $chosen.Name) -ForegroundColor Cyan
        & $venvPip install --upgrade $chosen.Name
    }
}
