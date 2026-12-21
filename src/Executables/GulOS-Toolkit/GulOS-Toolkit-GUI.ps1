# GulOS FOR WINDOWS - WinForms GUI Toolkit (Orange Dawn / Dusk palette)
# PowerShell 5.1 strict, pure ASCII. Localized strings loaded from UTF-8 JSON.

param(
    [switch]$SelfTest
)

$ErrorActionPreference = 'Continue'
$toolkitDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
$gulosRoot = 'C:\ProgramData\GulOS'
$logsDir = Join-Path $gulosRoot 'Logs'
$assetsDir = Join-Path $gulosRoot 'Assets'
$langFile = Join-Path $assetsDir 'lang.txt'

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# Official Orange Dawn / Dusk palette from assets/brand/DA-WINDOWS.md
$palette = @{
    BgNight    = [System.Drawing.ColorTranslator]::FromHtml('#120E1D')
    PanelDark  = [System.Drawing.ColorTranslator]::FromHtml('#1F1830')
    BtnSlate   = [System.Drawing.ColorTranslator]::FromHtml('#35274D')
    BtnHover   = [System.Drawing.ColorTranslator]::FromHtml('#56416E')
    Accent     = [System.Drawing.ColorTranslator]::FromHtml('#FF7A2F')
    Peach      = [System.Drawing.ColorTranslator]::FromHtml('#FFE2C4')
    TextWhite  = [System.Drawing.ColorTranslator]::FromHtml('#F8FAFC')
    TextMuted  = [System.Drawing.ColorTranslator]::FromHtml('#FFB685')
}

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $p = New-Object Security.Principal.WindowsPrincipal($id)
    return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-ToolkitLanguage {
    if (Test-Path -LiteralPath $langFile) {
        $raw = (Get-Content -LiteralPath $langFile -Raw -ErrorAction SilentlyContinue).Trim().ToLowerInvariant()
        if ($raw -in @('en', 'fr')) { return $raw }
    }
    try {
        $ui = (Get-UICulture).TwoLetterISOLanguageName.ToLowerInvariant()
        if ($ui -eq 'fr') { return 'fr' }
    } catch {
        # Default EN
    }
    return 'en'
}

function Load-ToolkitStrings {
    param([string]$Lang)
    $path = Join-Path $toolkitDir ("strings-{0}.json" -f $Lang)
    if (-not (Test-Path -LiteralPath $path)) {
        $path = Join-Path $toolkitDir 'strings-en.json'
    }
    return (Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json)
}

if ($SelfTest) {
    $en = Load-ToolkitStrings -Lang 'en'
    $fr = Load-ToolkitStrings -Lang 'fr'
    $enKeys = @($en.PSObject.Properties.Name | Sort-Object)
    $frKeys = @($fr.PSObject.Properties.Name | Sort-Object)
    $diff = @(Compare-Object -ReferenceObject $enKeys -DifferenceObject $frKeys)
    if ($diff.Count -gt 0) {
        Write-Error 'GUI SelfTest failed: locale key mismatch between strings-en.json and strings-fr.json'
        exit 1
    }
    if ($palette.Accent.R -ne 255 -or $palette.Accent.G -ne 122 -or $palette.Accent.B -ne 47) {
        Write-Error 'GUI SelfTest failed: Accent color mismatch for #FF7A2F'
        exit 1
    }
    Write-Output ("GUI SelfTest OK ({0} locale keys, palette verified, WinForms loaded)." -f $enKeys.Count)
    exit 0
}

function Start-ToolkitScript {
    param(
        [string]$ScriptName,
        [string]$ExtraArgs = ''
    )
    $scriptPath = Join-Path $toolkitDir $ScriptName
    if (-not (Test-Path -LiteralPath $scriptPath)) { return }
    $argLine = ('-NoProfile -ExecutionPolicy Bypass -File "{0}"' -f $scriptPath)
    if (-not [string]::IsNullOrWhiteSpace($ExtraArgs)) {
        $argLine = "$argLine $ExtraArgs"
    }
    Start-Process -FilePath 'powershell.exe' -ArgumentList $argLine
}

