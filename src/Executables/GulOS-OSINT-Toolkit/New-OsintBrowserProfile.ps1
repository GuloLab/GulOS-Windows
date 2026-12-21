# GulOS OSINT Toolkit - Isolated & Ephemeral Browser Profile Launcher
# Supports Mullvad Browser, LibreWolf, Firefox, Brave, Tor Browser.

$ErrorActionPreference = 'Continue'
$profilesRoot = 'C:\OSINT-Cases\_profiles'

$browserCandidates = @(
    @{ Name = 'Mullvad Browser'; Paths = @("$env:ProgramFiles\Mullvad Browser\mullvadbrowser.exe", "$env:LOCALAPPDATA\Mullvad\MullvadBrowser\Release\mullvadbrowser.exe"); Kind = 'gecko' },
    @{ Name = 'LibreWolf';       Paths = @("$env:ProgramFiles\LibreWolf\librewolf.exe"); Kind = 'gecko' },
    @{ Name = 'Firefox';         Paths = @("$env:ProgramFiles\Mozilla Firefox\firefox.exe", "${env:ProgramFiles(x86)}\Mozilla Firefox\firefox.exe"); Kind = 'gecko' },
    @{ Name = 'Brave';           Paths = @("$env:ProgramFiles\BraveSoftware\Brave-Browser\Application\brave.exe", "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\Application\brave.exe"); Kind = 'chromium' },
    @{ Name = 'Tor Browser';     Paths = @("$env:ProgramFiles\Tor Browser\Browser\firefox.exe", "$env:USERPROFILE\Desktop\Tor Browser\Browser\firefox.exe"); Kind = 'tor' }
)

$found = @()
foreach ($b in $browserCandidates) {
    foreach ($ep in $b.Paths) {
        if (-not [string]::IsNullOrWhiteSpace($ep) -and (Test-Path -LiteralPath $ep)) {
            $found += [PSCustomObject]@{ Name = $b.Name; Exe = $ep; Kind = $b.Kind }
            break
        }
    }
}

if ($found.Count -eq 0) {
    Write-Host 'No supported OSINT browser detected (Mullvad, Tor, LibreWolf, Firefox, Brave).' -ForegroundColor Yellow
    Read-Host 'Press Enter to continue' | Out-Null
    exit 0
}

Write-Host ''
Write-Host '--- OSINT Browser Profile Compartment ---' -ForegroundColor Cyan
for ($i = 0; $i -lt $found.Count; $i++) {
    Write-Host ("  [{0}] {1} ({2})" -f ($i + 1), $found[$i].Name, $found[$i].Exe)
}
Write-Host '  [0] Back'
$sel = Read-Host 'Select browser'
if ($sel -eq '0' -or -not ($sel -match '^\d+$')) { exit 0 }
$idx = [int]$sel - 1
if ($idx -lt 0 -or $idx -ge $found.Count) { exit 0 }
$br = $found[$idx]

if ($br.Kind -eq 'tor') {
    Write-Host 'Tor Browser already isolates sessions natively. Launching...' -ForegroundColor Green
    Start-Process -FilePath $br.Exe
    exit 0
}

Write-Host '  1. Launch persistent isolated profile for a case (C:\OSINT-Cases\_profiles\<name>)'
Write-Host '  2. Launch EPHEMERAL disposable profile (deleted automatically on close)'
Write-Host '  0. Back'
$mode = Read-Host 'Select mode'

if ($mode -eq '1') {
    $case = (Read-Host 'Profile / case name').Trim() -replace '[^a-zA-Z0-9_\-]', '-'
    if ([string]::IsNullOrWhiteSpace($case)) { $case = 'default-case' }
    $pDir = Join-Path $profilesRoot $case
    New-Item -ItemType Directory -Path $pDir -Force | Out-Null
    $argsList = if ($br.Kind -eq 'gecko') { @('-no-remote', '-profile', "`"$pDir`"") } else { @("--user-data-dir=`"$pDir`"", '--no-first-run') }
    Start-Process -FilePath $br.Exe -ArgumentList $argsList
    Write-Host ("Launched isolated profile: {0}" -f $pDir) -ForegroundColor Green
} elseif ($mode -eq '2') {
    $tmpProf = Join-Path ([System.IO.Path]::GetTempPath()) ("GulOS-OSINT-eph-{0}" -f [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tmpProf -Force | Out-Null
    $argsList = if ($br.Kind -eq 'gecko') { @('-no-remote', '-profile', "`"$tmpProf`"") } else { @("--user-data-dir=`"$tmpProf`"", '--no-first-run', '--incognito') }
    Write-Host ("Ephemeral session active. Close the browser window to wipe: {0}" -f $tmpProf) -ForegroundColor Yellow
    $proc = Start-Process -FilePath $br.Exe -ArgumentList $argsList -Wait -PassThru
    Start-Sleep -Seconds 1
    Remove-Item -LiteralPath $tmpProf -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host 'Ephemeral browser profile wiped.' -ForegroundColor Green
}

Read-Host 'Press Enter to continue' | Out-Null
