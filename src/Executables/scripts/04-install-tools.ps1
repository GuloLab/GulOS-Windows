# GulOS OSINT - 04 Install Optional OSINT Browsers & Tools
# Official verified winget IDs + GuloLab/CROW GitHub release (SHA-256 verified).
# Gracefully skips when offline or winget unavailable. Pure ASCII, PowerShell 5.1.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet(
        'MullvadBrowser', 'TorBrowser', 'LibreWolf', 'Firefox',
        'WireGuard', 'MullvadVPN', 'ProtonVPN', 'VeraCrypt', 'Gpg4win', 'Wireshark', 'Nmap', 'KeePassXC',
        'ExifTool', 'Obsidian', 'SevenZip', 'CROW', 'PythonGit', 'YtDlpFfmpeg', 'JqRipgrep', 'HxD', 'WinMerge'
    )]
    [string]$Package
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-OsintDirs
Repair-CurrentUserEnvironment
Write-OsintLog -Level INFO -Component 'tools' -Message ("Package request: {0} (user={1})" -f $Package, $env:USERNAME)

function Install-CrowFromGitHub {
    param([switch]$AllowUpgrade)

    $crowExe = Join-Path $env:ProgramFiles 'CROW\Crow.exe'
    if (-not $AllowUpgrade -and (Test-Path -LiteralPath $crowExe)) {
        Write-OsintLog -Level INFO -Component 'tools' -Message 'CROW (GuloLab/CROW) is already installed.'
        return
    }

    $tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("GulOS-CROW-{0}" -f [guid]::NewGuid().ToString('N'))
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $headers = @{ 'User-Agent' = 'GulOS-OSINT/0.2.0'; 'Accept' = 'application/vnd.github+json' }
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
            Write-OsintLog -Level WARN -Component 'tools' -Message 'CROW latest release missing installer .exe or SHA256SUMS.txt; skipping.'
            return
        }

        $allowedPrefix = 'https://github.com/GuloLab/CROW/releases/download/'
        $exeUrl = [string]$exeAsset.browser_download_url
        $sumUrl = [string]$sumAsset.browser_download_url
        if (-not $exeUrl.StartsWith($allowedPrefix, [System.StringComparison]::OrdinalIgnoreCase) -or
            -not $sumUrl.StartsWith($allowedPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
            Write-OsintLog -Level WARN -Component 'tools' -Message 'CROW release URL failed origin check; aborting.'
            return
        }

        New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
        $sumPath = Join-Path $tmpDir 'SHA256SUMS.txt'
        $exePath = Join-Path $tmpDir ([string]$exeAsset.name)

        Write-OsintLog -Component 'tools' -Message ("Downloading CROW {0} ({1}) from GuloLab/CROW..." -f $release.tag_name, $exeAsset.name)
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
            Write-OsintLog -Level WARN -Component 'tools' -Message ("No SHA-256 entry found for {0} in SHA256SUMS.txt; refusing to execute." -f $targetName)
            return
        }

        $actualHash = (Get-FileHash -LiteralPath $exePath -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
        if ($actualHash -ne $expectedHash) {
            Write-OsintLog -Level WARN -Component 'tools' -Message ("SHA-256 mismatch for {0} (expected {1}, got {2}); refusing to execute." -f $targetName, $expectedHash, $actualHash)
            return
        }

        Write-OsintLog -Component 'tools' -Message ("SHA-256 verified for {0}. Installing silently..." -f $targetName)
        $proc = Start-Process -FilePath $exePath -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-' -Wait -PassThru -WindowStyle Hidden -ErrorAction Stop
        if ($proc.ExitCode -eq 0) {
            Write-OsintLog -Level OK -Component 'tools' -Message ("Installed CROW {0} from GuloLab/CROW." -f $release.tag_name)
        } else {
            Write-OsintLog -Level WARN -Component 'tools' -Message ("CROW installer exited with code {0}." -f $proc.ExitCode)
        }
    } catch {
        Write-OsintLog -Level WARN -Component 'tools' -Message ("Failed to install CROW from GitHub: {0}" -f $_.Exception.Message)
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

$map = @{
    'MullvadBrowser' = @(@{ Id = 'MullvadVPN.MullvadBrowser'; Name = 'Mullvad Browser'; Scope = 'user' })
    'TorBrowser'     = @(@{ Id = 'TorProject.TorBrowser';     Name = 'Tor Browser';     Scope = 'user' })
    'LibreWolf'      = @(@{ Id = 'LibreWolf.LibreWolf';       Name = 'LibreWolf';       Scope = 'user' })
    'Firefox'        = @(@{ Id = 'Mozilla.Firefox';           Name = 'Mozilla Firefox'; Scope = 'machine' })
    'WireGuard'      = @(@{ Id = 'WireGuard.WireGuard';       Name = 'WireGuard';       Scope = 'machine' })
    'MullvadVPN'     = @(@{ Id = 'MullvadVPN.MullvadVPN';     Name = 'Mullvad VPN';     Scope = 'machine' })
    'ProtonVPN'      = @(@{ Id = 'Proton.ProtonVPN';          Name = 'Proton VPN';      Scope = 'machine' })
    'VeraCrypt'      = @(@{ Id = 'IDRIX.VeraCrypt';           Name = 'VeraCrypt';       Scope = 'machine' })
    'Gpg4win'        = @(@{ Id = 'GnuPG.Gpg4win';             Name = 'Gpg4win (PGP)';   Scope = 'machine' })
    'Wireshark'      = @(@{ Id = 'WiresharkFoundation.Wireshark'; Name = 'Wireshark';   Scope = 'machine' })
    'Nmap'           = @(@{ Id = 'Insecure.Nmap';             Name = 'Nmap';            Scope = 'machine' })
    'KeePassXC'      = @(@{ Id = 'KeePassXCTeam.KeePassXC';   Name = 'KeePassXC';       Scope = 'machine' })
    'ExifTool'       = @(@{ Id = 'OliverBetz.ExifTool';       Name = 'ExifTool';        Scope = 'auto' })
    'Obsidian'       = @(@{ Id = 'Obsidian.Obsidian';         Name = 'Obsidian';        Scope = 'user' })
    'SevenZip'       = @(@{ Id = '7zip.7zip';                 Name = '7-Zip';           Scope = 'machine' })
    'HxD'            = @(@{ Id = 'MHNexus.HxD';               Name = 'HxD Hex Editor';  Scope = 'machine' })
    'WinMerge'       = @(@{ Id = 'WinMerge.WinMerge';         Name = 'WinMerge';        Scope = 'machine' })
    'JqRipgrep'      = @(
        @{ Id = 'jqlang.jq';                Name = 'jq';      Scope = 'auto' },
        @{ Id = 'BurntSushi.ripgrep.MSVC';  Name = 'ripgrep'; Scope = 'auto' }
    )
    'PythonGit'      = @(
        @{ Id = 'Python.Python.3.12'; Name = 'Python 3.12'; Scope = 'machine' },
        @{ Id = 'Git.Git';            Name = 'Git';         Scope = 'machine' }
    )
    'YtDlpFfmpeg'    = @(
        @{ Id = 'yt-dlp.yt-dlp'; Name = 'yt-dlp'; Scope = 'auto' },
        @{ Id = 'Gyan.FFmpeg';   Name = 'FFmpeg'; Scope = 'auto' }
    )
}

foreach ($entry in $map[$Package]) {
    Install-WingetPackageSafe -PackageId $entry.Id -DisplayName $entry.Name -Scope $entry.Scope | Out-Null
}

exit 0
