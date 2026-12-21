# GulOS OSINT - 04 Install Optional OSINT Browsers & Tools (via winget)
# Official sources only. Gracefully skips when offline or winget unavailable.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet(
        'MullvadBrowser', 'TorBrowser', 'LibreWolf', 'Firefox',
        'WireGuard', 'MullvadVPN', 'ProtonVPN', 'VeraCrypt', 'Gpg4win', 'Wireshark', 'Nmap', 'KeePassXC',
        'ExifTool', 'Obsidian', 'SevenZip', 'Greenshot', 'PythonGit', 'YtDlpFfmpeg', 'JqRipgrep', 'HxD', 'WinMerge'
    )]
    [string]$Package
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-OsintDirs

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
    'Greenshot'      = @(@{ Id = 'Greenshot.Greenshot';       Name = 'Greenshot';       Scope = 'machine' })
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