function Get-QuickStatus {
    $build = 'Unknown'
    $def = '?'
    $vbs = '?'
    try {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
        $build = [string]$os.BuildNumber
    } catch { }
    try {
        $mp = Get-MpComputerStatus -ErrorAction Stop
        $def = if ($mp.RealTimeProtectionEnabled) { 'ON' } else { 'OFF' }
    } catch { }
    try {
        $dg = Get-CimInstance -Namespace 'root\Microsoft\Windows\DeviceGuard' -ClassName 'Win32_DeviceGuard' -ErrorAction Stop
        $vbs = if ([int]$dg.VirtualizationBasedSecurityStatus -eq 2) { 'ON' } else { 'OFF' }
    } catch { }
    return @{ Build = $build; Defender = $def; VBS = $vbs }
}

$script:currentLang = Get-ToolkitLanguage
$script:str = Load-ToolkitStrings -Lang $script:currentLang
$script:quick = @{ Build = '...'; Defender = '...'; VBS = '...' }
$isAdmin = Test-Admin

[System.Windows.Forms.Application]::EnableVisualStyles()

$form = New-Object System.Windows.Forms.Form
$form.Text = $script:str.app_title
$form.Size = New-Object System.Drawing.Size(680, 612)
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedSingle'
$form.MaximizeBox = $false
$form.BackColor = $palette.BgNight
$form.ForeColor = $palette.TextWhite
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9.5)

$iconPath = Join-Path $assetsDir 'icon.ico'
if (Test-Path -LiteralPath $iconPath) {
    try { $form.Icon = New-Object System.Drawing.Icon($iconPath) } catch { }
}

# Header panel
$header = New-Object System.Windows.Forms.Panel
$header.Location = New-Object System.Drawing.Point(0, 0)
$header.Size = New-Object System.Drawing.Size(680, 92)
$header.BackColor = $palette.PanelDark
$form.Controls.Add($header)

$accentBar = New-Object System.Windows.Forms.Panel
$accentBar.Location = New-Object System.Drawing.Point(0, 89)
$accentBar.Size = New-Object System.Drawing.Size(680, 3)
$accentBar.BackColor = $palette.Accent
$header.Controls.Add($accentBar)

$lblTitle = New-Object System.Windows.Forms.Label
$lblTitle.Location = New-Object System.Drawing.Point(22, 16)
$lblTitle.Size = New-Object System.Drawing.Size(630, 30)
$lblTitle.Font = New-Object System.Drawing.Font('Segoe UI', 15, [System.Drawing.FontStyle]::Bold)
$lblTitle.ForeColor = $palette.TextWhite
$header.Controls.Add($lblTitle)

$lblSubtitle = New-Object System.Windows.Forms.Label
$lblSubtitle.Location = New-Object System.Drawing.Point(24, 50)
$lblSubtitle.Size = New-Object System.Drawing.Size(630, 24)
$lblSubtitle.Font = New-Object System.Drawing.Font('Segoe UI', 9.5)
$lblSubtitle.ForeColor = $palette.Peach
$header.Controls.Add($lblSubtitle)

# Status bar strip
$statusStrip = New-Object System.Windows.Forms.Panel
$statusStrip.Location = New-Object System.Drawing.Point(22, 108)
$statusStrip.Size = New-Object System.Drawing.Size(620, 36)
$statusStrip.BackColor = $palette.PanelDark
$form.Controls.Add($statusStrip)

$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.Location = New-Object System.Drawing.Point(12, 8)
$lblStatus.Size = New-Object System.Drawing.Size(510, 22)
$lblStatus.ForeColor = $palette.TextMuted
$statusStrip.Controls.Add($lblStatus)

$btnRefresh = New-Object System.Windows.Forms.Button
$btnRefresh.Location = New-Object System.Drawing.Point(528, 5)
$btnRefresh.Size = New-Object System.Drawing.Size(84, 26)
$btnRefresh.FlatStyle = 'Flat'
$btnRefresh.FlatAppearance.BorderColor = $palette.BtnHover
$btnRefresh.BackColor = $palette.BtnSlate
$btnRefresh.ForeColor = $palette.TextWhite
$btnRefresh.Font = New-Object System.Drawing.Font('Segoe UI', 8.5)
$btnRefresh.Cursor = [System.Windows.Forms.Cursors]::Hand
$statusStrip.Controls.Add($btnRefresh)

