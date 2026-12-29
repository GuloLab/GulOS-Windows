# GulOS Lite - 08 Post-Install & Toolkit Deployment
# Deploys GulOS Lite Toolkit, creates Start Menu and Public Desktop shortcuts, writes install-report.txt.

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-GulOSDirs
Write-GulOSLog -Component 'postinstall' -Message 'Deploying GulOS Lite Toolkit...'

$execRoot = Split-Path -Path $scriptDir -Parent
$toolkitSrc = Join-Path $execRoot 'GulOS-Lite-Toolkit'
$assetsSrc = Join-Path $execRoot 'GulOS-Lite-Assets'
$assetsDest = Join-Path $script:GulOSRoot 'Assets'

if (Test-Path -LiteralPath $assetsSrc) {
    if (-not (Test-Path -LiteralPath $assetsDest)) {
        New-Item -ItemType Directory -Path $assetsDest -Force | Out-Null
    }
    Get-ChildItem -LiteralPath $assetsSrc -Force | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination $assetsDest -Force
    }
    Write-GulOSLog -Level OK -Component 'postinstall' -Message ("Assets ensured at: {0}" -f $assetsDest)
}

if (Test-Path -LiteralPath $toolkitSrc) {
    try {
        Get-ChildItem -LiteralPath $toolkitSrc -Force | ForEach-Object {
            Copy-Item -LiteralPath $_.FullName -Destination $script:GulOSToolkitDir -Recurse -Force -ErrorAction Stop
        }
        Write-GulOSLog -Level OK -Component 'postinstall' -Message ("Toolkit installed to: {0}" -f $script:GulOSToolkitDir)
    } catch {
        Write-GulOSLog -Level WARN -Component 'postinstall' -Message ("Toolkit copy incomplete: {0}" -f $_.Exception.Message)
    }
} else {
    Write-GulOSLog -Level WARN -Component 'postinstall' -Message ("Toolkit source folder not found: {0}" -f $toolkitSrc)
}

# Create Start Menu and Public Desktop silent NoConsole VBS shortcuts
try {
    $startMenuDir = 'C:\ProgramData\Microsoft\Windows\Start Menu\Programs\GulOS Lite Toolkit'
    if (-not (Test-Path -LiteralPath $startMenuDir)) {
        New-Item -ItemType Directory -Path $startMenuDir -Force | Out-Null
    }
    $desktopDir = [Environment]::GetFolderPath('CommonDesktopDirectory')
    if ([string]::IsNullOrWhiteSpace($desktopDir)) {
        $desktopDir = 'C:\Users\Public\Desktop'
    }
    if (-not (Test-Path -LiteralPath $desktopDir)) {
        New-Item -ItemType Directory -Path $desktopDir -Force | Out-Null
    }
    $vbsPath = Join-Path $script:GulOSToolkitDir 'Launch-Lite-Toolkit.vbs'
    $wscriptPath = Join-Path $env:SystemRoot 'System32\wscript.exe'
    $iconPath = Join-Path $assetsDest 'icon.ico'
    $wsh = New-Object -ComObject WScript.Shell
    foreach ($shortcutPath in @(
        (Join-Path $startMenuDir 'GulOS Lite Toolkit.lnk'),
        (Join-Path $desktopDir 'GulOS Lite Toolkit.lnk')
    )) {
        $sc = $wsh.CreateShortcut($shortcutPath)
        $sc.TargetPath = $wscriptPath
        $sc.Arguments = ('//B //NoLogo "{0}"' -f $vbsPath)
        $sc.WorkingDirectory = $script:GulOSToolkitDir
        $sc.Description = 'GulOS Lite Toolkit: storage, visuals, services, audit and baseline restore'
        if (Test-Path -LiteralPath $iconPath) {
            $sc.IconLocation = ("{0},0" -f $iconPath)
        }
        $sc.Save()
        Write-GulOSLog -Level OK -Component 'postinstall' -Message ("Shortcut created: {0}" -f $shortcutPath)
    }
} catch {
    Write-GulOSLog -Level WARN -Component 'postinstall' -Message ("Shortcut creation failed: {0}" -f $_.Exception.Message)
}

# Post-install audit
$auditScript = Join-Path $script:GulOSToolkitDir 'Audit-System.ps1'
$beforeJson = Join-Path $script:GulOSLogsDir 'before.json'
$afterJson = Join-Path $script:GulOSLogsDir 'after.json'
$afterData = $null
$beforeData = $null

if (Test-Path -LiteralPath $auditScript) {
    try {
        & $auditScript -OutputPath $afterJson -Quiet -NoPrompt
        if (Test-Path -LiteralPath $afterJson) {
            $afterData = Get-Content -LiteralPath $afterJson -Raw -Encoding UTF8 | ConvertFrom-Json
        }
        if (Test-Path -LiteralPath $beforeJson) {
            $beforeData = Get-Content -LiteralPath $beforeJson -Raw -Encoding UTF8 | ConvertFrom-Json
        }
        Write-GulOSLog -Level OK -Component 'postinstall' -Message ("Post-install audit saved: {0}" -f $afterJson)
    } catch {
        Write-GulOSLog -Level WARN -Component 'postinstall' -Message ("Post-install audit failed: {0}" -f $_.Exception.Message)
    }
}

