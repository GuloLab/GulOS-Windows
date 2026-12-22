# GulOS FOR WINDOWS - 04 Optional Gaming Runtimes & Essential Apps
# Official verified winget IDs + GuloLab/CROW GitHub release (SHA-256 verified).
# Safe In-Place: idempotent and never fails fatally offline.
# Pure ASCII, Windows PowerShell 5.1.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('GamingRuntimes', 'NanaZip', 'PowerToys', 'EarTrumpet', 'VLC', 'KeePassXC', 'NotepadPP', 'CROW')]
    [string]$Package
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-GulOSDirs
Repair-CurrentUserEnvironment
Write-GulOSLog -Level INFO -Component 'apps' -Message ("Package request: {0} (user={1})" -f $Package, $env:USERNAME)

function Install-CrowFromGitHub {
    param([switch]$AllowUpgrade)

    $crowExe = Join-Path $env:ProgramFiles 'CROW\Crow.exe'
    if (-not $AllowUpgrade -and (Test-Path -LiteralPath $crowExe)) {
        Write-GulOSLog -Level INFO -Component 'apps' -Message 'CROW (GuloLab/CROW) is already installed.'
        return
    }

    $tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("GulOS-CROW-{0}" -f [guid]::NewGuid().ToString('N'))
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $headers = @{ 'User-Agent' = 'GulOS-Playbook/0.2.0'; 'Accept' = 'application/vnd.github+json' }
        $release = $null
        for ($r = 1; $r -le 2; $r++) {
            try {
                $release = Invoke-RestMethod -Uri 'https://api.github.com/repos/GuloLab/CROW/releases/latest' -Headers $headers -TimeoutSec 20 -ErrorAction Stop
                break
            } catch {
                if ($r -eq 2) { throw }
                Start-Sleep -Seconds 5
            }
        }

        $exeAsset = @($release.assets | Where-Object { $_.name -match '^CROW-[0-9A-Za-z.\-]+\.exe$' }) | Select-Object -First 1
        $sumAsset = @($release.assets | Where-Object { $_.name -eq 'SHA256SUMS.txt' }) | Select-Object -First 1
        if ($null -eq $exeAsset -or $null -eq $sumAsset) {
            Write-GulOSLog -Level WARN -Component 'apps' -Message 'CROW latest release missing installer .exe or SHA256SUMS.txt; skipping.'
            return
        }

        $allowedPrefix = 'https://github.com/GuloLab/CROW/releases/download/'
        $exeUrl = [string]$exeAsset.browser_download_url
        $sumUrl = [string]$sumAsset.browser_download_url
        if (-not $exeUrl.StartsWith($allowedPrefix, [System.StringComparison]::OrdinalIgnoreCase) -or
            -not $sumUrl.StartsWith($allowedPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
            Write-GulOSLog -Level WARN -Component 'apps' -Message 'CROW release URL failed origin check; aborting.'
            return
        }

        New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
        $sumPath = Join-Path $tmpDir 'SHA256SUMS.txt'
        $exePath = Join-Path $tmpDir ([string]$exeAsset.name)

        Write-GulOSLog -Component 'apps' -Message ("Downloading CROW {0} ({1}) from GuloLab/CROW..." -f $release.tag_name, $exeAsset.name)
        for ($r = 1; $r -le 2; $r++) {
            try {
                Invoke-WebRequest -Uri $sumUrl -OutFile $sumPath -UseBasicParsing -TimeoutSec 20 -ErrorAction Stop
                Invoke-WebRequest -Uri $exeUrl -OutFile $exePath -UseBasicParsing -TimeoutSec 180 -ErrorAction Stop
                break
            } catch {
                if ($r -eq 2) { throw }
                Start-Sleep -Seconds 5
            }
        }

        $expectedHash = ''
        $targetName = [string]$exeAsset.name
        foreach ($line in (Get-Content -LiteralPath $sumPath -Encoding ASCII)) {
            if ($line -match '^\s*([0-9A-Fa-f]{64})\s+\*?(\S+)\s*$' -and $Matches[2] -eq $targetName) {
                $expectedHash = $Matches[1].ToLowerInvariant()
                break
            }
        }
        if ([string]::IsNullOrWhiteSpace($expectedHash)) {
            Write-GulOSLog -Level WARN -Component 'apps' -Message ("No SHA-256 entry found for {0} in SHA256SUMS.txt; refusing to execute." -f $targetName)
            return
        }

        $actualHash = (Get-FileHash -LiteralPath $exePath -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
        if ($actualHash -ne $expectedHash) {
            Write-GulOSLog -Level WARN -Component 'apps' -Message ("SHA-256 mismatch for {0} (expected {1}, got {2}); refusing to execute." -f $targetName, $expectedHash, $actualHash)
            return
        }

        Write-GulOSLog -Component 'apps' -Message ("SHA-256 verified for {0}. Installing silently..." -f $targetName)
        $proc = Start-Process -FilePath $exePath -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-' -Wait -PassThru -WindowStyle Hidden -ErrorAction Stop
        if ($proc.ExitCode -eq 0) {
            Write-GulOSLog -Level OK -Component 'apps' -Message ("Installed CROW {0} from GuloLab/CROW." -f $release.tag_name)
        } else {
            Write-GulOSLog -Level WARN -Component 'apps' -Message ("CROW installer exited with code {0}." -f $proc.ExitCode)
        }
    } catch {
        Write-GulOSLog -Level WARN -Component 'apps' -Message ("Failed to install CROW from GitHub: {0}" -f $_.Exception.Message)
    } finally {
        if (Test-Path -LiteralPath $tmpDir) {
            Remove-Item -LiteralPath $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

if ($Package -eq 'CROW') {
    Install-CrowFromGitHub
    exit 0
}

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
}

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
    Write-GulOSLog -Level WARN -Component 'apps' -Message ("winget.exe not found (user={0}); skipping {1}." -f $env:USERNAME, $Package)
    exit 0
}

foreach ($entry in $catalog[$Package]) {
    $id = $entry.Id
    $name = $entry.Name
    $scope = $entry.Scope

    $listOut = (& $wingetExe list --id $id --exact --source winget --accept-source-agreements --disable-interactivity 2>&1) -join ' | '
    if ($LASTEXITCODE -eq 0 -and $listOut -match [regex]::Escape($id)) {
        Write-GulOSLog -Level INFO -Component 'apps' -Message ("{0} ({1}) is already installed." -f $name, $id)
        continue
    }

    $attempts = @($scope, 'default')
    $installed = $false
    $lastCode = -1
    $lastMsg = ''
    for ($round = 1; $round -le 2 -and -not $installed; $round++) {
        foreach ($mode in $attempts) {
            try {
                $wArgs = @('install', '--id', $id, '--exact', '--source', 'winget', '--silent', '--accept-package-agreements', '--accept-source-agreements', '--disable-interactivity')
                if ($mode -ne 'default') { $wArgs += @('--scope', $mode) }
                $rawOut = @(& $wingetExe @wArgs 2>&1)
                $lastCode = $LASTEXITCODE
                $lastMsg = Format-WingetSnippet $rawOut
                if ($lastCode -eq 0) {
                    Write-GulOSLog -Level OK -Component 'apps' -Message ("Installed {0} ({1}) [{2} scope, user={3}]." -f $name, $id, $mode, $env:USERNAME)
                    $installed = $true
                    break
                }
                if ($lastCode -eq -1978335189) {
                    Write-GulOSLog -Level INFO -Component 'apps' -Message ("{0} ({1}) is already installed / no applicable update." -f $name, $id)
                    $installed = $true
                    break
                }
            } catch {
                $lastCode = -1
                $lastMsg = Format-WingetSnippet $_.Exception.Message
            }
        }
        if (-not $installed -and $round -eq 1) {
            Write-GulOSLog -Level INFO -Component 'apps' -Message ("Retrying {0} ({1}) in 5s (exit={2}: {3})" -f $name, $id, $lastCode, $lastMsg)
            if ($lastCode -eq -1978335217) {
                & $wingetExe source update --name winget --disable-interactivity 2>&1 | Out-Null
            }
            Start-Sleep -Seconds 5
        }
    }
    if (-not $installed) {
        Write-GulOSLog -Level WARN -Component 'apps' -Message ("winget install failed for {0} ({1}, user={2}, exit={3}): {4}" -f $name, $id, $env:USERNAME, $lastCode, $lastMsg)
    }
}

exit 0
