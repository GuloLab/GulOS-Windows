# GulOS Lite Toolkit - Storage, CompactOS & Hibernation Manager

param(
    [ValidateSet('Status', 'CleanCaches', 'CompactOn', 'CompactOff', 'HiberOff', 'HiberOn')]
    [string]$Action = 'Status',
    [switch]$StatusOnly,
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'
. (Join-Path (Split-Path -Path $MyInvocation.MyCommand.Path -Parent) 'Toolkit-Common.ps1')

if ($StatusOnly -or $Action -eq 'Status') {
    $disk = Get-CimInstance -ClassName Win32_LogicalDisk -Filter ("DeviceID='{0}'" -f $env:SystemDrive) -ErrorAction SilentlyContinue
    $freeGb = if ($disk) { [math]::Round($disk.FreeSpace / 1GB, 2) } else { 0 }
    Write-Host ("System Drive : {0} ({1} GB free)" -f $env:SystemDrive, $freeGb)
    Write-Host ("CompactOS    : {0}" -f (Get-LiteCompactOS))
    Write-Host ("Hibernation  : {0}" -f (Get-LiteHibernation))
    exit 0
}

switch ($Action) {
    'CleanCaches' {
        $removed = 0
        foreach ($dir in @((Join-Path $env:SystemRoot 'Temp'), (Join-Path $env:SystemRoot 'SoftwareDistribution\Download'), $env:TEMP)) {
            if ([string]::IsNullOrWhiteSpace($dir) -or -not (Test-Path -LiteralPath $dir)) { continue }
            Get-ChildItem -LiteralPath $dir -Force -ErrorAction SilentlyContinue | ForEach-Object {
                try { Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction Stop; $removed++ } catch { }
            }
        }
        Write-Host ("Cache cleanup done (removed items: {0})." -f $removed)
    }
    'CompactOn' {
        & compact.exe /CompactOS:always 2>&1 | ForEach-Object { Write-Host $_ }
        Write-Host ("CompactOS state: {0}" -f (Get-LiteCompactOS))
    }
    'CompactOff' {
        & compact.exe /CompactOS:never 2>&1 | ForEach-Object { Write-Host $_ }
        Write-Host ("CompactOS state: {0}" -f (Get-LiteCompactOS))
    }
    'HiberOff' {
        & powercfg.exe /h off 2>&1 | Out-Null
        Write-Host ("Hibernation enabled: {0}" -f (Get-LiteHibernation))
    }
    'HiberOn' {
        & powercfg.exe /h on 2>&1 | Out-Null
        Write-Host ("Hibernation enabled: {0}" -f (Get-LiteHibernation))
    }
}
exit 0
