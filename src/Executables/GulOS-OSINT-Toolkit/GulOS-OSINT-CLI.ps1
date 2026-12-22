# GulOS OSINT - Bilingual CLI Toolkit Menu (PowerShell 5.1, pure ASCII)

$ErrorActionPreference = 'Continue'
$toolkitDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
$osintRoot = 'C:\ProgramData\GulOS-OSINT'
$assetsDir = Join-Path $osintRoot 'Assets'
$casesDir = 'C:\OSINT-Cases'
$langFile = Join-Path $assetsDir 'lang.txt'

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
        if ((Get-UICulture).TwoLetterISOLanguageName.ToLowerInvariant() -eq 'fr') { return 'fr' }
    } catch { }
    return 'en'
}

function Load-ToolkitStrings([string]$Lang) {
    $p = Join-Path $toolkitDir ("strings-{0}.json" -f $Lang)
    if (-not (Test-Path -LiteralPath $p)) { $p = Join-Path $toolkitDir 'strings-en.json' }
    return (Get-Content -LiteralPath $p -Raw -Encoding UTF8 | ConvertFrom-Json)
}

$lang = Get-ToolkitLanguage
$str = Load-ToolkitStrings $lang

while ($true) {
    Clear-Host
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host ("  {0}" -f $str.app_title) -ForegroundColor White
    Write-Host ("  {0}" -f $str.subtitle) -ForegroundColor Cyan
    Write-Host '  https://github.com/GuloLab/GulOS-OSINT' -ForegroundColor Gray
    Write-Host '============================================================' -ForegroundColor Cyan
    if (-not (Test-Admin)) { Write-Host ("  {0}" -f $str.not_admin_note) -ForegroundColor Yellow }
    Write-Host ''
    Write-Host ("  1.  {0}" -f $str.btn_audit)
    Write-Host ("  2.  {0}" -f $str.btn_audit_online)
    Write-Host ("  3.  {0}" -f $str.btn_mac)
    Write-Host ("  4.  {0}" -f $str.btn_killswitch)
    Write-Host ("  5.  {0}" -f $str.btn_netharden)
    Write-Host ("  6.  {0}" -f $str.btn_tz)
    Write-Host ("  7.  {0}" -f $str.btn_case)
    Write-Host ("  8.  {0}" -f $str.btn_metadata)
    Write-Host ("  9.  {0}" -f $str.btn_browser)
    Write-Host ("  10. {0}" -f $str.btn_traces)
    Write-Host ("  11. {0}" -f $str.btn_pyenv)
    Write-Host ("  12. {0}" -f $str.btn_branding)
    Write-Host ("  13. {0}" -f $str.btn_restore)
    Write-Host ("  14. {0}" -f $str.btn_cases_dir)
    Write-Host ("  15. {0}" -f $str.btn_logs_dir)
    Write-Host ("  A.  {0}" -f $str.btn_apps)
    Write-Host ("  D.  {0}" -f $str.btn_drift)
    Write-Host ("  H.  {0}" -f $str.btn_help)
    Write-Host ("  L.  {0} [{1}]" -f $str.btn_lang, $lang.ToUpperInvariant())
    Write-Host ("  0.  {0}" -f $str.btn_exit)
    Write-Host ''

    $c = (Read-Host $str.prompt_select).Trim().ToUpperInvariant()
    switch ($c) {
        '1'  { & (Join-Path $toolkitDir 'Check-OpsecLeaks.ps1') }
        '2'  { & (Join-Path $toolkitDir 'Check-OpsecLeaks.ps1') -OnlineCheck }
        '3'  { & (Join-Path $toolkitDir 'Toggle-MacSpoof.ps1') }
        '4'  { & (Join-Path $toolkitDir 'Toggle-KillSwitch.ps1') }
        '5'  { & (Join-Path $toolkitDir 'Toggle-NetworkHardening.ps1') }
        '6'  { & (Join-Path $toolkitDir 'Toggle-TimezoneLocale.ps1') }
        '7'  { & (Join-Path $toolkitDir 'Manage-CaseWorkspace.ps1') }
        '8'  { & (Join-Path $toolkitDir 'Inspect-Metadata.ps1') }
        '9'  { & (Join-Path $toolkitDir 'New-OsintBrowserProfile.ps1') }
        '10' { & (Join-Path $toolkitDir 'Clean-OpsecTraces.ps1') }
        '11' { & (Join-Path $toolkitDir 'Manage-OsintPythonEnv.ps1') }
        '12' { & (Join-Path $toolkitDir 'Toggle-Branding.ps1') }
        '13' { & (Join-Path $toolkitDir 'Restore-Baseline.ps1') }
        '14' {
            if (-not (Test-Path -LiteralPath $casesDir)) { New-Item -ItemType Directory -Path $casesDir -Force | Out-Null }
            Start-Process explorer.exe -ArgumentList $casesDir
        }
        '15' {
            if (Test-Path -LiteralPath $osintRoot) { Start-Process explorer.exe -ArgumentList $osintRoot }
            else {
                Write-Host ("{0} {1}" -f $str.msg_dir_missing, $osintRoot) -ForegroundColor Yellow
                Read-Host $str.msg_press_enter | Out-Null
            }
        }
        'A' { & (Join-Path $toolkitDir 'Manage-Apps.ps1') }
        'D' { & (Join-Path $toolkitDir 'Check-Drift.ps1') }
        'H' {
            $hp = Join-Path (Join-Path $toolkitDir 'docs') ("help-{0}.html" -f $lang)
            if (-not (Test-Path -LiteralPath $hp)) { $hp = Join-Path (Join-Path $toolkitDir 'docs') 'help-en.html' }
            if (Test-Path -LiteralPath $hp) { Start-Process -FilePath $hp }
            else {
                Write-Host ("{0} {1}" -f $str.msg_help_missing, $hp) -ForegroundColor Yellow
                Read-Host $str.msg_press_enter | Out-Null
            }
        }
        'L' {
            $lang = if ($lang -eq 'fr') { 'en' } else { 'fr' }
            $str = Load-ToolkitStrings $lang
            if (Test-Admin) {
                if (-not (Test-Path -LiteralPath $assetsDir)) { New-Item -ItemType Directory -Path $assetsDir -Force | Out-Null }
                Set-Content -LiteralPath $langFile -Value $lang -Encoding ASCII -NoNewline -ErrorAction SilentlyContinue
            }
            Write-Host $str.msg_lang_saved -ForegroundColor Green
            Start-Sleep -Milliseconds 600
        }
        '0' { exit 0 }
        default {
            Write-Host $str.msg_invalid -ForegroundColor Yellow
            Start-Sleep -Seconds 1
        }
    }
}
