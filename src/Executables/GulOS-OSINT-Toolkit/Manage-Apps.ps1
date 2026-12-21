# GulOS OSINT Toolkit - On-Demand Winget Package & Update Manager (PowerShell 5.1, pure ASCII)
# Zero background traffic: checks/installs ONLY when explicitly triggered by the analyst.

param(
    [switch]$ListOnly
)

$ErrorActionPreference = 'Continue'

$apps = @(
    @{ Key = '1';  Label = 'Mullvad Browser';       Id = 'MullvadVPN.MullvadBrowser';     Scope = 'user';    Group = 'Browser' },
    @{ Key = '2';  Label = 'Tor Browser';           Id = 'TorProject.TorBrowser';         Scope = 'user';    Group = 'Browser' },
    @{ Key = '3';  Label = 'LibreWolf';             Id = 'LibreWolf.LibreWolf';           Scope = 'user';    Group = 'Browser' },
    @{ Key = '4';  Label = 'Mozilla Firefox';       Id = 'Mozilla.Firefox';               Scope = 'machine'; Group = 'Browser' },
    @{ Key = '5';  Label = 'WireGuard';             Id = 'WireGuard.WireGuard';           Scope = 'machine'; Group = 'VPN' },
    @{ Key = '6';  Label = 'Mullvad VPN';           Id = 'MullvadVPN.MullvadVPN';         Scope = 'machine'; Group = 'VPN' },
    @{ Key = '7';  Label = 'Proton VPN';            Id = 'Proton.ProtonVPN';              Scope = 'machine'; Group = 'VPN' },
    @{ Key = '8';  Label = 'IVPN';                  Id = 'IVPN.IVPN';                     Scope = 'machine'; Group = 'VPN' },
    @{ Key = '9';  Label = 'VeraCrypt';             Id = 'IDRIX.VeraCrypt';               Scope = 'machine'; Group = 'Crypto' },
    @{ Key = '10'; Label = 'Gpg4win (Kleopatra)';   Id = 'GnuPG.Gpg4win';                 Scope = 'machine'; Group = 'Crypto' },
    @{ Key = '11'; Label = 'KeePassXC';             Id = 'KeePassXCTeam.KeePassXC';       Scope = 'machine'; Group = 'Crypto' },
    @{ Key = '12'; Label = 'Wireshark';             Id = 'WiresharkFoundation.Wireshark'; Scope = 'machine'; Group = 'Network' },
    @{ Key = '13'; Label = 'Nmap';                  Id = 'Insecure.Nmap';                 Scope = 'machine'; Group = 'Network' },
    @{ Key = '14'; Label = 'ExifTool';              Id = 'OliverBetz.ExifTool';           Scope = 'auto';    Group = 'Metadata' },
    @{ Key = '15'; Label = 'Obsidian';              Id = 'Obsidian.Obsidian';             Scope = 'user';    Group = 'Notes' },
    @{ Key = '16'; Label = '7-Zip';                 Id = '7zip.7zip';                     Scope = 'machine'; Group = 'Archive' },
    @{ Key = '17'; Label = 'Greenshot';             Id = 'Greenshot.Greenshot';           Scope = 'machine'; Group = 'Capture' },
    @{ Key = '18'; Label = 'Python 3.12';           Id = 'Python.Python.3.12';            Scope = 'machine'; Group = 'Dev/Venv' },
    @{ Key = '19'; Label = 'Git';                   Id = 'Git.Git';                       Scope = 'machine'; Group = 'Dev/Venv' },
    @{ Key = '20'; Label = 'yt-dlp';                Id = 'yt-dlp.yt-dlp';                 Scope = 'auto';    Group = 'Media' },
    @{ Key = '21'; Label = 'FFmpeg';                Id = 'Gyan.FFmpeg';                   Scope = 'auto';    Group = 'Media' },
    @{ Key = '22'; Label = 'jq';                    Id = 'jqlang.jq';                     Scope = 'auto';    Group = 'CLI Analysis' },
    @{ Key = '23'; Label = 'ripgrep';               Id = 'BurntSushi.ripgrep.MSVC';       Scope = 'auto';    Group = 'CLI Analysis' },
    @{ Key = '24'; Label = 'HxD Hex Editor';        Id = 'MHNexus.HxD';                   Scope = 'machine'; Group = 'Forensics' },
    @{ Key = '25'; Label = 'WinMerge';              Id = 'WinMerge.WinMerge';             Scope = 'machine'; Group = 'Diff' }
)

if ($ListOnly) {
    Write-Output 'GulOS OSINT - Curated winget Catalog:'
    foreach ($a in $apps) {
        Write-Output ("  [{0,2}] {1,-24} {2,-32} ({3}, {4})" -f $a.Key, $a.Label, $a.Id, $a.Scope, $a.Group)
    }
    exit 0
}

function Find-WingetExe {
    $cmd = Get-Command -Name 'winget.exe' -ErrorAction SilentlyContinue
    if ($null -ne $cmd -and -not [string]::IsNullOrWhiteSpace($cmd.Source)) { return $cmd.Source }
    $dirs = Get-ChildItem -Path "$env:ProgramFiles\WindowsApps" -Filter 'Microsoft.DesktopAppInstaller_*_x64__8wekyb3d8bbwe' -Directory -ErrorAction SilentlyContinue |
        Sort-Object -Property Name -Descending
    foreach ($d in $dirs) {
        $cand = Join-Path $d.FullName 'winget.exe'
        if (Test-Path -LiteralPath $cand) { return $cand }
    }
    return $null
}

$wingetExe = Find-WingetExe
if ([string]::IsNullOrWhiteSpace($wingetExe)) {
    Write-Host 'winget.exe not found.' -ForegroundColor Red
    Read-Host 'Press Enter to continue' | Out-Null
    exit 1
}

while ($true) {
    Write-Host ''
    Write-Host '--- GulOS OSINT Package Manager (on-demand winget) ---' -ForegroundColor Cyan
    foreach ($a in $apps) {
        Write-Host ("  {0,2}. {1,-24} [{2}]" -f $a.Key, $a.Label, $a.Group)
    }
    Write-Host '  U.  List available winget upgrades'
    Write-Host '  A.  Upgrade ALL installed packages'
    Write-Host '  0.  Back'
    $c = (Read-Host 'Select').Trim().ToUpperInvariant()

    if ($c -eq '0') { return }
    if ($c -eq 'U') {
        & $wingetExe upgrade --accept-source-agreements
        Read-Host 'Press Enter to continue' | Out-Null
        continue
    }
    if ($c -eq 'A') {
        & $wingetExe upgrade --all --accept-source-agreements --accept-package-agreements
        Read-Host 'Press Enter to continue' | Out-Null
        continue
    }

    $sel = $apps | Where-Object { $_.Key -eq $c } | Select-Object -First 1
    if ($null -eq $sel) {
        Write-Host 'Invalid choice.' -ForegroundColor Yellow
        continue
    }

    Write-Host ("Installing {0} ({1})..." -f $sel.Label, $sel.Id) -ForegroundColor Cyan
    if ($sel.Scope -in @('machine', 'user')) {
        & $wingetExe install --id $sel.Id --exact --accept-package-agreements --accept-source-agreements --scope $sel.Scope
        if ($LASTEXITCODE -ne 0) {
            & $wingetExe install --id $sel.Id --exact --accept-package-agreements --accept-source-agreements
        }
    } else {
        & $wingetExe install --id $sel.Id --exact --accept-package-agreements --accept-source-agreements
    }
    Read-Host 'Press Enter to continue' | Out-Null
}
