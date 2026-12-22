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
            try {
                Remove-ItemProperty -LiteralPath $runPath -Name 'OneDrive' -ErrorAction Stop
                Write-GulOSLog -Level OK -Component 'onedrive' -Message 'Removed OneDrive autostart entry from interactive user Run key.'
            } catch {
                Write-GulOSLog -Level WARN -Component 'onedrive' -Message ("Could not remove OneDrive autostart entry: {0}" -f $_.Exception.Message)
            }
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
        $proc = Start-Process -FilePath $foundSetup -ArgumentList '/uninstall' -Wait -PassThru -WindowStyle Hidden -ErrorAction Stop
        # The exit code alone proves nothing: look for remaining OneDrive.exe copies
        $left = @("$env:ProgramFiles\Microsoft OneDrive\OneDrive.exe", "${env:ProgramFiles(x86)}\Microsoft OneDrive\OneDrive.exe") +
            @($userDirs | ForEach-Object { Join-Path $_.FullName 'AppData\Local\Microsoft\OneDrive\OneDrive.exe' })
        for ($i = 0; $i -lt 10 -and @($left | Where-Object { Test-Path -LiteralPath $_ }).Count -gt 0; $i++) { Start-Sleep -Seconds 1 }
        $left = @($left | Where-Object { Test-Path -LiteralPath $_ })
        if ($left.Count -gt 0) {
            Write-GulOSLog -Level WARN -Component 'onedrive' -Message ("OneDrive is still installed after /uninstall (exit code {0}): {1}. Personal files preserved." -f $proc.ExitCode, ($left -join ', '))
        } else {
            Write-GulOSLog -Level OK -Component 'onedrive' -Message ("OneDrive uninstalled (exit code {0}). Personal files preserved." -f $proc.ExitCode)
        }
    } catch {
        Write-GulOSLog -Level WARN -Component 'onedrive' -Message ("OneDrive uninstall failed: {0}" -f $_.Exception.Message)
    }
}

exit 0
