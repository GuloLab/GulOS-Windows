# GulOS Lite - 07 Configure Taskbar and Explorer Options
# Guards Windows 11-only tweaks (TaskbarEndTask, classic context menu) cleanly on Windows 10.

param(
    [switch]$EndTask,
    [switch]$ClassicContext,
    [switch]$ShowExtensions
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

$build = Get-WindowsBuildNumber
$sid = Get-InteractiveUserSid
if ([string]::IsNullOrWhiteSpace($sid)) {
    Write-GulOSLog -Level WARN -Component 'ui' -Message 'Could not resolve interactive user SID; skipping Explorer tweaks.'
    exit 0
}

if ($EndTask) {
    if ($build -ge 22000) {
        try {
            $k = "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings"
            if (-not (Test-Path -LiteralPath $k)) { New-Item -Path $k -Force | Out-Null }
            New-ItemProperty -LiteralPath $k -Name 'TaskbarEndTask' -PropertyType DWord -Value 1 -Force | Out-Null
            Write-GulOSLog -Level OK -Component 'ui' -Message 'Enabled Win11 taskbar right-click End Task.'
        } catch {
            Write-GulOSLog -Level WARN -Component 'ui' -Message ("Failed to set TaskbarEndTask: {0}" -f $_.Exception.Message)
        }
    } else {
        Write-GulOSLog -Level INFO -Component 'ui' -Message 'TaskbarEndTask skipped (Windows 11 only).'
    }
}

if ($ClassicContext) {
    if ($build -ge 22000) {
        try {
            $clsidKey = "Registry::HKEY_USERS\$sid\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32"
            if (-not (Test-Path -LiteralPath $clsidKey)) { New-Item -Path $clsidKey -Force | Out-Null }
            New-ItemProperty -LiteralPath $clsidKey -Name '(Default)' -PropertyType String -Value '' -Force | Out-Null
            Write-GulOSLog -Level OK -Component 'ui' -Message 'Enabled Win11 classic right-click context menu.'
        } catch {
            Write-GulOSLog -Level WARN -Component 'ui' -Message ("Failed to set classic context menu: {0}" -f $_.Exception.Message)
        }
    } else {
        Write-GulOSLog -Level INFO -Component 'ui' -Message 'Classic context menu skipped (already default on Windows 10).'
    }
}

if ($ShowExtensions) {
    try {
        $advKey = "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
        if (-not (Test-Path -LiteralPath $advKey)) { New-Item -Path $advKey -Force | Out-Null }
        New-ItemProperty -LiteralPath $advKey -Name 'HideFileExt' -PropertyType DWord -Value 0 -Force | Out-Null
        Write-GulOSLog -Level OK -Component 'ui' -Message 'Enabled visible file extensions in Explorer.'
    } catch {
        Write-GulOSLog -Level WARN -Component 'ui' -Message ("Failed to set HideFileExt: {0}" -f $_.Exception.Message)
    }
}

exit 0
