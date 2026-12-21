# GulOS OSINT - 04 Microsoft Edge Manager
# Safe In-Place: aborts uninstall if no alternative browser exists on disk.
# Edge WebView2 Runtime is ALWAYS preserved.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Remove')]
    [string]$Action
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-OsintDirs
$flagPath = Join-Path $script:OsintLogsDir 'edge-removal-skipped.flag'
if (Test-Path -LiteralPath $flagPath) {
    Remove-Item -LiteralPath $flagPath -Force -ErrorAction SilentlyContinue
}

function Test-AlternativeBrowserInstalled {
    $candidates = @(
        "$env:ProgramFiles\Mullvad Browser\mullvadbrowser.exe",
        "$env:ProgramFiles\Tor Browser\Browser\firefox.exe",
        "$env:ProgramFiles\LibreWolf\librewolf.exe",
        "$env:ProgramFiles\Mozilla Firefox\firefox.exe",
        "${env:ProgramFiles(x86)}\Mozilla Firefox\firefox.exe",
        "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
        "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
        "$env:ProgramFiles\BraveSoftware\Brave-Browser\Application\brave.exe",
        "$env:ProgramFiles\Vivaldi\Application\vivaldi.exe"
    )
    foreach ($exe in $candidates) {
        if (-not [string]::IsNullOrWhiteSpace($exe) -and (Test-Path -LiteralPath $exe)) { return $exe }
    }

    $userDirs = Get-ChildItem -Path "$env:SystemDrive\Users" -Directory -ErrorAction SilentlyContinue
    $suffixes = @(
        'Desktop\Tor Browser\Browser\firefox.exe',
        'AppData\Local\Mullvad\MullvadBrowser\Release\mullvadbrowser.exe',
        'AppData\Local\Google\Chrome\Application\chrome.exe',
        'AppData\Local\BraveSoftware\Brave-Browser\Application\brave.exe'
    )
    foreach ($u in $userDirs) {
        foreach ($sf in $suffixes) {
            $p = Join-Path $u.FullName $sf
            if (Test-Path -LiteralPath $p) { return $p }
        }
    }

    $smiRoots = @('HKLM:\SOFTWARE\Clients\StartMenuInternet')
    $sid = Get-InteractiveUserSid
    if (-not [string]::IsNullOrWhiteSpace($sid)) {
        $smiRoots += ("Registry::HKEY_USERS\{0}\Software\Clients\StartMenuInternet" -f $sid)
    }
    foreach ($root in $smiRoots) {
        if (-not (Test-Path -LiteralPath $root)) { continue }
        foreach ($key in (Get-ChildItem -LiteralPath $root -ErrorAction SilentlyContinue)) {
            if ($key.PSChildName -match '^(?i)(IEXPLORE\.EXE|Microsoft Edge.*)$') { continue }
            $cmdPath = Join-Path $key.PSPath 'shell\open\command'
            if (-not (Test-Path -LiteralPath $cmdPath)) { continue }
            $cmdVal = (Get-ItemProperty -LiteralPath $cmdPath -ErrorAction SilentlyContinue).'(default)'
            if ([string]::IsNullOrWhiteSpace($cmdVal)) { continue }
            $trimmed = $cmdVal.Trim()
            $exePath = ''
            if ($trimmed.StartsWith('"')) {
                $m = [regex]::Match($trimmed, '^"([^"]+)"')
                if ($m.Success) { $exePath = $m.Groups[1].Value }
            } else {
                $m = [regex]::Match($trimmed, '^([^\s]+(?:\.exe))', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
                if ($m.Success) { $exePath = $m.Groups[1].Value } else { $exePath = $trimmed }
            }
            if (-not [string]::IsNullOrWhiteSpace($exePath) -and (Test-Path -LiteralPath $exePath)) {
                return $exePath
            }
        }
    }
    return $null
}

$alt = Test-AlternativeBrowserInstalled
if ([string]::IsNullOrWhiteSpace($alt)) {
    $msg = 'No alternative browser found. Aborting Edge uninstall and applying official debloat policies.'
    Write-OsintLog -Level WARN -Component 'edge' -Message $msg
    Set-Content -LiteralPath $flagPath -Value $msg -Encoding ASCII

    $edgePol = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'
    if (-not (Test-Path -LiteralPath $edgePol)) { New-Item -Path $edgePol -Force | Out-Null }
    foreach ($kv in @{
        'DiagnosticData'                  = 0
        'PersonalizationReportingEnabled' = 0
        'HubsSidebarEnabled'              = 0
        'ShoppingAssistantEnabled'        = 0
        'StartupBoostEnabled'             = 0
        'BackgroundModeEnabled'           = 0
        'EdgeCollectionsEnabled'          = 0
        'ShowRecommendationsEnabled'      = 0
        'HideFirstRunExperience'          = 1
    }.GetEnumerator()) {
        New-ItemProperty -LiteralPath $edgePol -Name $kv.Key -PropertyType DWord -Value $kv.Value -Force -ErrorAction SilentlyContinue | Out-Null
    }
    exit 0
}

Write-OsintLog -Component 'edge' -Message ("Alternative browser detected: {0}. Uninstalling Edge (WebView2 preserved)." -f $alt)
$edgeDir = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application"
if (-not (Test-Path -LiteralPath $edgeDir)) { exit 0 }
$setupExe = Get-ChildItem -Path $edgeDir -Filter 'setup.exe' -Recurse -ErrorAction SilentlyContinue |
    Where-Object { $_.Directory.Name -eq 'Installer' } |
    Sort-Object -Property FullName -Descending | Select-Object -First 1
if ($null -eq $setupExe) { exit 0 }
$proc = Start-Process -FilePath $setupExe.FullName -ArgumentList '--uninstall', '--system-level', '--verbose-logging', '--force-uninstall' -Wait -PassThru -WindowStyle Hidden
Write-OsintLog -Level OK -Component 'edge' -Message ("Edge uninstall exited with code {0}." -f $proc.ExitCode)
exit 0
