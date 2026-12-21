# GulOS Toolkit - Interactive CLI menu for reversible toggles, audit & baseline restore

$ErrorActionPreference = 'Continue'
$toolkitDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
$gulosRoot = 'C:\ProgramData\GulOS'
$logsDir = Join-Path $gulosRoot 'Logs'
$backupsDir = Join-Path $gulosRoot 'Backups'

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $p = New-Object Security.Principal.WindowsPrincipal($id)
    return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

while ($true) {
    Clear-Host
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host '  GulOS FOR WINDOWS - Toolkit v0.1.0' -ForegroundColor Cyan
    Write-Host '  https://github.com/GuloLab/GulOS-Windows' -ForegroundColor Cyan
    Write-Host '============================================================' -ForegroundColor Cyan
    if (-not (Test-Admin)) {
        Write-Host '  [NOTE] Not running as Administrator. Toggle actions require elevation.' -ForegroundColor Yellow
    }
    Write-Host ''
    Write-Host '  1. Audit System (read-only snapshot)'
    Write-Host '  2. Compare Before vs After audit'
    Write-Host '  3. Toggle VBS / HVCI (Core Isolation)'
    Write-Host '  4. Toggle Windows Update Driver Updates'
    Write-Host '  5. Toggle MPO (Multi-Plane Overlay / GPU troubleshooting)'
    Write-Host '  6. Toggle Peripherals (Printers / Bluetooth / Windows Search)'
    Write-Host '  7. GulOS Visual Identity (Wallpaper / Lockscreen / Accent #FF7A2F)'
    Write-Host '  8. Restore from Baseline Backup / System Restore'
    Write-Host '  9. Open Logs & Backups folder'
    Write-Host '  0. Exit'
    Write-Host ''

    $choice = Read-Host 'Select an option'
    switch ($choice) {
        '1' {
            & (Join-Path $toolkitDir 'Audit-System.ps1')
        }
        '2' {
            $before = Join-Path $logsDir 'before.json'
            if (Test-Path -LiteralPath $before) {
                & (Join-Path $toolkitDir 'Audit-System.ps1') -CompareWith $before
            } else {
                Write-Host ("Before snapshot not found: {0}" -f $before) -ForegroundColor Yellow
                Read-Host 'Press Enter to continue' | Out-Null
            }
        }
        '3' {
            & (Join-Path $toolkitDir 'Toggle-VBS.ps1')
        }
        '4' {
            & (Join-Path $toolkitDir 'Toggle-WUDrivers.ps1')
        }
        '5' {
            & (Join-Path $toolkitDir 'Toggle-MPO.ps1')
        }
        '6' {
            & (Join-Path $toolkitDir 'Toggle-Peripherals.ps1')
        }
        '7' {
            & (Join-Path $toolkitDir 'Toggle-Branding.ps1')
        }
        '8' {
            & (Join-Path $toolkitDir 'Restore-Baseline.ps1')
        }
        '9' {
            if (Test-Path -LiteralPath $gulosRoot) {
                Start-Process explorer.exe -ArgumentList $gulosRoot
            } else {
                Write-Host ("Folder does not exist yet: {0}" -f $gulosRoot) -ForegroundColor Yellow
                Read-Host 'Press Enter to continue' | Out-Null
            }
        }
        '0' {
            exit 0
        }
        default {
            Write-Host 'Invalid choice.' -ForegroundColor Yellow
            Start-Sleep -Seconds 1
        }
    }
}
