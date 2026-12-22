# GulOS OSINT - 07 Post-Install, Assets & Complete Toolkit Deployment

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-OsintDirs
$execRoot = Split-Path -Path $scriptDir -Parent

# Deploy assets (icon.ico, theme.json, lang.txt)
$assetsSrc = Join-Path $execRoot 'GulOS-OSINT-Assets'
if (Test-Path -LiteralPath $assetsSrc) {
    Get-ChildItem -LiteralPath $assetsSrc -Force | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination $script:OsintAssetsDir -Force
    }
    Write-OsintLog -Level OK -Component 'postinstall' -Message ("Assets deployed to: {0}" -f $script:OsintAssetsDir)
}

# Deploy Toolkit
$toolkitSrc = Join-Path $execRoot 'GulOS-OSINT-Toolkit'
if (Test-Path -LiteralPath $toolkitSrc) {
    Get-ChildItem -LiteralPath $toolkitSrc -Force | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination $script:OsintToolkitDir -Force -Recurse
    }
    Write-OsintLog -Level OK -Component 'postinstall' -Message ("Toolkit deployed to: {0}" -f $script:OsintToolkitDir)
}

# Create Start Menu and Public Desktop shortcuts (silent VBS launcher)
try {
    $smDir = 'C:\ProgramData\Microsoft\Windows\Start Menu\Programs\GulOS OSINT Toolkit'
    if (-not (Test-Path -LiteralPath $smDir)) { New-Item -ItemType Directory -Path $smDir -Force | Out-Null }
    $desktopDir = [Environment]::GetFolderPath('CommonDesktopDirectory')
    if ([string]::IsNullOrWhiteSpace($desktopDir)) { $desktopDir = 'C:\Users\Public\Desktop' }
    if (-not (Test-Path -LiteralPath $desktopDir)) { New-Item -ItemType Directory -Path $desktopDir -Force | Out-Null }
    $wsh = New-Object -ComObject WScript.Shell
    $vbsPath = Join-Path $script:OsintToolkitDir 'Launch-OSINT-Toolkit.vbs'
    $wscriptPath = Join-Path $env:SystemRoot 'System32\wscript.exe'
    $ico = Join-Path $script:OsintAssetsDir 'icon.ico'
    foreach ($lnk in @(
        (Join-Path $smDir 'GulOS OSINT Toolkit.lnk'),
        (Join-Path $desktopDir 'GulOS OSINT Toolkit.lnk')
    )) {
        $sc = $wsh.CreateShortcut($lnk)
        $sc.TargetPath = $wscriptPath
        $sc.Arguments = ('//B //NoLogo "{0}"' -f $vbsPath)
        $sc.WorkingDirectory = $script:OsintToolkitDir
        $sc.Description = 'GulOS OSINT OPSEC, MAC spoofing, Kill-Switch, Metadata & Case Toolkit'
        if (Test-Path -LiteralPath $ico) { $sc.IconLocation = ("{0},0" -f $ico) }
        $sc.Save()
        Write-OsintLog -Level OK -Component 'postinstall' -Message ("Shortcut created: {0}" -f $lnk)
    }
} catch {
    Write-OsintLog -Level WARN -Component 'postinstall' -Message ("Shortcut failed: {0}" -f $_.Exception.Message)
}

# Run offline post-install OPSEC audit
$leakScript = Join-Path $script:OsintToolkitDir 'Check-OpsecLeaks.ps1'
$afterJson = Join-Path $script:OsintLogsDir 'after.json'
$afterData = $null
if (Test-Path -LiteralPath $leakScript) {
    try {
        & $leakScript -OutputPath $afterJson -Quiet -NoPrompt
        if (Test-Path -LiteralPath $afterJson) {
            $afterData = Get-Content -LiteralPath $afterJson -Raw | ConvertFrom-Json
        }
    } catch { }
}

# Write install report
$reportPath = Join-Path $script:OsintLogsDir 'install-report.txt'
$lines = New-Object System.Collections.Generic.List[string]
$lines.Add('============================================================')
$lines.Add('  GulOS OSINT Playbook v0.2.0 - Installation Report')
$lines.Add('  GitHub: https://github.com/GuloLab/GulOS-OSINT')
$lines.Add('============================================================')
$lines.Add(("Generated : {0}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')))
$lines.Add(("Baseline  : {0}" -f $script:OsintBaselineDir))
$lines.Add(("Toolkit   : {0}" -f $script:OsintToolkitDir))
$lines.Add(("Log file  : {0}" -f $script:OsintInstallLog))
$lines.Add('')

if ($null -ne $afterData) {
    $lines.Add(('OS / Build              : {0} (Build {1})' -f $afterData.OS.Caption, $afterData.OS.BuildNumber))
    $lines.Add(('Defender Real-Time      : {0}' -f $afterData.Security.DefenderRealTimeEnabled))
    $lines.Add(('Firewall (Dom/Priv/Pub) : {0} / {1} / {2}' -f $afterData.Security.FirewallDomain, $afterData.Security.FirewallPrivate, $afterData.Security.FirewallPublic))
    $lines.Add(('VBS Status              : {0}' -f $afterData.Security.VBSStatus))
    $lines.Add(('Timezone                : {0}' -f $afterData.Opsec.TimezoneId))
    $lines.Add(('Kill-Switch Rules       : {0}' -f $afterData.Opsec.KillSwitchRuleCount))
    $lines.Add('')
    if ($afterData.Security.DefenderRealTimeEnabled -eq $false) {
        $lines.Add('[ACTION REQUIRED] Re-enable Windows Defender Real-Time Protection after reboot!')
        $lines.Add('')
    }
}

$edgeFlag = Join-Path $script:OsintLogsDir 'edge-removal-skipped.flag'
if (Test-Path -LiteralPath $edgeFlag) {
    $lines.Add('[WARNING] Edge uninstall skipped: ' + (Get-Content -LiteralPath $edgeFlag -Raw).Trim())
    $lines.Add('')
}

$lines.Add('REMINDER: For high-risk OSINT, use a disposable VM, Whonix, or Tails.')
[System.IO.File]::WriteAllText($reportPath, ($lines -join "`r`n"), (New-Object System.Text.UTF8Encoding($false)))
Write-OsintLog -Level OK -Component 'postinstall' -Message '=== GulOS OSINT v0.2.0 complete ==='
exit 0
