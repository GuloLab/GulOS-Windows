# GulOS OSINT - Plug-and-Play WinForms GUI Toolkit (loads theme.json)
# PowerShell 5.1 strict, pure ASCII. Localized strings loaded from UTF-8 JSON.

param(
    [switch]$SelfTest
)

$ErrorActionPreference = 'Continue'
$toolkitDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
$osintRoot = 'C:\ProgramData\GulOS-OSINT'
$assetsDir = Join-Path $osintRoot 'Assets'
$casesDir = 'C:\OSINT-Cases'
$langFile = Join-Path $assetsDir 'lang.txt'

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

function Get-ThemePath {
    $installed = Join-Path $assetsDir 'theme.json'
    if (Test-Path -LiteralPath $installed) { return $installed }
    return (Join-Path (Split-Path -Path $toolkitDir -Parent) 'GulOS-OSINT-Assets\theme.json')
}

function Load-ThemeColors {
    $tp = Get-ThemePath
    if (-not (Test-Path -LiteralPath $tp)) {
        throw ("theme.json not found: {0}" -f $tp)
    }
    $t = Get-Content -LiteralPath $tp -Raw -Encoding UTF8 | ConvertFrom-Json
    return @{
        Name            = [string]$t.name
        Status          = [string]$t.status
        BgNight         = [System.Drawing.ColorTranslator]::FromHtml([string]$t.bgNight)
        PanelDark       = [System.Drawing.ColorTranslator]::FromHtml([string]$t.panelDark)
        BtnSlate        = [System.Drawing.ColorTranslator]::FromHtml([string]$t.btnSlate)
        BtnHover        = [System.Drawing.ColorTranslator]::FromHtml([string]$t.btnHover)
        Accent          = [System.Drawing.ColorTranslator]::FromHtml([string]$t.accent)
        AccentSecondary = [System.Drawing.ColorTranslator]::FromHtml([string]$t.accentSecondary)
        TextPrimary     = [System.Drawing.ColorTranslator]::FromHtml([string]$t.textPrimary)
        TextMuted       = [System.Drawing.ColorTranslator]::FromHtml([string]$t.textMuted)
    }
}

function Get-ToolkitLanguage {
    if (Test-Path -LiteralPath $langFile) {
        $raw = (Get-Content -LiteralPath $langFile -Raw -ErrorAction SilentlyContinue).Trim().ToLowerInvariant()
        if ($raw -in @('en', 'fr')) { return $raw }
    }
    try {
        $ui = (Get-UICulture).TwoLetterISOLanguageName.ToLowerInvariant()
        if ($ui -eq 'fr') { return 'fr' }
    } catch { }
    return 'en'
}

function Load-ToolkitStrings {
    param([string]$Lang)
    $p = Join-Path $toolkitDir ("strings-{0}.json" -f $Lang)
    if (-not (Test-Path -LiteralPath $p)) { $p = Join-Path $toolkitDir 'strings-en.json' }
    return (Get-Content -LiteralPath $p -Raw -Encoding UTF8 | ConvertFrom-Json)
}

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $pr = New-Object Security.Principal.WindowsPrincipal($id)
    return $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

$palette = Load-ThemeColors

if ($SelfTest) {
    $en = Load-ToolkitStrings -Lang 'en'
    $fr = Load-ToolkitStrings -Lang 'fr'
    $enK = @($en.PSObject.Properties.Name | Sort-Object)
    $frK = @($fr.PSObject.Properties.Name | Sort-Object)
    $diff = @(Compare-Object -ReferenceObject $enK -DifferenceObject $frK)
    if ($diff.Count -gt 0) {
        Write-Error 'GUI SelfTest failed: strings-en.json / strings-fr.json parity mismatch'
        exit 1
    }
    Write-Output ("OSINT GUI SelfTest OK ({0} keys, theme='{1}', WinForms loaded)." -f $enK.Count, $palette.Name)
    exit 0
}

function Start-Tool {
    param([string]$ScriptName, [string]$ExtraArgs = '')
    $sp = Join-Path $toolkitDir $ScriptName
    if (-not (Test-Path -LiteralPath $sp)) { return }
    $argLine = ('-NoProfile -ExecutionPolicy Bypass -File "{0}"' -f $sp)
    if (-not [string]::IsNullOrWhiteSpace($ExtraArgs)) { $argLine = "$argLine $ExtraArgs" }
    Start-Process -FilePath 'powershell.exe' -ArgumentList $argLine
}

