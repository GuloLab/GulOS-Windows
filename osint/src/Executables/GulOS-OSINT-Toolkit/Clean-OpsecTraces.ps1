# GulOS OSINT Toolkit - Local OPSEC Trace Cleaner
# Never touches user documents, browser bookmarks or C:\OSINT-Cases\.

param(
    [ValidateSet('', 'All', 'Clipboard', 'DnsArp', 'Recent', 'Temp')][string]$Action = '',
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'

function Clear-ClipboardSafe {
    try {
        Set-Clipboard -Value '' -ErrorAction SilentlyContinue
        Write-Host '  Clipboard cleared.' -ForegroundColor Green
    } catch { }
}

function Clear-DnsArp {
    & ipconfig.exe /flushdns | Out-Null
    & arp.exe -d * 2>&1 | Out-Null
    Write-Host '  DNS cache and ARP table flushed.' -ForegroundColor Green
}

function Clear-RecentJumpLists {
    $recent = Join-Path $env:APPDATA 'Microsoft\Windows\Recent'
    if (Test-Path -LiteralPath $recent) {
        Get-ChildItem -LiteralPath $recent -File -Force -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
        foreach ($sub in @('AutomaticDestinations', 'CustomDestinations')) {
            $sp = Join-Path $recent $sub
            if (Test-Path -LiteralPath $sp) {
                Get-ChildItem -LiteralPath $sp -File -Force -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
            }
        }
    }
    $runMru = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\RunMRU'
    if (Test-Path -LiteralPath $runMru) {
        Remove-Item -LiteralPath $runMru -Recurse -Force -ErrorAction SilentlyContinue
    }
    Write-Host '  Recent items, JumpLists and RunMRU cleared.' -ForegroundColor Green
}

function Clear-TempFiles {
    if (Test-Path -LiteralPath $env:TEMP) {
        Get-ChildItem -LiteralPath $env:TEMP -Force -ErrorAction SilentlyContinue |
            Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    }
    Write-Host '  User %TEMP% cleared (locked files skipped).' -ForegroundColor Green
}

if (-not [string]::IsNullOrWhiteSpace($Action)) {
    switch ($Action) {
        'All'       { Clear-ClipboardSafe; Clear-DnsArp; Clear-RecentJumpLists; Clear-TempFiles }
        'Clipboard' { Clear-ClipboardSafe }
        'DnsArp'    { Clear-DnsArp }
        'Recent'    { Clear-RecentJumpLists }
        'Temp'      { Clear-TempFiles }
    }
    exit 0
}

while ($true) {
    Write-Host ''
    Write-Host '--- Local OPSEC Trace Cleaner ---' -ForegroundColor Cyan
    Write-Host 'Safe: never touches Documents or C:\OSINT-Cases\.'
    Write-Host '  1. Clean ALL below'
    Write-Host '  2. Clear Clipboard'
    Write-Host '  3. Flush DNS cache & ARP table'
    Write-Host '  4. Clear Windows Recent, JumpLists & RunMRU'
    Write-Host '  5. Clear user %TEMP% directory'
    Write-Host '  0. Back'
    $c = Read-Host 'Select'

    switch ($c) {
        '1' { Clear-ClipboardSafe; Clear-DnsArp; Clear-RecentJumpLists; Clear-TempFiles }
        '2' { Clear-ClipboardSafe }
        '3' { Clear-DnsArp }
        '4' { Clear-RecentJumpLists }
        '5' { Clear-TempFiles }
        '0' { return }
        default { Write-Host 'Invalid choice.' -ForegroundColor Yellow }
    }
}
