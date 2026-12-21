# GulOS Playbook - 04 OneDrive Manager
# Safe In-Place: NEVER deletes personal files inside the user's OneDrive folder.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('DisableAutostart', 'Uninstall')]
    [string]$Action
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-GulOSDirs

if ($Action -eq 'DisableAutostart') {
    $sid = Get-InteractiveUserSid
    if ([string]::IsNullOrWhiteSpace($sid)) {
        Write-GulOSLog -Level WARN -Component 'onedrive' -Message 'Could not resolve interactive user SID; skipping autostart removal.'
        exit 0
    }
    $runPath = "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\CurrentVersion\Run"
    if (Test-Path -LiteralPath $runPath) {
        $prop = Get-ItemProperty -LiteralPath $runPath -Name 'OneDrive' -ErrorAction SilentlyContinue
        if ($null -ne $prop) {
            Remove-ItemProperty -LiteralPath $runPath -Name 'OneDrive' -ErrorAction SilentlyContinue
            Write-GulOSLog -Level OK -Component 'onedrive' -Message 'Removed OneDrive autostart entry from interactive user Run key.'
        } else {
            Write-GulOSLog -Level INFO -Component 'onedrive' -Message 'OneDrive autostart entry already absent.'
        }
    }
    exit 0
}

if ($Action -eq 'Uninstall') {
    # Check existing user OneDrive folders and log warning (files remain untouched)
    $userDirs = Get-ChildItem -Path "$env:SystemDrive\Users" -Directory -ErrorAction SilentlyContinue
    foreach ($u in $userDirs) {
        $odDir = Join-Path $u.FullName 'OneDrive'
        if (Test-Path -LiteralPath $odDir) {
            $count = (Get-ChildItem -LiteralPath $odDir -Force -ErrorAction SilentlyContinue | Measure-Object).Count
            if ($count -gt 0) {
                Write-GulOSLog -Level WARN -Component 'onedrive' -Message ("User folder {0} contains {1} item(s). Files will NOT be deleted." -f $odDir, $count)
            }
        }
    }

    # Stop running OneDrive processes cleanly
    $procs = Get-Process -Name 'OneDrive' -ErrorAction SilentlyContinue
    if ($null -ne $procs) {
        Stop-Process -Name 'OneDrive' -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
    }

    # Run official OneDriveSetup.exe /uninstall
    $setupCandidates = @(
        "$env:SystemRoot\SysWOW64\OneDriveSetup.exe",
        "$env:SystemRoot\System32\OneDriveSetup.exe"
    )
    $foundSetup = $null
    foreach ($c in $setupCandidates) {
        if (Test-Path -LiteralPath $c) {
            $foundSetup = $c
            break
        }
    }

    if ($null -eq $foundSetup) {
        Write-GulOSLog -Level INFO -Component 'onedrive' -Message 'OneDriveSetup.exe not found (OneDrive may already be removed).'
        exit 0
    }

    try {
        $proc = Start-Process -FilePath $foundSetup -ArgumentList '/uninstall' -Wait -PassThru -WindowStyle Hidden
        Write-GulOSLog -Level OK -Component 'onedrive' -Message ("OneDriveSetup.exe /uninstall exited with code {0}. Personal files preserved." -f $proc.ExitCode)
    } catch {
        Write-GulOSLog -Level WARN -Component 'onedrive' -Message ("OneDrive uninstall failed: {0}" -f $_.Exception.Message)
    }
}

exit 0