function Get-QuickStatus {
    $build = '?'; $def = '?'; $tz = '?'; $ks = 'OFF'; $vpn = 'NO'
    try { $build = [string](Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).BuildNumber } catch { }
    try { $def = if ((Get-MpComputerStatus -ErrorAction Stop).RealTimeProtectionEnabled) { 'ON' } else { 'OFF' } } catch { }
    try { $tz = (Get-TimeZone -ErrorAction Stop).Id } catch { }
    try {
        $ksRules = @(Get-NetFirewallRule -DisplayName 'GulOS-OSINT-KS-*' -ErrorAction SilentlyContinue)
        $ks = if ($ksRules.Count -gt 0) { 'ON' } else { 'OFF' }
    } catch { }
    try {
        $vpnUp = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object {
            $_.Status -eq 'Up' -and ($_.Name -match '(?i)(WireGuard|Mullvad|Proton|OpenVPN|TAP|TUN|Wintun|NordLynx)' -or $_.InterfaceDescription -match '(?i)(WireGuard|Mullvad|TAP|TUN|Wintun)')
        })
        $vpn = if ($vpnUp.Count -gt 0) { 'YES' } else { 'NO' }
    } catch { }
    return @{ Build = $build; Def = $def; TZ = $tz; KS = $ks; VPN = $vpn }
}

$script:currentLang = Get-ToolkitLanguage
$script:str = Load-ToolkitStrings -Lang $script:currentLang
$script:quick = @{ Build = '...'; Def = '...'; TZ = '...'; KS = '...'; VPN = '...' }
$isAdmin = Test-Admin

[System.Windows.Forms.Application]::EnableVisualStyles()

$form = New-Object System.Windows.Forms.Form
$form.Size = New-Object System.Drawing.Size(960, 606)
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedSingle'
$form.MaximizeBox = $false
$form.BackColor = $palette.BgNight
$form.ForeColor = $palette.TextPrimary
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9.2)

$iconPath = Join-Path $assetsDir 'icon.ico'
if (-not (Test-Path -LiteralPath $iconPath)) {
    $iconPath = Join-Path (Split-Path -Path $toolkitDir -Parent) 'GulOS-OSINT-Assets\icon.ico'
}
if (Test-Path -LiteralPath $iconPath) {
    try { $form.Icon = New-Object System.Drawing.Icon($iconPath) } catch { }
}

# Header
$header = New-Object System.Windows.Forms.Panel
$header.Location = New-Object System.Drawing.Point(0, 0)
$header.Size = New-Object System.Drawing.Size(960, 88)
$header.BackColor = $palette.PanelDark
$form.Controls.Add($header)

$bar = New-Object System.Windows.Forms.Panel
$bar.Location = New-Object System.Drawing.Point(0, 85)
$bar.Size = New-Object System.Drawing.Size(960, 3)
$bar.BackColor = $palette.Accent
$header.Controls.Add($bar)

$lblTitle = New-Object System.Windows.Forms.Label
$lblTitle.Location = New-Object System.Drawing.Point(22, 14)
$lblTitle.Size = New-Object System.Drawing.Size(900, 30)
$lblTitle.Font = New-Object System.Drawing.Font('Segoe UI', 15, [System.Drawing.FontStyle]::Bold)
$lblTitle.ForeColor = $palette.TextPrimary
$header.Controls.Add($lblTitle)

$lblSub = New-Object System.Windows.Forms.Label
$lblSub.Location = New-Object System.Drawing.Point(24, 48)
$lblSub.Size = New-Object System.Drawing.Size(900, 24)
$lblSub.ForeColor = $palette.AccentSecondary
$header.Controls.Add($lblSub)

# Status strip
$strip = New-Object System.Windows.Forms.Panel
$strip.Location = New-Object System.Drawing.Point(22, 104)
$strip.Size = New-Object System.Drawing.Size(902, 34)
$strip.BackColor = $palette.PanelDark
$form.Controls.Add($strip)

$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.Location = New-Object System.Drawing.Point(12, 8)
$lblStatus.Size = New-Object System.Drawing.Size(790, 20)
$lblStatus.ForeColor = $palette.TextMuted
$strip.Controls.Add($lblStatus)

