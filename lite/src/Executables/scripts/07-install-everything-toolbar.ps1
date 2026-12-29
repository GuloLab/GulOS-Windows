# GulOS Lite - 07 Optional EverythingToolbar Installation
# Installs voidtools.Everything and srwi.EverythingToolbar.Launcher via winget.
# Never disables WSearch. Writes installed/skipped safeguard flag for install-report.txt.

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-GulOSDirs
Repair-CurrentUserEnvironment

$skipFlag = Join-Path $script:GulOSLogsDir 'everything-toolbar-skipped.flag'
$okFlag = Join-Path $script:GulOSLogsDir 'everything-toolbar-installed.flag'

$wingetExe = Find-WingetExe
if ([string]::IsNullOrWhiteSpace($wingetExe)) {
    $msg = 'winget.exe is unavailable (common on fresh Win10 22H2); EverythingToolbar skipped.'
    [System.IO.File]::WriteAllText($skipFlag, $msg, (New-Object System.Text.UTF8Encoding($false)))
    Write-GulOSLog -Level WARN -Component 'everything' -Message $msg
    exit 0
}

$rcEv = Invoke-WingetInstallPackage -WingetPath $wingetExe -PackageId 'voidtools.Everything' -DisplayName 'Everything' -Component 'everything'
$rcTb = Invoke-WingetInstallPackage -WingetPath $wingetExe -PackageId 'srwi.EverythingToolbar.Launcher' -DisplayName 'EverythingToolbar' -Component 'everything'

if ($rcEv -ne 0 -or $rcTb -ne 0) {
    $msg = ("Everything ({0}) or EverythingToolbar ({1}) install incomplete; Windows Search box kept." -f $rcEv, $rcTb)
    [System.IO.File]::WriteAllText($skipFlag, $msg, (New-Object System.Text.UTF8Encoding($false)))
    Write-GulOSLog -Level WARN -Component 'everything' -Message $msg
    exit 0
}

$sid = Get-InteractiveUserSid
if (-not [string]::IsNullOrWhiteSpace($sid)) {
    try {
        $searchKey = "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\CurrentVersion\Search"
        if (-not (Test-Path -LiteralPath $searchKey)) { New-Item -Path $searchKey -Force | Out-Null }
        New-ItemProperty -LiteralPath $searchKey -Name 'SearchboxTaskbarMode' -PropertyType DWord -Value 0 -Force | Out-Null
    } catch { }
}

if (Test-Path -LiteralPath $skipFlag) { Remove-Item -LiteralPath $skipFlag -Force -ErrorAction SilentlyContinue }
[System.IO.File]::WriteAllText($okFlag, 'voidtools.Everything and srwi.EverythingToolbar.Launcher installed.', (New-Object System.Text.UTF8Encoding($false)))
Write-GulOSLog -Level OK -Component 'everything' -Message 'EverythingToolbar installed cleanly (WSearch preserved).'
exit 0
