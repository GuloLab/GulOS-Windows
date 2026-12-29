# GulOS Lite - 05 Storage, CompactOS, Hibernation and Fast Startup
# Reclaims disk space on small SSD / eMMC drives safely and reversibly.

param(
    [switch]$CompactOS,
    [switch]$CleanCaches,
    [switch]$HibernationOff,
    [switch]$FastStartupOff
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

if ($CleanCaches) {
    $cleaned = 0
    $targets = @(
        (Join-Path $env:SystemRoot 'Temp'),
        (Join-Path $env:SystemRoot 'SoftwareDistribution\Download')
    )
    if (-not [string]::IsNullOrWhiteSpace($env:TEMP)) { $targets += $env:TEMP }
    foreach ($dir in $targets) {
        if (-not (Test-Path -LiteralPath $dir)) { continue }
        Get-ChildItem -LiteralPath $dir -Force -ErrorAction SilentlyContinue | ForEach-Object {
            try {
                Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction Stop
                $cleaned++
            } catch { }
        }
    }
    Write-GulOSLog -Level OK -Component 'storage' -Message ("Temp/WU cache cleanup finished (items removed: {0})." -f $cleaned)
}

if ($CompactOS) {
    $state = Get-CompactOSState
    if ($state -eq 'Compact') {
        Write-GulOSLog -Level INFO -Component 'storage' -Message 'CompactOS is already enabled.'
    } else {
        Write-GulOSLog -Component 'storage' -Message 'Enabling CompactOS (compressing OS binaries safely)...'
        try {
            & compact.exe /CompactOS:always 2>&1 | Out-Null
            if ($LASTEXITCODE -eq 0) {
                Write-GulOSLog -Level OK -Component 'storage' -Message 'CompactOS enabled successfully.'
            } else {
                Write-GulOSLog -Level WARN -Component 'storage' -Message ("CompactOS exited with code {0}." -f $LASTEXITCODE)
            }
        } catch {
            Write-GulOSLog -Level WARN -Component 'storage' -Message ("CompactOS failed: {0}" -f $_.Exception.Message)
        }
    }
}

if ($HibernationOff) {
    try {
        & powercfg.exe /h off 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) {
            Write-GulOSLog -Level OK -Component 'storage' -Message 'Hibernation disabled (hiberfil.sys freed).'
        } else {
            Write-GulOSLog -Level WARN -Component 'storage' -Message ("powercfg /h off returned code {0}." -f $LASTEXITCODE)
        }
    } catch {
        Write-GulOSLog -Level WARN -Component 'storage' -Message ("Failed to disable hibernation: {0}" -f $_.Exception.Message)
    }
}

if ($FastStartupOff) {
    try {
        $pwrKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power'
        if (-not (Test-Path -LiteralPath $pwrKey)) { New-Item -Path $pwrKey -Force | Out-Null }
        New-ItemProperty -LiteralPath $pwrKey -Name 'HiberbootEnabled' -PropertyType DWord -Value 0 -Force | Out-Null
        Write-GulOSLog -Level OK -Component 'storage' -Message 'Fast Startup disabled (HiberbootEnabled=0).'
    } catch {
        Write-GulOSLog -Level WARN -Component 'storage' -Message ("Failed to disable Fast Startup: {0}" -f $_.Exception.Message)
    }
}

exit 0