function New-GulOSButton {
    param(
        [int]$X,
        [int]$Y,
        [int]$W,
        [int]$H,
        [bool]$Primary = $false
    )
    $btn = New-Object System.Windows.Forms.Button
    $btn.Location = New-Object System.Drawing.Point($X, $Y)
    $btn.Size = New-Object System.Drawing.Size($W, $H)
    $btn.FlatStyle = 'Flat'
    $btn.FlatAppearance.BorderSize = 1
    $btn.FlatAppearance.BorderColor = if ($Primary) { $palette.Accent } else { $palette.BtnHover }
    $btn.BackColor = if ($Primary) { $palette.Accent } else { $palette.BtnSlate }
    $btn.ForeColor = if ($Primary) { $palette.BgNight } else { $palette.TextWhite }
    $btn.Font = New-Object System.Drawing.Font('Segoe UI', 9.5, $(if ($Primary) { [System.Drawing.FontStyle]::Bold } else { [System.Drawing.FontStyle]::Regular }))
    $btn.Cursor = [System.Windows.Forms.Cursors]::Hand
    return $btn
}

# Section labels
$lblSecDiag = New-Object System.Windows.Forms.Label
$lblSecDiag.Location = New-Object System.Drawing.Point(22, 160)
$lblSecDiag.Size = New-Object System.Drawing.Size(295, 22)
$lblSecDiag.ForeColor = $palette.Peach
$lblSecDiag.Font = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)
$form.Controls.Add($lblSecDiag)

$lblSecTog = New-Object System.Windows.Forms.Label
$lblSecTog.Location = New-Object System.Drawing.Point(342, 160)
$lblSecTog.Size = New-Object System.Drawing.Size(300, 22)
$lblSecTog.ForeColor = $palette.Peach
$lblSecTog.Font = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)
$form.Controls.Add($lblSecTog)

# Left column: Diagnostics & Backups
$btnAudit   = New-GulOSButton -X 22 -Y 190 -W 300 -H 42 -Primary $true
$btnCompare = New-GulOSButton -X 22 -Y 242 -W 300 -H 42
$btnDrift   = New-GulOSButton -X 22 -Y 294 -W 300 -H 42
$btnRestore = New-GulOSButton -X 22 -Y 346 -W 300 -H 42
$btnLogs    = New-GulOSButton -X 22 -Y 398 -W 300 -H 42
$btnApps    = New-GulOSButton -X 22 -Y 450 -W 300 -H 42

# Right column: System & Visual Toggles
$btnVbs      = New-GulOSButton -X 342 -Y 190 -W 300 -H 42
$btnWuDrv    = New-GulOSButton -X 342 -Y 242 -W 300 -H 42
$btnMpo      = New-GulOSButton -X 342 -Y 294 -W 300 -H 42
$btnPeriph   = New-GulOSButton -X 342 -Y 346 -W 300 -H 42
$btnBranding = New-GulOSButton -X 342 -Y 398 -W 300 -H 42

# Footer controls
$btnCli  = New-GulOSButton -X 22  -Y 512 -W 195 -H 38
$btnLang = New-GulOSButton -X 235 -Y 512 -W 195 -H 38
$btnExit = New-GulOSButton -X 447 -Y 512 -W 195 -H 38

$form.Controls.AddRange(@(
    $btnAudit, $btnCompare, $btnDrift, $btnRestore, $btnLogs, $btnApps,
    $btnVbs, $btnWuDrv, $btnMpo, $btnPeriph, $btnBranding,
    $btnCli, $btnLang, $btnExit
))

