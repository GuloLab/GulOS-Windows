# GulOS Lite Toolkit - Fallback CLI Menu

$ErrorActionPreference = 'Continue'
$tkDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent

while ($true) {
    Write-Host ''
    Write-Host '=== GulOS Lite Toolkit (CLI) ===' -ForegroundColor Cyan
    Write-Host '  1. System Audit'
    Write-Host '  2. Drift Check'
    Write-Host '  3. Storage Status'
    Write-Host '  4. Clean Temp/WU Caches'
    Write-Host '  5. Visuals: Lite'
    Write-Host '  6. Visuals: Ultra'
    Write-Host '  7. Services Status'
    Write-Host '  8. List Lightweight Apps'
    Write-Host '  9. Restore Baseline (All)'
    Write-Host '  0. Exit'
    $choice = Read-Host 'Select option'
    switch ($choice) {
        '1' { & (Join-Path $tkDir 'Audit-System.ps1') }
        '2' { & (Join-Path $tkDir 'Check-Drift.ps1') -CheckOnly }
        '3' { & (Join-Path $tkDir 'Manage-Storage.ps1') -StatusOnly }
        '4' { & (Join-Path $tkDir 'Manage-Storage.ps1') -Action CleanCaches }
        '5' { & (Join-Path $tkDir 'Toggle-Visuals.ps1') -Action Lite }
        '6' { & (Join-Path $tkDir 'Toggle-Visuals.ps1') -Action Ultra }
        '7' { & (Join-Path $tkDir 'Toggle-Services.ps1') -StatusOnly }
        '8' { & (Join-Path $tkDir 'Manage-Apps.ps1') -ListOnly }
        '9' { & (Join-Path $tkDir 'Restore-Baseline.ps1') -Scope All }
        '0' { exit 0 }
        default { Write-Host 'Invalid choice.' -ForegroundColor Yellow }
    }
}
