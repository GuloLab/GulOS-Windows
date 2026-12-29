# GulOS Lite - 04 Safe Microsoft Edge Removal
# Only uninstalls Edge when at least one alternative browser is detected on disk.

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-GulOSDirs
$flagPath = Join-Path $script:GulOSLogsDir 'edge-removal-skipped.flag'

$altPaths = @(
    "$env:ProgramFiles\Mozilla Firefox\firefox.exe",
    "${env:ProgramFiles(x86)}\Mozilla Firefox\firefox.exe",
    "$env:ProgramFiles\BraveSoftware\Brave-Browser\Application\brave.exe",
    "${env:ProgramFiles(x86)}\BraveSoftware\Brave-Browser\Application\brave.exe",
    "$env:ProgramFiles\LibreWolf\librewolf.exe",
    "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
    "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe"
)

$foundAlt = $altPaths | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (-not $foundAlt) {
    $sid = Get-InteractiveUserSid
    if (-not [string]::IsNullOrWhiteSpace($sid)) {
        $profPath = (Get-ItemProperty -LiteralPath "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\$sid" -Name 'ProfileImagePath' -ErrorAction SilentlyContinue).ProfileImagePath
        if ($profPath) {
            $userAlts = @(
                (Join-Path $profPath 'AppData\Local\BraveSoftware\Brave-Browser\Application\brave.exe'),
                (Join-Path $profPath 'AppData\Local\Google\Chrome\Application\chrome.exe'),
                (Join-Path $profPath 'AppData\Local\Mozilla Firefox\firefox.exe')
            )
            $foundAlt = $userAlts | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
        }
    }
}

if (-not $foundAlt) {
    $msg = 'No alternative browser detected; Microsoft Edge was kept for safety.'
    [System.IO.File]::WriteAllText($flagPath, $msg, (New-Object System.Text.UTF8Encoding($false)))
    Write-GulOSLog -Level WARN -Component 'edge' -Message $msg
    exit 0
}

$edgeExe = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
if (-not (Test-Path -LiteralPath $edgeExe)) {
    Write-GulOSLog -Level INFO -Component 'edge' -Message 'Microsoft Edge is already absent.'
    exit 0
}

$appRoot = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application"
$setupExe = Get-ChildItem -Path $appRoot -Filter 'setup.exe' -Recurse -ErrorAction SilentlyContinue |
    Where-Object { $_.DirectoryName -match '\\Installer$' } |
    Sort-Object -Property FullName -Descending |
    Select-Object -First 1

if ($null -eq $setupExe) {
    $msg = 'Edge setup.exe not found; Microsoft Edge was kept.'
    [System.IO.File]::WriteAllText($flagPath, $msg, (New-Object System.Text.UTF8Encoding($false)))
    Write-GulOSLog -Level WARN -Component 'edge' -Message $msg
    exit 0
}

Write-GulOSLog -Component 'edge' -Message ("Removing Microsoft Edge (alternative found: {0})..." -f $foundAlt)
try {
    Start-Process -FilePath $setupExe.FullName -ArgumentList '--uninstall', '--system-level', '--verbose-logging', '--force-uninstall' -Wait -WindowStyle Hidden
} catch {
    Write-GulOSLog -Level WARN -Component 'edge' -Message ("Edge uninstaller threw: {0}" -f $_.Exception.Message)
}

if (-not (Test-Path -LiteralPath $edgeExe)) {
    if (Test-Path -LiteralPath $flagPath) { Remove-Item -LiteralPath $flagPath -Force -ErrorAction SilentlyContinue }
    Write-GulOSLog -Level OK -Component 'edge' -Message 'Microsoft Edge removed and verified absent.'
} else {
    $msg = 'msedge.exe is still present after uninstall attempt (regional protection or pending reboot).'
    [System.IO.File]::WriteAllText($flagPath, $msg, (New-Object System.Text.UTF8Encoding($false)))
    Write-GulOSLog -Level WARN -Component 'edge' -Message $msg
}
exit 0
