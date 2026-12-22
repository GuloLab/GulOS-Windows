# GulOS FOR WINDOWS - 04 Optional Privacy Browser Installer (via winget)
# Safe In-Place: runs BEFORE Edge removal check; never fails fatally if offline or winget missing.
# Pure ASCII, Windows PowerShell 5.1.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Firefox', 'Brave', 'LibreWolf')]
    [string]$Browser
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-GulOSDirs
Repair-CurrentUserEnvironment
Write-GulOSLog -Level INFO -Component 'browsers' -Message ("Browser request: {0} (user={1})" -f $Browser, $env:USERNAME)

$wingetSpecs = @{
    'Firefox'   = @{ Id = 'Mozilla.Firefox';     Scope = 'machine' }
    'Brave'     = @{ Id = 'Brave.Brave';         Scope = 'machine' }
    'LibreWolf' = @{ Id = 'LibreWolf.LibreWolf'; Scope = 'user' }
}
$packageId = $wingetSpecs[$Browser].Id
$preferredScope = $wingetSpecs[$Browser].Scope

function Find-WingetExe {
    if (-not [string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
        $aliasPath = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\winget.exe'
        if (Test-Path -LiteralPath $aliasPath) { return $aliasPath }
    }
    $cmd = Get-Command -Name 'winget.exe' -ErrorAction SilentlyContinue
    if ($null -ne $cmd -and -not [string]::IsNullOrWhiteSpace($cmd.Source)) {
        return $cmd.Source
    }
    try {
        Add-AppxPackage -RegisterByFamilyName -MainPackage 'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe' -ErrorAction SilentlyContinue
        if (-not [string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
            $aliasPath = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\winget.exe'
            if (Test-Path -LiteralPath $aliasPath) { return $aliasPath }
        }
    } catch { }
    $appDirs = Get-ChildItem -Path "$env:ProgramFiles\WindowsApps" -Filter 'Microsoft.DesktopAppInstaller_*_x64__8wekyb3d8bbwe' -Directory -ErrorAction SilentlyContinue |
        Sort-Object -Property Name -Descending
    foreach ($d in $appDirs) {
        $candidate = Join-Path $d.FullName 'winget.exe'
        if (Test-Path -LiteralPath $candidate) { return $candidate }
    }
    return $null
}

$wingetExe = Find-WingetExe
if ([string]::IsNullOrWhiteSpace($wingetExe)) {
    Write-GulOSLog -Level WARN -Component 'browsers' -Message ("winget.exe not found (user={0}); skipping {1} install ({2})." -f $env:USERNAME, $Browser, $packageId)
    exit 0
}

$listOut = (& $wingetExe list --id $packageId --exact --source winget --accept-source-agreements --disable-interactivity 2>&1) -join ' | '
if ($LASTEXITCODE -eq 0 -and $listOut -match [regex]::Escape($packageId)) {
    Write-GulOSLog -Level INFO -Component 'browsers' -Message ("{0} ({1}) is already installed." -f $Browser, $packageId)
    exit 0
}

$attempts = @($preferredScope, 'default')
$lastCode = -1
$lastMsg = ''
for ($round = 1; $round -le 2; $round++) {
    foreach ($mode in $attempts) {
        try {
            $wArgs = @('install', '--id', $packageId, '--exact', '--source', 'winget', '--silent', '--accept-package-agreements', '--accept-source-agreements', '--disable-interactivity')
            if ($mode -ne 'default') { $wArgs += @('--scope', $mode) }
            $rawOut = @(& $wingetExe @wArgs 2>&1)
            $lastCode = $LASTEXITCODE
            $lastMsg = Format-WingetSnippet $rawOut
            if ($lastCode -eq 0) {
                Write-GulOSLog -Level OK -Component 'browsers' -Message ("Installed {0} ({1}) [{2} scope, user={3}]." -f $Browser, $packageId, $mode, $env:USERNAME)
                exit 0
            }
            if ($lastCode -eq -1978335189) {
                Write-GulOSLog -Level INFO -Component 'browsers' -Message ("{0} ({1}) is already installed / no applicable update." -f $Browser, $packageId)
                exit 0
            }
        } catch {
            $lastCode = -1
            $lastMsg = Format-WingetSnippet $_.Exception.Message
        }
    }
    if ($round -eq 1) {
        Write-GulOSLog -Level INFO -Component 'browsers' -Message ("Retrying {0} ({1}) in 5s (exit={2}: {3})" -f $Browser, $packageId, $lastCode, $lastMsg)
        if ($lastCode -eq -1978335217) {
            & $wingetExe source update --name winget --disable-interactivity 2>&1 | Out-Null
        }
        Start-Sleep -Seconds 5
    }
}

Write-GulOSLog -Level WARN -Component 'browsers' -Message ("winget install failed for {0} ({1}, user={2}, exit={3}): {4}" -f $Browser, $packageId, $env:USERNAME, $lastCode, $lastMsg)
exit 0
