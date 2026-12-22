# GulOS FOR WINDOWS - Bilingual CLI Toolkit Menu (PowerShell 5.1, pure ASCII)
# Loads localized strings from strings-en.json / strings-fr.json (UTF-8).

$ErrorActionPreference = 'Continue'
$toolkitDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
$versionFile = Join-Path $toolkitDir 'version.txt'
$toolkitVersion = if (Test-Path -LiteralPath $versionFile) { 'v' + (Get-Content -LiteralPath $versionFile -Raw).Trim() } else { 'dev' }
$gulosRoot = 'C:\ProgramData\GulOS'
$logsDir = Join-Path $gulosRoot 'Logs'
$assetsDir = Join-Path $gulosRoot 'Assets'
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
        $ui = (Get-UICulture).TwoLetterISOLanguageName.ToLowerInvariant()
        if ($ui -eq 'fr') { return 'fr' }
    } catch {
        # Fallback to English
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

$currentLang = Get-ToolkitLanguage
$str = Load-ToolkitStrings -Lang $currentLang

while ($true) {
    Clear-Host
    Write-Host '============================================================' -ForegroundColor DarkYellow
    Write-Host ("  {0} {1}" -f $str.app_title, $toolkitVersion) -ForegroundColor White
    Write-Host ("  {0}" -f $str.subtitle) -ForegroundColor Yellow
    Write-Host '  https://github.com/GuloLab/GulOS-Windows' -ForegroundColor Gray
    Write-Host '============================================================' -ForegroundColor DarkYellow
    if (-not (Test-Admin)) {
        Write-Host ("  {0}" -f $str.not_admin_note) -ForegroundColor Yellow
    }
    Write-Host ''
    Write-Host ("  1. {0}" -f $str.btn_audit)
    Write-Host ("  2. {0}" -f $str.btn_compare)
    Write-Host ("  3. {0}" -f $str.btn_vbs)
    Write-Host ("  4. {0}" -f $str.btn_wudrivers)
    Write-Host ("  5. {0}" -f $str.btn_mpo)
    Write-Host ("  6. {0}" -f $str.btn_peripherals)
    Write-Host ("  7. {0}" -f $str.btn_branding)
    Write-Host ("  8. {0}" -f $str.btn_restore)
    Write-Host ("  9. {0}" -f $str.btn_logs)
    Write-Host ("  A. {0}" -f $str.btn_apps)
    Write-Host ("  D. {0}" -f $str.btn_drift)
    Write-Host ("  H. {0}" -f $str.btn_help)
    Write-Host ("  L. {0} [{1}]" -f $str.btn_lang, $currentLang.ToUpperInvariant())
    Write-Host ("  0. {0}" -f $str.btn_exit)
    Write-Host ''

    $choice = (Read-Host $str.prompt_select).Trim()
    switch ($choice.ToUpperInvariant()) {
        '1' { & (Join-Path $toolkitDir 'Audit-System.ps1') }
        '2' {
            $before = Join-Path $logsDir 'before.json'
            if (Test-Path -LiteralPath $before) {
                & (Join-Path $toolkitDir 'Audit-System.ps1') -CompareWith $before
            } else {
                Write-Host ("{0} {1}" -f $str.msg_before_missing, $before) -ForegroundColor Yellow
                Read-Host $str.msg_press_enter | Out-Null
            }
        }
        '3' { & (Join-Path $toolkitDir 'Toggle-VBS.ps1') }
        '4' { & (Join-Path $toolkitDir 'Toggle-WUDrivers.ps1') }
        '5' { & (Join-Path $toolkitDir 'Toggle-MPO.ps1') }
        '6' { & (Join-Path $toolkitDir 'Toggle-Peripherals.ps1') }
        '7' { & (Join-Path $toolkitDir 'Toggle-Branding.ps1') }
        '8' { & (Join-Path $toolkitDir 'Restore-Baseline.ps1') }
        '9' {
            if (Test-Path -LiteralPath $gulosRoot) {
                Start-Process explorer.exe -ArgumentList $gulosRoot
            } else {
                Write-Host ("{0} {1}" -f $str.msg_folder_missing, $gulosRoot) -ForegroundColor Yellow
                Read-Host $str.msg_press_enter | Out-Null
            }
        }
        'A' { & (Join-Path $toolkitDir 'Manage-Apps.ps1') }
        'D' { & (Join-Path $toolkitDir 'Check-Drift.ps1') }
        'H' {
            $hp = Join-Path (Join-Path $toolkitDir 'docs') ("help-{0}.html" -f $currentLang)
            if (-not (Test-Path -LiteralPath $hp)) { $hp = Join-Path (Join-Path $toolkitDir 'docs') 'help-en.html' }
            if (Test-Path -LiteralPath $hp) { Start-Process -FilePath $hp }
            else {
                Write-Host ("{0} {1}" -f $str.msg_help_missing, $hp) -ForegroundColor Yellow
                Read-Host $str.msg_press_enter | Out-Null
            }
        }
        'L' {
            $currentLang = if ($currentLang -eq 'fr') { 'en' } else { 'fr' }
            $str = Load-ToolkitStrings -Lang $currentLang
            if (Test-Admin) {
                if (-not (Test-Path -LiteralPath $assetsDir)) {
                    New-Item -ItemType Directory -Path $assetsDir -Force | Out-Null
                }
                Set-Content -LiteralPath $langFile -Value $currentLang -Encoding ASCII -NoNewline -ErrorAction SilentlyContinue
            }
            Write-Host ("  {0}" -f $str.msg_lang_saved) -ForegroundColor Green
            Start-Sleep -Milliseconds 600
        }
        '0' { exit 0 }
        default {
            Write-Host $str.msg_invalid_choice -ForegroundColor Yellow
            Start-Sleep -Seconds 1
        }
    }
}
