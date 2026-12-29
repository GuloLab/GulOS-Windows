# GulOS Lite - 04 OneDrive Management
# Never deletes user files. Supports NoAutostart and Remove modes.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('NoAutostart', 'Remove')]
    [string]$Mode
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

$sid = Get-InteractiveUserSid
if (-not [string]::IsNullOrWhiteSpace($sid)) {
    $runKey = "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\CurrentVersion\Run"
    if (Test-Path -LiteralPath $runKey) {
        $existing = (Get-ItemProperty -LiteralPath $runKey -Name 'OneDrive' -ErrorAction SilentlyContinue).OneDrive
        if ($null -ne $existing) {
            Remove-ItemProperty -LiteralPath $runKey -Name 'OneDrive' -ErrorAction SilentlyContinue
            Write-GulOSLog -Level OK -Component 'onedrive' -Message 'Removed OneDrive autostart Run entry.'
        }
    }
}

if ($Mode -eq 'NoAutostart') {
    Write-GulOSLog -Level OK -Component 'onedrive' -Message 'OneDrive kept installed with autostart disabled.'
    exit 0
}

# Remove mode: stop OneDrive process and invoke official uninstaller
Get-Process -Name 'OneDrive' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
$setups = @(
    (Join-Path $env:SystemRoot 'SysWOW64\OneDriveSetup.exe'),
    (Join-Path $env:SystemRoot 'System32\OneDriveSetup.exe')
)
$setupExe = $setups | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if ($setupExe) {
    try {
        Start-Process -FilePath $setupExe -ArgumentList '/uninstall' -Wait -WindowStyle Hidden
        Write-GulOSLog -Level OK -Component 'onedrive' -Message ("OneDrive uninstalled via {0} (local files untouched)." -f $setupExe)
    } catch {
        Write-GulOSLog -Level WARN -Component 'onedrive' -Message ("OneDrive uninstall failed: {0}" -f $_.Exception.Message)
    }
} else {
    Write-GulOSLog -Level INFO -Component 'onedrive' -Message 'OneDriveSetup.exe not found; already removed or absent.'
}
exit 0
