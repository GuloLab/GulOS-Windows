# GulOS OSINT - 04 Install Optional OSINT Browsers & Tools (via winget)
# Official sources only. Gracefully skips when offline or winget unavailable.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet(
        'MullvadBrowser', 'TorBrowser', 'LibreWolf', 'Firefox',
        'WireGuard', 'MullvadVPN', 'Wireshark', 'Nmap', 'KeePassXC',
        'ExifTool', 'Obsidian', 'SevenZip', 'Greenshot', 'PythonGit', 'YtDlpFfmpeg'
    )]
    [string]$Package
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-OsintDirs

$map = @{
    'MullvadBrowser' = @(@{ Id = 'MullvadVPN.MullvadBrowser'; Name = 'Mullvad Browser' })
    'TorBrowser'     = @(@{ Id = 'TorProject.TorBrowser';     Name = 'Tor Browser' })
    'LibreWolf'      = @(@{ Id = 'LibreWolf.LibreWolf';       Name = 'LibreWolf' })
    'Firefox'        = @(@{ Id = 'Mozilla.Firefox';           Name = 'Mozilla Firefox' })
    'WireGuard'      = @(@{ Id = 'WireGuard.WireGuard';       Name = 'WireGuard' })
    'MullvadVPN'     = @(@{ Id = 'MullvadVPN.MullvadVPN';     Name = 'Mullvad VPN' })
    'Wireshark'      = @(@{ Id = 'WiresharkFoundation.Wireshark'; Name = 'Wireshark' })
    'Nmap'           = @(@{ Id = 'Insecure.Nmap';             Name = 'Nmap' })
    'KeePassXC'      = @(@{ Id = 'KeePassXCTeam.KeePassXC';   Name = 'KeePassXC' })
    'ExifTool'       = @(@{ Id = 'OliverBetz.ExifTool';       Name = 'ExifTool' })
    'Obsidian'       = @(@{ Id = 'Obsidian.Obsidian';         Name = 'Obsidian' })
    'SevenZip'       = @(@{ Id = '7zip.7zip';                 Name = '7-Zip' })
    'Greenshot'      = @(@{ Id = 'Greenshot.Greenshot';       Name = 'Greenshot' })
    'PythonGit'      = @(
        @{ Id = 'Python.Python.3.12'; Name = 'Python 3.12' },
        @{ Id = 'Git.Git';            Name = 'Git' }
    )
    'YtDlpFfmpeg'    = @(
        @{ Id = 'yt-dlp.yt-dlp'; Name = 'yt-dlp' },
        @{ Id = 'Gyan.FFmpeg';   Name = 'FFmpeg' }
    )
}

foreach ($entry in $map[$Package]) {
    Install-WingetPackageSafe -PackageId $entry.Id -DisplayName $entry.Name | Out-Null
}

exit 0
