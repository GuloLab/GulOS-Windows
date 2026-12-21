# GulOS FOR WINDOWS - 04 Optional Privacy Browser Installer (via winget)
# Safe In-Place: runs BEFORE Edge removal check; never fails fatally if offline or winget missing.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Firefox', 'Brave', 'LibreWolf')]
    [string]$Browser
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-GulOSDirs

$wingetSpecs = @{
    'Firefox'   = @{ Id = 'Mozilla.Firefox';     Scope = 'machine' }
    'Brave'     = @{ Id = 'Brave.Brave';         Scope = 'machine' }
    'LibreWolf' = @{ Id = 'LibreWolf.LibreWolf'; Scope = 'user' }
}
$packageId = $wingetSpecs[$Browser].Id
$preferredScope = $wingetSpecs[$Browser].Scope

function Find-WingetExe {
    $cmd = Get-Command -Name 'winget.exe' -ErrorAction SilentlyContinue
    if ($null -ne $cmd -and -not [string]::IsNullOrWhiteSpace($cmd.Source)) {
        return $cmd.Source
    }
    $appDirs = Get-ChildItem -Path "$env:ProgramFiles\WindowsApps" -Filter 'Microsoft.DesktopAppInstaller_*_x64__8wekyb3d8bbwe' -Directory -ErrorAction SilentlyContinue |
        Sort-Object -Property Name -Descending
    foreach ($d in $appDirs) {
        $candidate = Join-Path $d.FullName 'winget.exe'
        if (Test-Path -LiteralPath $candidate) {
            return $candidate
        }
    }
    return $null
}

$wingetExe = Find-WingetExe
if ([string]::IsNullOrWhiteSpace($wingetExe)) {
    Write-GulOSLog -Level WARN -Component 'browsers' -Message ("winget.exe not found; skipping {0} install ({1})." -f $Browser, $packageId)
    exit 0
}

Write-GulOSLog -Component 'browsers' -Message ("Installing {0} ({1}, scope={2}) via winget..." -f $Browser, $packageId, $preferredScope)

# Idempotency check: skip if already installed
$listOut = (& $wingetExe list --id $packageId --exact --accept-source-agreements 2>&1) -join "`n"
if ($LASTEXITCODE -eq 0 -and $listOut -match [regex]::Escape($packageId)) {
    Write-GulOSLog -Level INFO -Component 'browsers' -Message ("{0} ({1}) is already installed." -f $Browser, $packageId)
    exit 0
}

try {
    $installArgs = @('install', '--id', $packageId, '--exact', '--silent', '--accept-package-agreements', '--accept-source-agreements', '--scope', $preferredScope)
    & $wingetExe @installArgs 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0) {
        Write-GulOSLog -Level OK -Component 'browsers' -Message ("Installed {0} ({1}) [{2} scope]." -f $Browser, $packageId, $preferredScope)
        exit 0
    }

    # Single fallback without explicit --scope
    & $wingetExe install --id $packageId --exact --silent --accept-package-agreements --accept-source-agreements 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0) {
        Write-GulOSLog -Level OK -Component 'browsers' -Message ("Installed {0} ({1}) [default scope]." -f $Browser, $packageId)
    } else {
        Write-GulOSLog -Level WARN -Component 'browsers' -Message ("winget install for {0} ({1}) exited with code {2}. Offline or store unavailable." -f $Browser, $packageId, $LASTEXITCODE)
    }
} catch {
    Write-GulOSLog -Level WARN -Component 'browsers' -Message ("Failed to install {0}: {1}" -f $Browser, $_.Exception.Message)
}

exit 0
