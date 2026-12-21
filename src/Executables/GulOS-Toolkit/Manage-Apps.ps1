# GulOS Toolkit - Curated Winget App & Update Manager (PowerShell 5.1, pure ASCII)
# On-demand only: zero background traffic. Official verified winget IDs.

param(
    [switch]$ListOnly
)

$ErrorActionPreference = 'Continue'

$apps = @(
    @{ Key = '1';  Label = 'VC++ 2015-2022 x64';          Id = 'Microsoft.VCRedist.2015+.x64'; Scope = 'machine'; Group = 'Gaming Runtime' },
    @{ Key = '2';  Label = 'VC++ 2015-2022 x86';          Id = 'Microsoft.VCRedist.2015+.x86'; Scope = 'machine'; Group = 'Gaming Runtime' },
    @{ Key = '3';  Label = 'DirectX End-User Runtime';    Id = 'Microsoft.DirectX';            Scope = 'machine'; Group = 'Gaming Runtime' },
    @{ Key = '4';  Label = 'NanaZip (7-Zip Win11)';       Id = 'M2Team.NanaZip';               Scope = 'user';    Group = 'Essential' },
    @{ Key = '5';  Label = '7-Zip';                       Id = '7zip.7zip';                    Scope = 'machine'; Group = 'Essential' },
    @{ Key = '6';  Label = 'Microsoft PowerToys';         Id = 'Microsoft.PowerToys';          Scope = 'machine'; Group = 'Power User' },
    @{ Key = '7';  Label = 'EarTrumpet (audio mixer)';    Id = 'File-New-Project.EarTrumpet';  Scope = 'user';    Group = 'Gaming / Audio' },
    @{ Key = '8';  Label = 'VLC media player';            Id = 'VideoLAN.VLC';                 Scope = 'machine'; Group = 'Media' },
    @{ Key = '9';  Label = 'KeePassXC';                   Id = 'KeePassXCTeam.KeePassXC';      Scope = 'machine'; Group = 'Security' },
    @{ Key = '10'; Label = 'Bitwarden';                   Id = 'Bitwarden.Bitwarden';          Scope = 'user';    Group = 'Security' },
    @{ Key = '11'; Label = 'Notepad++';                   Id = 'Notepad++.Notepad++';          Scope = 'machine'; Group = 'Utility' },
    @{ Key = '12'; Label = 'ShareX';                      Id = 'ShareX.ShareX';                Scope = 'machine'; Group = 'Utility' },
    @{ Key = '13'; Label = 'Mozilla Firefox';             Id = 'Mozilla.Firefox';              Scope = 'machine'; Group = 'Browser' },
    @{ Key = '14'; Label = 'Brave Browser';               Id = 'Brave.Brave';                  Scope = 'machine'; Group = 'Browser' },
    @{ Key = '15'; Label = 'LibreWolf';                   Id = 'LibreWolf.LibreWolf';          Scope = 'user';    Group = 'Browser' },
    @{ Key = '16'; Label = 'Everything (voidtools)';      Id = 'voidtools.Everything';         Scope = 'machine'; Group = 'Search' },
    @{ Key = '17'; Label = 'EverythingToolbar Launcher';  Id = 'srwi.EverythingToolbar.Launcher'; Scope = 'machine'; Group = 'Search' }
)

if ($ListOnly) {
    Write-Output 'GulOS FOR WINDOWS - Curated winget Catalog:'
    foreach ($a in $apps) {
        Write-Output ("  [{0,2}] {1,-28} {2,-32} ({3}, {4})" -f $a.Key, $a.Label, $a.Id, $a.Scope, $a.Group)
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
    Write-Host 'winget.exe not found. Ensure Microsoft App Installer is available.' -ForegroundColor Red
    Read-Host 'Press Enter to continue' | Out-Null
    exit 1
}

while ($true) {
    Write-Host ''
    Write-Host '--- GulOS Package & Update Manager (winget) ---' -ForegroundColor Cyan
    foreach ($a in $apps) {
        Write-Host ("  {0,2}. {1,-28} [{2}]" -f $a.Key, $a.Label, $a.Group)
    }
    Write-Host '  U.  List available winget upgrades'
    Write-Host '  A.  Upgrade ALL installed packages (winget upgrade --all)'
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
    & $wingetExe install --id $sel.Id --exact --accept-package-agreements --accept-source-agreements --scope $sel.Scope
    if ($LASTEXITCODE -ne 0) {
        Write-Host 'Retrying with default scope...' -ForegroundColor Yellow
        & $wingetExe install --id $sel.Id --exact --accept-package-agreements --accept-source-agreements
    }
    Read-Host 'Press Enter to continue' | Out-Null
}
