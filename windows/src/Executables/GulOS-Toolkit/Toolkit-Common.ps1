# GulOS Toolkit - Paths, version, language and admin check shared by the CLI and the GUI
# Dot-sourced by GulOS-Toolkit.ps1 and GulOS-Toolkit-GUI.ps1.

$toolkitDir = $PSScriptRoot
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
