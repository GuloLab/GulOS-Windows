# GulOS Lite Toolkit - Lightweight Software Catalog Manager

param(
    [string]$Install = '',
    [switch]$ListOnly,
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'

$catalog = @(
    @{ Key = '7Zip';       Id = '7zip.7zip';                Name = '7-Zip';            Note = 'Ultra-light archiver' },
    @{ Key = 'SumatraPDF'; Id = 'SumatraPDF.SumatraPDF';    Name = 'SumatraPDF';       Note = 'Fast minimal PDF reader' },
    @{ Key = 'NotepadPP';  Id = 'Notepad++.Notepad++';      Name = 'Notepad++';        Note = 'Lightweight text editor' },
    @{ Key = 'WizTree';    Id = 'AntibodySoftware.WizTree'; Name = 'WizTree';          Note = 'Instant disk space analyzer' },
    @{ Key = 'VLC';        Id = 'VideoLAN.VLC';             Name = 'VLC Media Player'; Note = 'Versatile media player' },
    @{ Key = 'mpv';        Id = 'shinchiro.mpv';            Name = 'mpv';              Note = 'Minimal video player' },
    @{ Key = 'Firefox';    Id = 'Mozilla.Firefox';          Name = 'Mozilla Firefox';  Note = 'Privacy browser' },
    @{ Key = 'Brave';      Id = 'Brave.Brave';              Name = 'Brave Browser';    Note = 'Chromium with adblock' },
    @{ Key = 'LibreWolf';  Id = 'LibreWolf.LibreWolf';      Name = 'LibreWolf';        Note = 'Hardened Firefox fork' },
    @{ Key = 'CROW';       Id = 'GuloLab/CROW';             Name = 'CROW Screenshot';  Note = 'GitHub SHA-256 verified' }
)

if ($ListOnly -or [string]::IsNullOrWhiteSpace($Install)) {
    foreach ($item in $catalog) {
        Write-Host ("{0,-12} | {1,-26} | {2}" -f $item.Key, $item.Name, $item.Note)
    }
    exit 0
}

$entry = $catalog | Where-Object { $_.Key -ieq $Install } | Select-Object -First 1
if ($null -eq $entry) {
    Write-Host ("Unknown app key: {0}" -f $Install) -ForegroundColor Red
    exit 1
}

if ($entry.Key -eq 'CROW') {
    Write-Host 'Installing CROW from GuloLab/CROW with SHA-256 verification...'
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $headers = @{ 'User-Agent' = 'GulOS-Lite-Toolkit' }
        $rel = Invoke-RestMethod -Uri 'https://api.github.com/repos/GuloLab/CROW/releases/latest' -Headers $headers -TimeoutSec 20 -ErrorAction Stop
        $exeA = $rel.assets | Where-Object { $_.name -match '(?i)setup.*\.exe$' -or $_.name -match '(?i)\.exe$' } | Select-Object -First 1
        $sumA = $rel.assets | Where-Object { $_.name -eq 'SHA256SUMS.txt' } | Select-Object -First 1
        if ($null -eq $exeA -or $null -eq $sumA) { throw 'Release assets missing.' }
        $tmpDir = Join-Path ([IO.Path]::GetTempPath()) ("GulOS-Lite-CROW-{0}" -f [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
        try {
            $exeP = Join-Path $tmpDir $exeA.name
            $sumP = Join-Path $tmpDir 'SHA256SUMS.txt'
            Invoke-WebRequest -Uri $sumA.browser_download_url -Headers $headers -OutFile $sumP -UseBasicParsing -TimeoutSec 30 -ErrorAction Stop
            Invoke-WebRequest -Uri $exeA.browser_download_url -Headers $headers -OutFile $exeP -UseBasicParsing -TimeoutSec 120 -ErrorAction Stop
            $exp = ''
            foreach ($line in (Get-Content -LiteralPath $sumP)) {
                if ($line -match '^\s*([0-9a-fA-F]{64})\s+\*?(.+?)\s*$' -and $Matches[2] -eq $exeA.name) {
                    $exp = $Matches[1].ToLowerInvariant()
                    break
                }
            }
            $act = (Get-FileHash -LiteralPath $exeP -Algorithm SHA256).Hash.ToLowerInvariant()
            if (-not $exp -or $act -ne $exp) { throw 'SHA-256 verification failed.' }
            Start-Process -FilePath $exeP -ArgumentList '/VERYSILENT', '/NORESTART' -Wait -WindowStyle Hidden
            Write-Host ("CROW installed ({0})." -f $exeA.name) -ForegroundColor Green
            exit 0
        } finally {
            Remove-Item -LiteralPath $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    } catch {
        Write-Host ("CROW install failed: {0}" -f $_.Exception.Message) -ForegroundColor Red
        exit 1
    }
}

$winget = (Get-Command -Name 'winget.exe' -ErrorAction SilentlyContinue).Source
if ([string]::IsNullOrWhiteSpace($winget)) {
    Write-Host 'winget.exe is not available on this system.' -ForegroundColor Yellow
    exit 1
}

& $winget install --id $entry.Id --exact --source winget --accept-package-agreements --accept-source-agreements --silent --disable-interactivity
$rc = $LASTEXITCODE
if ($rc -eq 0 -or $rc -eq -1978335189) {
    Write-Host ("{0} is installed." -f $entry.Name) -ForegroundColor Green
    exit 0
}
Write-Host ("winget exited with code {0}." -f $rc) -ForegroundColor Red
exit $rc