$btnRefresh = New-Object System.Windows.Forms.Button
$btnRefresh.Location = New-Object System.Drawing.Point(808, 4)
$btnRefresh.Size = New-Object System.Drawing.Size(86, 26)
$btnRefresh.FlatStyle = 'Flat'
$btnRefresh.FlatAppearance.BorderColor = $palette.BtnHover
$btnRefresh.BackColor = $palette.BtnSlate
$btnRefresh.ForeColor = $palette.TextPrimary
$btnRefresh.Font = New-Object System.Drawing.Font('Segoe UI', 8.5)
$btnRefresh.Cursor = [System.Windows.Forms.Cursors]::Hand
$strip.Controls.Add($btnRefresh)

function New-OsintBtn([int]$X, [int]$Y, [int]$W, [int]$H, [bool]$Primary = $false) {
    $b = New-Object System.Windows.Forms.Button
    $b.Location = New-Object System.Drawing.Point($X, $Y)
    $b.Size = New-Object System.Drawing.Size($W, $H)
    $b.FlatStyle = 'Flat'
    $b.FlatAppearance.BorderSize = 1
    $b.FlatAppearance.BorderColor = if ($Primary) { $palette.Accent } else { $palette.BtnHover }
    $b.BackColor = if ($Primary) { $palette.Accent } else { $palette.BtnSlate }
    $b.ForeColor = if ($Primary) { $palette.BgNight } else { $palette.TextPrimary }
    $b.Font = New-Object System.Drawing.Font('Segoe UI', 9.2, $(if ($Primary) { [System.Drawing.FontStyle]::Bold } else { [System.Drawing.FontStyle]::Regular }))
    $b.Cursor = [System.Windows.Forms.Cursors]::Hand
    return $b
}

function New-ColLabel([int]$X) {
    $l = New-Object System.Windows.Forms.Label
    $l.Location = New-Object System.Drawing.Point($X, 154)
    $l.Size = New-Object System.Drawing.Size(286, 22)
    $l.ForeColor = $palette.AccentSecondary
    $l.Font = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)
    return $l
}

$lblC1 = New-ColLabel 22;  $form.Controls.Add($lblC1)
$lblC2 = New-ColLabel 330; $form.Controls.Add($lblC2)
$lblC3 = New-ColLabel 638; $form.Controls.Add($lblC3)

# Column 1: OPSEC & Network
$bAudit   = New-OsintBtn 22 184 286 42 $true
$bOnline  = New-OsintBtn 22 234 286 42
$bMac     = New-OsintBtn 22 284 286 42
$bKs      = New-OsintBtn 22 334 286 42
$bNetH    = New-OsintBtn 22 384 286 42

# Column 2: Investigation & Data
$bCase    = New-OsintBtn 330 184 286 42 $true
$bMeta    = New-OsintBtn 330 234 286 42
$bBrowser = New-OsintBtn 330 284 286 42
$bTraces  = New-OsintBtn 330 334 286 42
$bPyEnv   = New-OsintBtn 330 384 286 42
$bApps    = New-OsintBtn 330 434 286 42

# Column 3: System & Recovery
$bTz      = New-OsintBtn 638 184 286 42
$bBrand   = New-OsintBtn 638 234 286 42
$bRestore = New-OsintBtn 638 284 286 42
$bCasesD  = New-OsintBtn 638 334 286 42
$bLogsD   = New-OsintBtn 638 384 286 42
$bDrift   = New-OsintBtn 638 434 286 42

# Footer
$bCli  = New-OsintBtn 22  496 286 40
$bLang = New-OsintBtn 330 496 286 40
$bExit = New-OsintBtn 638 496 286 40

$form.Controls.AddRange(@(
    $bAudit, $bOnline, $bMac, $bKs, $bNetH,
    $bCase, $bMeta, $bBrowser, $bTraces, $bPyEnv, $bApps,
    $bTz, $bBrand, $bRestore, $bCasesD, $bLogsD, $bDrift,
    $bCli, $bLang, $bExit
))

