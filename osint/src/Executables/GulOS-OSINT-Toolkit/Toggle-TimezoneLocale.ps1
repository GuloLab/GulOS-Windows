# GulOS OSINT Toolkit - Timezone Toggle (UTC / Original Baseline)

param(
    [ValidateSet('', 'Status', 'UTC', 'Restore')][string]$Action = '',
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'
$tzBackupFile = 'C:\ProgramData\GulOS-OSINT\Backups\baseline\timezone.json'

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$p = New-Object Security.Principal.WindowsPrincipal($id)
if ($Action -ne 'Status' -and -not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Output 'Administrator privileges required.'
    if (-not $NoPrompt) { Read-Host 'Press Enter to continue' | Out-Null }
    exit 1
}

$cur = (Get-TimeZone).Id
$orig = 'unknown'
if (Test-Path -LiteralPath $tzBackupFile) {
    try { $orig = (Get-Content -LiteralPath $tzBackupFile -Raw | ConvertFrom-Json).Id } catch { }
}

if ($Action -eq 'Status') {
    Write-Output ("Current timezone  : {0}" -f $cur)
    Write-Output ("Baseline timezone : {0}" -f $orig)
    exit 0
}
if ($Action -eq 'UTC') {
    Set-TimeZone -Id 'UTC' -ErrorAction SilentlyContinue
    Write-Output 'Timezone set to UTC.'
    exit 0
}
if ($Action -eq 'Restore') {
    if ($orig -ne 'unknown' -and -not [string]::IsNullOrWhiteSpace($orig)) {
        Set-TimeZone -Id $orig -ErrorAction SilentlyContinue
        Write-Output ("Timezone restored to: {0}" -f $orig)
    } else {
        Write-Output 'No baseline timezone saved.'
    }
    exit 0
}

Write-Host ''
Write-Host '--- Timezone OPSEC Toggle ---' -ForegroundColor Cyan
Write-Host ("Current timezone  : {0}" -f $cur)
Write-Host ("Baseline timezone : {0}" -f $orig)
Write-Host '  1. Set timezone to UTC (reduces locale/timezone leakage)'
Write-Host '  2. Restore original baseline timezone'
Write-Host '  0. Back'
$c = Read-Host 'Select'

if ($c -eq '1') {
    Set-TimeZone -Id 'UTC' -ErrorAction SilentlyContinue
    Write-Host 'Timezone set to UTC.' -ForegroundColor Green
} elseif ($c -eq '2') {
    if ($orig -ne 'unknown' -and -not [string]::IsNullOrWhiteSpace($orig)) {
        Set-TimeZone -Id $orig -ErrorAction SilentlyContinue
        Write-Host ("Timezone restored to: {0}" -f $orig) -ForegroundColor Green
    } else {
        Write-Host 'No baseline timezone saved.' -ForegroundColor Yellow
    }
}

Read-Host 'Press Enter to continue' | Out-Null
