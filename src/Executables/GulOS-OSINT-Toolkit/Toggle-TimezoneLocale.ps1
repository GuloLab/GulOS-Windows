# GulOS OSINT Toolkit - Timezone Toggle (UTC / Original Baseline)

$ErrorActionPreference = 'Continue'
$tzBackupFile = 'C:\ProgramData\GulOS-OSINT\Backups\baseline\timezone.json'

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$p = New-Object Security.Principal.WindowsPrincipal($id)
if (-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'Administrator privileges required.' -ForegroundColor Red
    Read-Host 'Press Enter to continue' | Out-Null
    exit 1
}

$cur = (Get-TimeZone).Id
$orig = 'unknown'
if (Test-Path -LiteralPath $tzBackupFile) {
    try { $orig = (Get-Content -LiteralPath $tzBackupFile -Raw | ConvertFrom-Json).Id } catch { }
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