function Update-UIText {
    $s = $script:str
    $form.Text = $s.app_title
    $lblTitle.Text = $s.app_title
    $lblSubtitle.Text = $s.subtitle
    $roleLabel = if ($isAdmin) { $s.admin_ok } else { $s.admin_no }
    $lblStatus.Text = ("{0}: {1}   |   {2}: {3}   |   {4}: {5}   |   {6}: {7}   |   {8}" -f `
        $s.status_build, $script:quick.Build, $s.status_defender, $script:quick.Defender, `
        $s.status_vbs, $script:quick.VBS, $s.status_lang, $script:currentLang.ToUpperInvariant(), $roleLabel)
    $lblSecDiag.Text = $s.section_diagnostics
    $lblSecTog.Text = $s.section_toggles

    $btnAudit.Text = $s.btn_audit
    $btnCompare.Text = $s.btn_compare
    $btnDrift.Text = $s.btn_drift
    $btnRestore.Text = $s.btn_restore
    $btnRefresh.Text = $s.btn_refresh
    $btnLogs.Text = $s.btn_logs
    $btnApps.Text = $s.btn_apps
    $btnVbs.Text = $s.btn_vbs
    $btnWuDrv.Text = $s.btn_wudrivers
    $btnMpo.Text = $s.btn_mpo
    $btnPeriph.Text = $s.btn_peripherals
    $btnBranding.Text = $s.btn_branding
    $btnCli.Text = $s.btn_cli
    $btnLang.Text = ("{0} [{1}]" -f $s.btn_lang, $script:currentLang.ToUpperInvariant())
    $btnExit.Text = $s.btn_exit
}

$btnAudit.Add_Click({ Start-ToolkitScript -ScriptName 'Audit-System.ps1' })
$btnCompare.Add_Click({
    $before = Join-Path $logsDir 'before.json'
    if (Test-Path -LiteralPath $before) {
        Start-ToolkitScript -ScriptName 'Audit-System.ps1' -ExtraArgs ('-CompareWith "{0}"' -f $before)
    } else {
        [System.Windows.Forms.MessageBox]::Show(("{0} {1}" -f $script:str.msg_before_missing, $before), 'GulOS Toolkit', 'OK', 'Information') | Out-Null
    }
})
$btnDrift.Add_Click({ Start-ToolkitScript -ScriptName 'Check-Drift.ps1' })
$btnRefresh.Add_Click({
    $lblStatus.Text = $script:str.status_loading
    $form.Refresh()
    $script:quick = Get-QuickStatus
    Update-UIText
})
$btnRestore.Add_Click({ Start-ToolkitScript -ScriptName 'Restore-Baseline.ps1' })
$btnLogs.Add_Click({
    if (Test-Path -LiteralPath $gulosRoot) {
        Start-Process explorer.exe -ArgumentList $gulosRoot
    } else {
        [System.Windows.Forms.MessageBox]::Show(("{0} {1}" -f $script:str.msg_folder_missing, $gulosRoot), 'GulOS Toolkit', 'OK', 'Information') | Out-Null
    }
})
$btnVbs.Add_Click({ Start-ToolkitScript -ScriptName 'Toggle-VBS.ps1' })
$btnWuDrv.Add_Click({ Start-ToolkitScript -ScriptName 'Toggle-WUDrivers.ps1' })
$btnMpo.Add_Click({ Start-ToolkitScript -ScriptName 'Toggle-MPO.ps1' })
$btnPeriph.Add_Click({ Start-ToolkitScript -ScriptName 'Toggle-Peripherals.ps1' })
$btnBranding.Add_Click({ Start-ToolkitScript -ScriptName 'Toggle-Branding.ps1' })
$btnApps.Add_Click({ Start-ToolkitScript -ScriptName 'Manage-Apps.ps1' })
$btnCli.Add_Click({ Start-ToolkitScript -ScriptName 'GulOS-Toolkit.ps1' })
$btnLang.Add_Click({
    $script:currentLang = if ($script:currentLang -eq 'fr') { 'en' } else { 'fr' }
    $script:str = Load-ToolkitStrings -Lang $script:currentLang
    if ($isAdmin) {
        if (-not (Test-Path -LiteralPath $assetsDir)) {
            New-Item -ItemType Directory -Path $assetsDir -Force | Out-Null
        }
        Set-Content -LiteralPath $langFile -Value $script:currentLang -Encoding ASCII -NoNewline -ErrorAction SilentlyContinue
    }
    Update-UIText
})
$btnExit.Add_Click({ $form.Close() })

$form.Add_Shown({
    $lblStatus.Text = $script:str.status_loading
    $form.Refresh()
    $script:quick = Get-QuickStatus
    Update-UIText
})
Update-UIText
[void]$form.ShowDialog()