function Update-Text {
    $s = $script:str
    $form.Text = $s.app_title
    $lblTitle.Text = $s.app_title
    $lblSub.Text = $s.subtitle
    $role = if ($isAdmin) { $s.admin_ok } else { $s.admin_no }
    $lblStatus.Text = ("{0}: {1}  |  {2}: {3}  |  {4}: {5}  |  {6}: {7}  |  {8}: {9}  |  {10}: {11}  |  {12}" -f `
        $s.status_build, $script:quick.Build, $s.status_def, $script:quick.Def, $s.status_tz, $script:quick.TZ, `
        $s.status_ks, $script:quick.KS, $s.status_vpn, $script:quick.VPN, $s.status_lang, $script:currentLang.ToUpperInvariant(), $role)
    $lblC1.Text = $s.col_opsec
    $lblC2.Text = $s.col_case
    $lblC3.Text = $s.col_sys
    $bAudit.Text = $s.btn_audit
    $bOnline.Text = $s.btn_audit_online
    $bMac.Text = $s.btn_mac
    $bKs.Text = $s.btn_killswitch
    $bNetH.Text = $s.btn_netharden
    $bCase.Text = $s.btn_case
    $bMeta.Text = $s.btn_metadata
    $bBrowser.Text = $s.btn_browser
    $bTraces.Text = $s.btn_traces
    $bPyEnv.Text = $s.btn_pyenv
    $bApps.Text = $s.btn_apps
    $bTz.Text = $s.btn_tz
    $bBrand.Text = $s.btn_branding
    $bRestore.Text = $s.btn_restore
    $bCasesD.Text = $s.btn_cases_dir
    $bLogsD.Text = $s.btn_logs_dir
    $bDrift.Text = $s.btn_drift
    $btnRefresh.Text = $s.btn_refresh
    $bCli.Text = $s.btn_cli
    $bLang.Text = ("{0} [{1}]" -f $s.btn_lang, $script:currentLang.ToUpperInvariant())
    $bExit.Text = $s.btn_exit
}

$bAudit.Add_Click({ Start-Tool 'Check-OpsecLeaks.ps1' })
$bOnline.Add_Click({ Start-Tool 'Check-OpsecLeaks.ps1' '-OnlineCheck' })
$bMac.Add_Click({ Start-Tool 'Toggle-MacSpoof.ps1' })
$bKs.Add_Click({ Start-Tool 'Toggle-KillSwitch.ps1' })
$bNetH.Add_Click({ Start-Tool 'Toggle-NetworkHardening.ps1' })
$bCase.Add_Click({ Start-Tool 'Manage-CaseWorkspace.ps1' })
$bMeta.Add_Click({ Start-Tool 'Inspect-Metadata.ps1' })
$bBrowser.Add_Click({ Start-Tool 'New-OsintBrowserProfile.ps1' })
$bTraces.Add_Click({ Start-Tool 'Clean-OpsecTraces.ps1' })
$bPyEnv.Add_Click({ Start-Tool 'Manage-OsintPythonEnv.ps1' })
$bApps.Add_Click({ Start-Tool 'Manage-Apps.ps1' })
$bTz.Add_Click({ Start-Tool 'Toggle-TimezoneLocale.ps1' })
$bBrand.Add_Click({ Start-Tool 'Toggle-Branding.ps1' })
$bRestore.Add_Click({ Start-Tool 'Restore-Baseline.ps1' })
$bCasesD.Add_Click({
    if (-not (Test-Path -LiteralPath $casesDir)) { New-Item -ItemType Directory -Path $casesDir -Force | Out-Null }
    Start-Process explorer.exe -ArgumentList $casesDir
})
$bLogsD.Add_Click({
    if (Test-Path -LiteralPath $osintRoot) { Start-Process explorer.exe -ArgumentList $osintRoot }
    else { [System.Windows.Forms.MessageBox]::Show(("{0} {1}" -f $script:str.msg_dir_missing, $osintRoot), 'GulOS OSINT', 'OK', 'Information') | Out-Null }
})
$bCli.Add_Click({ Start-Tool 'GulOS-OSINT-CLI.ps1' })
$bLang.Add_Click({
    $script:currentLang = if ($script:currentLang -eq 'fr') { 'en' } else { 'fr' }
    $script:str = Load-ToolkitStrings -Lang $script:currentLang
    if ($isAdmin) {
        if (-not (Test-Path -LiteralPath $assetsDir)) { New-Item -ItemType Directory -Path $assetsDir -Force | Out-Null }
        Set-Content -LiteralPath $langFile -Value $script:currentLang -Encoding ASCII -NoNewline -ErrorAction SilentlyContinue
    }
    Update-Text
})
$bDrift.Add_Click({ Start-Tool 'Check-Drift.ps1' })
$btnRefresh.Add_Click({
    $lblStatus.Text = $script:str.status_loading
    $form.Refresh()
    $script:quick = Get-QuickStatus
    Update-Text
})
$bExit.Add_Click({ $form.Close() })

$form.Add_Shown({
    $lblStatus.Text = $script:str.status_loading
    $form.Refresh()
    $script:quick = Get-QuickStatus
    Update-Text
})
Update-Text
[void]$form.ShowDialog()