$reportPath = Join-Path $script:GulOSLogsDir 'install-report.txt'
$lines = New-Object System.Collections.Generic.List[string]
$lines.Add('============================================================')
$lines.Add("  GulOS Lite Playbook $script:GulOSVersion - Installation Report")
$lines.Add('  GitHub: https://github.com/GuloLab/GulOS-Windows')
$lines.Add('============================================================')
$lines.Add(("Generated : {0}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')))
$lines.Add(("Baseline  : {0}" -f $script:GulOSBaselineDir))
$lines.Add(("Toolkit   : {0}" -f $script:GulOSToolkitDir))
$lines.Add(("Log file  : {0}" -f $script:GulOSInstallLog))
$lines.Add('')

$edgeFlag = Join-Path $script:GulOSLogsDir 'edge-removal-skipped.flag'
if (Test-Path -LiteralPath $edgeFlag) {
    $lines.Add('[WARNING] Microsoft Edge was NOT removed:')
    $lines.Add(('  ' + (Get-Content -LiteralPath $edgeFlag -Raw).Trim()))
    $lines.Add('')
}

$evSkippedFlag = Join-Path $script:GulOSLogsDir 'everything-toolbar-skipped.flag'
if (Test-Path -LiteralPath $evSkippedFlag) {
    $lines.Add('[WARNING] EverythingToolbar setup was SKIPPED:')
    $lines.Add(('  ' + (Get-Content -LiteralPath $evSkippedFlag -Raw).Trim()))
    $lines.Add('')
}

if ($null -ne $afterData) {
    $lines.Add(('OS / Build              : {0} (Build {1})' -f $afterData.OS.Caption, $afterData.OS.BuildNumber))
    $lines.Add(('Defender Real-Time      : {0}' -f $afterData.Security.DefenderRealTimeEnabled))
    $lines.Add(('Defender Antivirus      : {0}' -f $afterData.Security.DefenderAntivirusEnabled))
    $lines.Add(('Firewall (Dom/Priv/Pub) : {0} / {1} / {2}' -f $afterData.Security.FirewallDomain, $afterData.Security.FirewallPrivate, $afterData.Security.FirewallPublic))
    $lines.Add(('UAC Enabled             : {0}' -f $afterData.Security.UACEnabled))
    $lines.Add(('VBS Status              : {0} (Reg Enabled={1})' -f $afterData.Security.VBSStatus, $afterData.Security.VBSRegEnabled))
    $lines.Add(('HVCI Reg Enabled        : {0}' -f $afterData.Security.HVCIRegEnabled))
    $lines.Add(('CompactOS               : {0}' -f $afterData.Storage.CompactOS))
    $lines.Add(('Hibernation Enabled     : {0}' -f $afterData.Storage.Hibernation))
    $lines.Add(('System Drive Free (GB)  : {0}' -f $afterData.Storage.DiskFreeGB))
    $lines.Add('')

    if ($afterData.Security.DefenderRealTimeEnabled -eq $false) {
        $lines.Add('[ACTION REQUIRED]')
        $lines.Add('  Windows Defender Real-Time Protection is currently OFF.')
        $lines.Add('  Re-enable it now in Windows Security -> Virus & threat protection.')
        $lines.Add('')
    }

    if ($null -ne $beforeData) {
        $lines.Add('--- Before vs After Summary ---')
        $lines.Add(('  Process count   : {0} -> {1}' -f $beforeData.Performance.ProcessCount, $afterData.Performance.ProcessCount))
        $lines.Add(('  RAM used (MB)   : {0} -> {1}' -f $beforeData.Performance.UsedRamMB, $afterData.Performance.UsedRamMB))
        $lines.Add(('  C: free (GB)    : {0} -> {1}' -f $beforeData.Storage.DiskFreeGB, $afterData.Storage.DiskFreeGB))
        $lines.Add(('  CompactOS       : {0} -> {1}' -f $beforeData.Storage.CompactOS, $afterData.Storage.CompactOS))
        $lines.Add(('  Hibernation     : {0} -> {1}' -f $beforeData.Storage.Hibernation, $afterData.Storage.Hibernation))
        $lines.Add('')
    }
}

$lines.Add('Next steps:')
$lines.Add('  1. Restart Windows once after AME Wizard finishes.')
$lines.Add('  2. Verify Windows Defender Real-Time Protection is ON.')
$lines.Add('  3. Launch "GulOS Lite Toolkit" from the Desktop or Start Menu.')

[System.IO.File]::WriteAllText($reportPath, ($lines -join "`r`n"), (New-Object System.Text.UTF8Encoding($false)))
Write-GulOSLog -Level OK -Component 'postinstall' -Message ("Install report written: {0}" -f $reportPath)
Write-GulOSLog -Level OK -Component 'postinstall' -Message "=== GulOS Lite Playbook $script:GulOSVersion complete ==="
exit 0
