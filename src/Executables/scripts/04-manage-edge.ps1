# GulOS Playbook - 04 Microsoft Edge Manager
# Safe In-Place: aborts removal safely if no alternative browser is detected.
# Edge WebView2 Runtime is ALWAYS preserved.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Remove')]
    [string]$Action
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-GulOSDirs
$flagPath = Join-Path $script:GulOSLogsDir 'edge-removal-skipped.flag'
if (Test-Path -LiteralPath $flagPath) {
    Remove-Item -LiteralPath $flagPath -Force -ErrorAction SilentlyContinue
}

function Test-AlternativeBrowserInstalled {
    $candidates = @(
        "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
        "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
        "$env:ProgramFiles\Mozilla Firefox\firefox.exe",
        "${env:ProgramFiles(x86)}\Mozilla Firefox\firefox.exe",
        "$env:ProgramFiles\BraveSoftware\Brave-Browser\Application\brave.exe",
        "${env:ProgramFiles(x86)}\BraveSoftware\Brave-Browser\Application\brave.exe",
        "$env:ProgramFiles\Vivaldi\Application\vivaldi.exe",
        "$env:ProgramFiles\Opera\opera.exe",
        "$env:ProgramFiles\Opera GX\opera.exe",
        "$env:ProgramFiles\LibreWolf\librewolf.exe",
        "$env:ProgramFiles\Floorp\floorp.exe",
        "$env:ProgramFiles\Zen Browser\zen.exe",
        "$env:ProgramFiles\Chromium\Application\chrome.exe"
    )

    foreach ($exe in $candidates) {
        if (-not [string]::IsNullOrWhiteSpace($exe) -and (Test-Path -LiteralPath $exe)) {
            return $exe
        }
    }

    # Check per-user AppData installs for all profiles under C:\Users
    $userDirs = Get-ChildItem -Path "$env:SystemDrive\Users" -Directory -ErrorAction SilentlyContinue
    $perUserSuffixes = @(
        'AppData\Local\Google\Chrome\Application\chrome.exe',
        'AppData\Local\BraveSoftware\Brave-Browser\Application\brave.exe',
        'AppData\Local\Vivaldi\Application\vivaldi.exe',
        'AppData\Local\Programs\Opera\opera.exe',
        'AppData\Local\Programs\Opera GX\opera.exe',
        'AppData\Local\Chromium\Application\chrome.exe'
    )
    foreach ($u in $userDirs) {
        foreach ($suffix in $perUserSuffixes) {
            $path = Join-Path $u.FullName $suffix
            if (Test-Path -LiteralPath $path) {
                return $path
            }
        }
    }

    # Check StartMenuInternet registration (HKLM + interactive user HKU) excluding Edge variants and IE
    $smiRoots = @('HKLM:\SOFTWARE\Clients\StartMenuInternet')
    $interactiveSid = Get-InteractiveUserSid
    if (-not [string]::IsNullOrWhiteSpace($interactiveSid)) {
        $smiRoots += ("Registry::HKEY_USERS\{0}\Software\Clients\StartMenuInternet" -f $interactiveSid)
    }
    foreach ($smiRoot in $smiRoots) {
        if (-not (Test-Path -LiteralPath $smiRoot)) { continue }
        $smiKeys = Get-ChildItem -LiteralPath $smiRoot -ErrorAction SilentlyContinue
        foreach ($key in $smiKeys) {
            if ($key.PSChildName -match '^(?i)(IEXPLORE\.EXE|Microsoft Edge.*)$') { continue }
            $cmdPath = Join-Path $key.PSPath 'shell\open\command'
            if (-not (Test-Path -LiteralPath $cmdPath)) { continue }
            $cmdVal = (Get-ItemProperty -LiteralPath $cmdPath -ErrorAction SilentlyContinue).'(default)'
            if ([string]::IsNullOrWhiteSpace($cmdVal)) { continue }

            # Extract executable path from quoted or unquoted command string and verify it exists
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

$altBrowser = Test-AlternativeBrowserInstalled
if ([string]::IsNullOrWhiteSpace($altBrowser)) {
    $msg = 'No alternative browser detected. Aborting Microsoft Edge uninstall to keep the system usable. Applying debloat policies instead.'
    Write-GulOSLog -Level WARN -Component 'edge' -Message $msg
    Set-Content -LiteralPath $flagPath -Value $msg -Encoding ASCII

    # Safe fallback: apply core Edge debloat policies
    $edgePol = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'
    if (-not (Test-Path -LiteralPath $edgePol)) {
        New-Item -Path $edgePol -Force | Out-Null
    }
    $defaults = @{
        'DiagnosticData'                  = 0
        'PersonalizationReportingEnabled' = 0
        'HubsSidebarEnabled'              = 0
        'ShoppingAssistantEnabled'        = 0
        'StartupBoostEnabled'             = 0
        'BackgroundModeEnabled'           = 0
        'EdgeCollectionsEnabled'          = 0
        'NewTabPageHideDefaultTopSites'   = 1
        'ShowRecommendationsEnabled'      = 0
        'HideFirstRunExperience'          = 1
    }
    foreach ($name in $defaults.Keys) {
        New-ItemProperty -LiteralPath $edgePol -Name $name -PropertyType DWord -Value $defaults[$name] -Force -ErrorAction SilentlyContinue | Out-Null
    }
    exit 0
}

Write-GulOSLog -Component 'edge' -Message ("Alternative browser detected: {0}. Proceeding with Edge uninstall (WebView2 preserved)." -f $altBrowser)

$edgeAppDir = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application"
if (-not (Test-Path -LiteralPath $edgeAppDir)) {
    Write-GulOSLog -Level INFO -Component 'edge' -Message 'Microsoft Edge is not installed.'
    exit 0
}

$setupExe = Get-ChildItem -Path $edgeAppDir -Filter 'setup.exe' -Recurse -ErrorAction SilentlyContinue |
    Where-Object { $_.Directory.Name -eq 'Installer' } |
    Sort-Object -Property FullName -Descending |
    Select-Object -First 1

if ($null -eq $setupExe) {
    Write-GulOSLog -Level WARN -Component 'edge' -Message 'Edge Installer setup.exe not found. Skipping uninstall.'
    exit 0
}

try {
    $proc = Start-Process -FilePath $setupExe.FullName -ArgumentList '--uninstall', '--system-level', '--verbose-logging', '--force-uninstall' -Wait -PassThru -WindowStyle Hidden
    Write-GulOSLog -Level OK -Component 'edge' -Message ("Edge uninstall exited with code {0}. WebView2 left untouched." -f $proc.ExitCode)
} catch {
    Write-GulOSLog -Level WARN -Component 'edge' -Message ("Edge uninstall failed: {0}" -f $_.Exception.Message)
}

exit 0
