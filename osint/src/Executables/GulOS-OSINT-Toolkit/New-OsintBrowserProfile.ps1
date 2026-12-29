# GulOS OSINT Toolkit - Isolated & Ephemeral Browser Profile Launcher
# Injects opt-in hardened user.js for Gecko profiles and safely waits before wiping ephemeral profiles.

param(
    [switch]$ListBrowsers,
    [string]$Browser = '',
    [string]$ProfileName = '',
    [switch]$Ephemeral,
    [switch]$NoHardening,
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'
$profilesRoot = 'C:\OSINT-Cases\_profiles'

function Write-HardenedGeckoUserJs {
    param(
        [Parameter(Mandatory = $true)][string]$ProfileDir,
        [Parameter(Mandatory = $true)][string]$BrowserName
    )
    $prefs = @(
        '// GulOS OSINT hardened profile preferences (isolated from personal browser)',
        'user_pref("media.peerconnection.enabled", false);',
        'user_pref("geo.enabled", false);',
        'user_pref("dom.battery.enabled", false);',
        'user_pref("toolkit.telemetry.enabled", false);',
        'user_pref("toolkit.telemetry.unified", false);',
        'user_pref("datareporting.healthreport.uploadEnabled", false);',
        'user_pref("browser.ping-centre.telemetry", false);',
        'user_pref("beacon.enabled", false);',
        'user_pref("browser.send_pings", false);',
        'user_pref("dom.security.https_only_mode", true);'
    )
    if ($BrowserName -in @('Firefox', 'LibreWolf')) {
        $prefs += 'user_pref("privacy.resistFingerprinting", true);'
    }
    $userJs = Join-Path $ProfileDir 'user.js'
    $prefs -join "`r`n" | Set-Content -LiteralPath $userJs -Encoding ASCII
}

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

if ($ListBrowsers) {
    $names = @($found | ForEach-Object { [string]$_.Name })
    ConvertTo-Json -InputObject @($names) -Compress
    exit 0
}

if (-not [string]::IsNullOrWhiteSpace($Browser)) {
    $brSel = $found | Where-Object { $_.Name -eq $Browser } | Select-Object -First 1
    if ($null -eq $brSel) { Write-Output ("Browser not found: {0}" -f $Browser); exit 1 }
    if ($brSel.Kind -eq 'tor') {
        Start-Process -FilePath $brSel.Exe
        Write-Output 'Launched Tor Browser (native isolation).'
        exit 0
    }
    $applyJs = ($brSel.Kind -eq 'gecko' -and -not $NoHardening)
    if ($Ephemeral) {
        $tmpProf = Join-Path ([System.IO.Path]::GetTempPath()) ("GulOS-OSINT-eph-{0}" -f [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $tmpProf -Force | Out-Null
        if ($applyJs) { Write-HardenedGeckoUserJs -ProfileDir $tmpProf -BrowserName $brSel.Name }
        $argsList = if ($brSel.Kind -eq 'gecko') { @('-no-remote', '-profile', "`"$tmpProf`"") } else { @("--user-data-dir=`"$tmpProf`"", '--no-first-run', '--incognito') }
        Start-Process -FilePath $brSel.Exe -ArgumentList $argsList
        Write-Output ("Launched ephemeral {0} profile: {1}" -f $brSel.Name, $tmpProf)
        Write-Output 'Note: close browser completely then use Clean Local Traces to remove temp folder.'
    } else {
        $case = $ProfileName.Trim() -replace '[^a-zA-Z0-9_\-]', '-'
        if ([string]::IsNullOrWhiteSpace($case)) { $case = 'default-case' }
        $pDir = Join-Path $profilesRoot $case
        New-Item -ItemType Directory -Path $pDir -Force | Out-Null
        if ($applyJs) { Write-HardenedGeckoUserJs -ProfileDir $pDir -BrowserName $brSel.Name }
        $argsList = if ($brSel.Kind -eq 'gecko') { @('-no-remote', '-profile', "`"$pDir`"") } else { @("--user-data-dir=`"$pDir`"", '--no-first-run') }
        Start-Process -FilePath $brSel.Exe -ArgumentList $argsList
        Write-Output ("Launched isolated {0} profile: {1}" -f $brSel.Name, $pDir)
    }
    exit 0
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
Write-Host '  2. Launch EPHEMERAL disposable profile (wiped safely after close)'
Write-Host '  0. Back'
$mode = Read-Host 'Select mode'

$applyUserJs = $false
if ($br.Kind -eq 'gecko' -and $mode -in @('1', '2')) {
    $ans = (Read-Host 'Inject hardened OPSEC user.js (WebRTC/geo/telemetry off)? [Y/n]').Trim().ToLowerInvariant()
    $applyUserJs = ($ans -ne 'n')
}

if ($mode -eq '1') {
    $case = (Read-Host 'Profile / case name').Trim() -replace '[^a-zA-Z0-9_\-]', '-'
    if ([string]::IsNullOrWhiteSpace($case)) { $case = 'default-case' }
    $pDir = Join-Path $profilesRoot $case
    New-Item -ItemType Directory -Path $pDir -Force | Out-Null
    if ($applyUserJs) { Write-HardenedGeckoUserJs -ProfileDir $pDir -BrowserName $br.Name }
    $argsList = if ($br.Kind -eq 'gecko') { @('-no-remote', '-profile', "`"$pDir`"") } else { @("--user-data-dir=`"$pDir`"", '--no-first-run') }
    Start-Process -FilePath $br.Exe -ArgumentList $argsList
    Write-Host ("Launched isolated profile: {0}" -f $pDir) -ForegroundColor Green
} elseif ($mode -eq '2') {
    $tmpProf = Join-Path ([System.IO.Path]::GetTempPath()) ("GulOS-OSINT-eph-{0}" -f [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tmpProf -Force | Out-Null
    if ($applyUserJs) { Write-HardenedGeckoUserJs -ProfileDir $tmpProf -BrowserName $br.Name }
    $argsList = if ($br.Kind -eq 'gecko') { @('-no-remote', '-profile', "`"$tmpProf`"") } else { @("--user-data-dir=`"$tmpProf`"", '--no-first-run', '--incognito') }
    Write-Host ("Ephemeral session active: {0}" -f $tmpProf) -ForegroundColor Yellow

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $null = Start-Process -FilePath $br.Exe -ArgumentList $argsList -Wait -PassThru
    $sw.Stop()

    # Guard against browsers returning early via stub/child process
    if ($sw.Elapsed.TotalSeconds -lt 3) {
        Write-Host 'Browser launcher returned early (child process may still be running).' -ForegroundColor Yellow
        Read-Host 'Close the ephemeral browser window completely, then press Enter to wipe' | Out-Null
    }
    Start-Sleep -Seconds 1
    Remove-Item -LiteralPath $tmpProf -Recurse -Force -ErrorAction SilentlyContinue
    if (Test-Path -LiteralPath $tmpProf) {
        Write-Host ("Some files are still locked in {0}. Close remaining browser processes and delete manually." -f $tmpProf) -ForegroundColor Yellow
    } else {
        Write-Host 'Ephemeral browser profile wiped completely.' -ForegroundColor Green
    }
}

Read-Host 'Press Enter to continue' | Out-Null
