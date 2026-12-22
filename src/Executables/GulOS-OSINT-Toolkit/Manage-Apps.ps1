# GulOS OSINT Toolkit - On-Demand Winget & GitHub Package Manager (PowerShell 5.1, pure ASCII)
# Zero background traffic: checks/installs ONLY when explicitly triggered by the analyst.

param(
    [switch]$ListOnly,
    [switch]$JsonList,
    [string[]]$InstallIds = @(),
    [switch]$UpgradeAll,
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'

$apps = @(
    @{ Key = '1';  Label = 'Mullvad Browser';       Id = 'MullvadVPN.MullvadBrowser';     Scope = 'user';    Group = 'Browser';      Source = 'winget' },
    @{ Key = '2';  Label = 'Tor Browser';           Id = 'TorProject.TorBrowser';         Scope = 'user';    Group = 'Browser';      Source = 'winget' },
    @{ Key = '3';  Label = 'LibreWolf';             Id = 'LibreWolf.LibreWolf';           Scope = 'user';    Group = 'Browser';      Source = 'winget' },
    @{ Key = '4';  Label = 'Mozilla Firefox';       Id = 'Mozilla.Firefox';               Scope = 'machine'; Group = 'Browser';      Source = 'winget' },
    @{ Key = '5';  Label = 'WireGuard';             Id = 'WireGuard.WireGuard';           Scope = 'machine'; Group = 'VPN';          Source = 'winget' },
    @{ Key = '6';  Label = 'Mullvad VPN';           Id = 'MullvadVPN.MullvadVPN';         Scope = 'machine'; Group = 'VPN';          Source = 'winget' },
    @{ Key = '7';  Label = 'Proton VPN';            Id = 'Proton.ProtonVPN';              Scope = 'machine'; Group = 'VPN';          Source = 'winget' },
    @{ Key = '8';  Label = 'IVPN';                  Id = 'IVPN.IVPN';                     Scope = 'machine'; Group = 'VPN';          Source = 'winget' },
    @{ Key = '9';  Label = 'VeraCrypt';             Id = 'IDRIX.VeraCrypt';               Scope = 'machine'; Group = 'Crypto';       Source = 'winget' },
    @{ Key = '10'; Label = 'Gpg4win (Kleopatra)';   Id = 'GnuPG.Gpg4win';                 Scope = 'machine'; Group = 'Crypto';       Source = 'winget' },
    @{ Key = '11'; Label = 'KeePassXC';             Id = 'KeePassXCTeam.KeePassXC';       Scope = 'machine'; Group = 'Crypto';       Source = 'winget' },
    @{ Key = '12'; Label = 'Wireshark';             Id = 'WiresharkFoundation.Wireshark'; Scope = 'machine'; Group = 'Network';      Source = 'winget' },
    @{ Key = '13'; Label = 'Nmap';                  Id = 'Insecure.Nmap';                 Scope = 'machine'; Group = 'Network';      Source = 'winget' },
    @{ Key = '14'; Label = 'ExifTool';              Id = 'OliverBetz.ExifTool';           Scope = 'auto';    Group = 'Metadata';     Source = 'winget' },
    @{ Key = '15'; Label = 'Obsidian';              Id = 'Obsidian.Obsidian';             Scope = 'user';    Group = 'Notes';        Source = 'winget' },
    @{ Key = '16'; Label = '7-Zip';                 Id = '7zip.7zip';                     Scope = 'machine'; Group = 'Archive';      Source = 'winget' },
    @{ Key = '17'; Label = 'CROW (GuloLab GitHub)'; Id = 'GuloLab/CROW';                  Scope = 'machine'; Group = 'Capture';      Source = 'github' },
    @{ Key = '18'; Label = 'Python 3.12';           Id = 'Python.Python.3.12';            Scope = 'machine'; Group = 'Dev/Venv';     Source = 'winget' },
    @{ Key = '19'; Label = 'Git';                   Id = 'Git.Git';                       Scope = 'machine'; Group = 'Dev/Venv';     Source = 'winget' },
    @{ Key = '20'; Label = 'yt-dlp';                Id = 'yt-dlp.yt-dlp';                 Scope = 'auto';    Group = 'Media';        Source = 'winget' },
    @{ Key = '21'; Label = 'FFmpeg';                Id = 'Gyan.FFmpeg';                   Scope = 'auto';    Group = 'Media';        Source = 'winget' },
    @{ Key = '22'; Label = 'jq';                    Id = 'jqlang.jq';                     Scope = 'auto';    Group = 'CLI Analysis'; Source = 'winget' },
    @{ Key = '23'; Label = 'ripgrep';               Id = 'BurntSushi.ripgrep.MSVC';       Scope = 'auto';    Group = 'CLI Analysis'; Source = 'winget' },
    @{ Key = '24'; Label = 'HxD Hex Editor';        Id = 'MHNexus.HxD';                   Scope = 'machine'; Group = 'Forensics';    Source = 'winget' },
    @{ Key = '25'; Label = 'WinMerge';              Id = 'WinMerge.WinMerge';             Scope = 'machine'; Group = 'Diff';         Source = 'winget' }
)

if ($ListOnly) {
    Write-Output 'GulOS OSINT - Curated Package Catalog:'
    foreach ($a in $apps) {
        Write-Output ("  [{0,2}] {1,-24} {2,-32} ({3}, {4})" -f $a.Key, $a.Label, $a.Id, $a.Source, $a.Group)
    }
    exit 0
}

function Install-CrowLatest {
    $tmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("GulOS-CROW-{0}" -f [guid]::NewGuid().ToString('N'))
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $headers = @{ 'User-Agent' = 'GulOS-OSINT-Toolkit/0.2.0'; 'Accept' = 'application/vnd.github+json' }
        $release = Invoke-RestMethod -Uri 'https://api.github.com/repos/GuloLab/CROW/releases/latest' -Headers $headers -TimeoutSec 20 -ErrorAction Stop
        $exeAsset = @($release.assets | Where-Object { $_.name -match '^CROW-[0-9A-Za-z.\-]+\.exe$' }) | Select-Object -First 1
        $sumAsset = @($release.assets | Where-Object { $_.name -eq 'SHA256SUMS.txt' }) | Select-Object -First 1
        if ($null -eq $exeAsset -or $null -eq $sumAsset) {
            Write-Host 'Latest CROW release is missing installer .exe or SHA256SUMS.txt.' -ForegroundColor Red
            return
        }
        $prefix = 'https://github.com/GuloLab/CROW/releases/download/'
        $exeUrl = [string]$exeAsset.browser_download_url
        $sumUrl = [string]$sumAsset.browser_download_url
        if (-not $exeUrl.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase) -or
            -not $sumUrl.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase)) {
            Write-Host 'CROW release URL failed origin validation.' -ForegroundColor Red
            return
        }
        New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
        $sumPath = Join-Path $tmpDir 'SHA256SUMS.txt'
        $exePath = Join-Path $tmpDir ([string]$exeAsset.name)
        Write-Host ("Downloading CROW {0} ({1})..." -f $release.tag_name, $exeAsset.name) -ForegroundColor Cyan
        Invoke-WebRequest -Uri $sumUrl -OutFile $sumPath -UseBasicParsing -TimeoutSec 20 -ErrorAction Stop
        Invoke-WebRequest -Uri $exeUrl -OutFile $exePath -UseBasicParsing -TimeoutSec 180 -ErrorAction Stop

        $expectedHash = ''
        $targetName = [string]$exeAsset.name
        foreach ($line in (Get-Content -LiteralPath $sumPath -Encoding ASCII)) {
            if ($line -match '^\s*([0-9A-Fa-f]{64})\s+\*?(\S+)\s*$' -and $Matches[2] -eq $targetName) {
                $expectedHash = $Matches[1].ToLowerInvariant()
                break
            }
        }
        if ([string]::IsNullOrWhiteSpace($expectedHash)) {
            Write-Host ("Missing SHA-256 entry for {0}; aborting." -f $targetName) -ForegroundColor Red
            return
        }
        $actualHash = (Get-FileHash -LiteralPath $exePath -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
        if ($actualHash -ne $expectedHash) {
            Write-Host ("SHA-256 mismatch for {0}; aborting." -f $targetName) -ForegroundColor Red
            return
        }
        Write-Host ("SHA-256 OK. Installing CROW {0}..." -f $release.tag_name) -ForegroundColor Green
        $proc = Start-Process -FilePath $exePath -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-' -Wait -PassThru -WindowStyle Hidden -ErrorAction Stop
        if ($proc.ExitCode -eq 0) {
            Write-Host ("CROW {0} installed successfully." -f $release.tag_name) -ForegroundColor Green
        } else {
            Write-Host ("CROW installer exited with code {0}." -f $proc.ExitCode) -ForegroundColor Yellow
        }
    } catch {
        Write-Host ("Failed to install CROW: {0}" -f $_.Exception.Message) -ForegroundColor Red
    } finally {
        if (Test-Path -LiteralPath $tmpDir) {
            Remove-Item -LiteralPath $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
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

function Get-InstalledAppMap {
    $map = @{}
    $crowExe = Join-Path $env:ProgramFiles 'CROW\Crow.exe'
    if (Test-Path -LiteralPath $crowExe) { $map['GuloLab/CROW'] = $true }
    if (-not [string]::IsNullOrWhiteSpace($wingetExe)) {
        try {
            $raw = (& $wingetExe list --source winget --accept-source-agreements --disable-interactivity 2>&1) -join "`n"
            foreach ($a in $apps) {
                if ($a.Source -eq 'winget' -and $raw -match [regex]::Escape($a.Id)) {
                    $map[$a.Id] = $true
                }
            }
        } catch { }
    }
    return $map
}

function Invoke-WingetClean {
    param([string[]]$Arguments)
    $rawOut = @(& $wingetExe @Arguments 2>&1)
    foreach ($item in $rawOut) {
        if ($null -eq $item) { continue }
        foreach ($part in (([string]$item) -split '[\r\n]+')) {
            $line = ($part -replace '[\x00-\x1F]+', ' ').Trim()
            if ([string]::IsNullOrWhiteSpace($line)) { continue }
            if ($line -match '^[\-\/\\\|\s]+$') { continue }
            Write-Output $line
        }
    }
    return $LASTEXITCODE
}

if ($JsonList) {
    $instMap = Get-InstalledAppMap
    $rows = @()
    foreach ($a in $apps) {
        $rows += [PSCustomObject]@{
            Key       = [string]$a.Key
            Id        = [string]$a.Id
            Name      = [string]$a.Label
            Group     = [string]$a.Group
            Source    = [string]$a.Source
            Installed = [bool]($instMap.ContainsKey($a.Id) -and $instMap[$a.Id])
        }
    }
    ConvertTo-Json -InputObject @($rows) -Depth 3 -Compress
    exit 0
}

if ($UpgradeAll) {
    if (-not [string]::IsNullOrWhiteSpace($wingetExe)) {
        Write-Output 'Upgrading all winget packages...'
        $null = Invoke-WingetClean -Arguments @('upgrade', '--all', '--source', 'winget', '--silent', '--accept-source-agreements', '--accept-package-agreements', '--disable-interactivity')
    } else {
        Write-Output 'winget.exe not found.'
    }
    if (Test-Path -LiteralPath (Join-Path $env:ProgramFiles 'CROW\Crow.exe')) {
        Install-CrowLatest
    }
    Write-Output 'Upgrade pass complete.'
    exit 0
}

if ($InstallIds -and $InstallIds.Count -gt 0) {
    $expanded = @()
    foreach ($rawId in $InstallIds) {
        foreach ($tok in ($rawId -split ',')) {
            $t = $tok.Trim()
            if (-not [string]::IsNullOrWhiteSpace($t)) { $expanded += $t }
        }
    }
    foreach ($target in $expanded) {
        $sel = $apps | Where-Object { $_.Id -eq $target -or $_.Key -eq $target } | Select-Object -First 1
        if ($null -eq $sel) { Write-Output ("Unknown package: {0}" -f $target); continue }
        if ($sel.Source -eq 'github' -and $sel.Id -eq 'GuloLab/CROW') {
            Install-CrowLatest
            continue
        }
        if ([string]::IsNullOrWhiteSpace($wingetExe)) {
            Write-Output 'winget.exe not found.'
            continue
        }
        Write-Output ("Installing {0} ({1})..." -f $sel.Label, $sel.Id)
        $wArgs = @('install', '--id', $sel.Id, '--exact', '--source', 'winget', '--silent', '--accept-package-agreements', '--accept-source-agreements', '--disable-interactivity')
        if ($sel.Scope -in @('machine', 'user')) {
            $rc = Invoke-WingetClean -Arguments ($wArgs + @('--scope', $sel.Scope))
            if ($rc -ne 0 -and $rc -ne -1978335189) {
                $rc = Invoke-WingetClean -Arguments $wArgs
            }
        } else {
            $rc = Invoke-WingetClean -Arguments $wArgs
        }
        if ($rc -eq 0 -or $rc -eq -1978335189) {
            Write-Output ("OK: {0}" -f $sel.Label)
        } else {
            Write-Output ("WARN: {0} exited with code {1}" -f $sel.Label, $rc)
        }
    }
    exit 0
}

while ($true) {
    Write-Host ''
    Write-Host '--- GulOS OSINT Package Manager (on-demand winget + GitHub) ---' -ForegroundColor Cyan
    foreach ($a in $apps) {
        Write-Host ("  {0,2}. {1,-24} [{2}]" -f $a.Key, $a.Label, $a.Group)
    }
    Write-Host '  U.  List available winget upgrades'
    Write-Host '  A.  Upgrade ALL installed winget packages'
    Write-Host '  0.  Back'
    $c = (Read-Host 'Select').Trim().ToUpperInvariant()

    if ($c -eq '0') { return }
    if ($c -eq 'U' -or $c -eq 'A') {
        if ([string]::IsNullOrWhiteSpace($wingetExe)) {
            Write-Host 'winget.exe not found.' -ForegroundColor Red
        } elseif ($c -eq 'U') {
            & $wingetExe upgrade --accept-source-agreements
        } else {
            & $wingetExe upgrade --all --accept-source-agreements --accept-package-agreements
        }
        Read-Host 'Press Enter to continue' | Out-Null
        continue
    }

    $sel = $apps | Where-Object { $_.Key -eq $c } | Select-Object -First 1
    if ($null -eq $sel) {
        Write-Host 'Invalid choice.' -ForegroundColor Yellow
        continue
    }

    if ($sel.Source -eq 'github' -and $sel.Id -eq 'GuloLab/CROW') {
        Install-CrowLatest
        Read-Host 'Press Enter to continue' | Out-Null
        continue
    }

    if ([string]::IsNullOrWhiteSpace($wingetExe)) {
        Write-Host 'winget.exe not found.' -ForegroundColor Red
        Read-Host 'Press Enter to continue' | Out-Null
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
