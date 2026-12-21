# GulOS FOR WINDOWS - 04 Optional Gaming Runtimes & Essential Apps (via winget)
# Official verified winget IDs only. Safe In-Place: idempotent and never fails fatally offline.
# Pure ASCII, Windows PowerShell 5.1.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('GamingRuntimes', 'NanaZip', 'PowerToys', 'EarTrumpet', 'VLC', 'KeePassXC', 'NotepadPP', 'ShareX')]
    [string]$Package
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-GulOSDirs

$catalog = @{
    'GamingRuntimes' = @(
        @{ Id = 'Microsoft.VCRedist.2015+.x64'; Name = 'VC++ 2015-2022 x64'; Scope = 'machine' },
        @{ Id = 'Microsoft.VCRedist.2015+.x86'; Name = 'VC++ 2015-2022 x86'; Scope = 'machine' },
        @{ Id = 'Microsoft.DirectX';            Name = 'DirectX Runtime';    Scope = 'machine' }
    )
    'NanaZip'    = @(@{ Id = 'M2Team.NanaZip';              Name = 'NanaZip';        Scope = 'user' })
    'PowerToys'  = @(@{ Id = 'Microsoft.PowerToys';         Name = 'PowerToys';      Scope = 'machine' })
    'EarTrumpet' = @(@{ Id = 'File-New-Project.EarTrumpet'; Name = 'EarTrumpet';     Scope = 'user' })
    'VLC'        = @(@{ Id = 'VideoLAN.VLC';                Name = 'VLC';            Scope = 'machine' })
    'KeePassXC'  = @(@{ Id = 'KeePassXCTeam.KeePassXC';     Name = 'KeePassXC';      Scope = 'machine' })
    'NotepadPP'  = @(@{ Id = 'Notepad++.Notepad++';         Name = 'Notepad++';      Scope = 'machine' })
    'ShareX'     = @(@{ Id = 'ShareX.ShareX';               Name = 'ShareX';         Scope = 'machine' })
}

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
    Write-GulOSLog -Level WARN -Component 'apps' -Message ("winget.exe not found; skipping {0}." -f $Package)
    exit 0
}

foreach ($entry in $catalog[$Package]) {
    $id = $entry.Id
    $name = $entry.Name
    $scope = $entry.Scope

    $listOut = (& $wingetExe list --id $id --exact --accept-source-agreements 2>&1) -join "`n"
    if ($LASTEXITCODE -eq 0 -and $listOut -match [regex]::Escape($id)) {
        Write-GulOSLog -Level INFO -Component 'apps' -Message ("{0} ({1}) is already installed." -f $name, $id)
        continue
    }

    Write-GulOSLog -Component 'apps' -Message ("Installing {0} ({1}, scope={2}) via winget..." -f $name, $id, $scope)
    try {
        & $wingetExe install --id $id --exact --silent --accept-package-agreements --accept-source-agreements --scope $scope 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) {
            Write-GulOSLog -Level OK -Component 'apps' -Message ("Installed {0} ({1}) [{2} scope]." -f $name, $id, $scope)
            continue
        }
        & $wingetExe install --id $id --exact --silent --accept-package-agreements --accept-source-agreements 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) {
            Write-GulOSLog -Level OK -Component 'apps' -Message ("Installed {0} ({1}) [default scope]." -f $name, $id)
        } else {
            Write-GulOSLog -Level WARN -Component 'apps' -Message ("winget install for {0} ({1}) exited with code {2}." -f $name, $id, $LASTEXITCODE)
        }
    } catch {
        Write-GulOSLog -Level WARN -Component 'apps' -Message ("Failed to install {0}: {1}" -f $name, $_.Exception.Message)
    }
}

exit 0
