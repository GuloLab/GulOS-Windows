# GulOS FOR WINDOWS - 07 Optional EverythingToolbar Installer (via winget)
# Safe In-Place: hides ONLY the taskbar Search button (SearchboxTaskbarMode=0)
# and ONLY if BOTH voidtools.Everything and srwi.EverythingToolbar.Launcher are installed.
# Never modifies Start Menu search or the WSearch service. Pure ASCII, PowerShell 5.1.

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-GulOSDirs
Repair-CurrentUserEnvironment

$everythingId = 'voidtools.Everything'
$toolbarId = 'srwi.EverythingToolbar.Launcher'
$skippedFlag = Join-Path $script:GulOSLogsDir 'everything-toolbar-skipped.flag'
$installedFlag = Join-Path $script:GulOSLogsDir 'everything-toolbar-installed.flag'

if (Test-Path -LiteralPath $skippedFlag) { Remove-Item -LiteralPath $skippedFlag -Force -ErrorAction SilentlyContinue }
if (Test-Path -LiteralPath $installedFlag) { Remove-Item -LiteralPath $installedFlag -Force -ErrorAction SilentlyContinue }

function Find-WingetExe {
    if (-not [string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
        $aliasPath = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\winget.exe'
        if (Test-Path -LiteralPath $aliasPath) { return $aliasPath }
    }
    $cmd = Get-Command -Name 'winget.exe' -ErrorAction SilentlyContinue
    if ($null -ne $cmd -and -not [string]::IsNullOrWhiteSpace($cmd.Source)) {
        return $cmd.Source
    }
    try {
        Add-AppxPackage -RegisterByFamilyName -MainPackage 'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe' -ErrorAction SilentlyContinue
        if (-not [string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
            $aliasPath = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\winget.exe'
            if (Test-Path -LiteralPath $aliasPath) { return $aliasPath }
        }
    } catch { }
    $appDirs = Get-ChildItem -Path "$env:ProgramFiles\WindowsApps" -Filter 'Microsoft.DesktopAppInstaller_*_x64__8wekyb3d8bbwe' -Directory -ErrorAction SilentlyContinue |
        Sort-Object -Property Name -Descending
    foreach ($d in $appDirs) {
        $candidate = Join-Path $d.FullName 'winget.exe'
        if (Test-Path -LiteralPath $candidate) {
            return $candidate
        }
    }
    return $null
}

function Get-InteractiveUserProfileDir {
    param([string]$UserSid)
    if (-not [string]::IsNullOrWhiteSpace($UserSid)) {
        $profileKey = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\$UserSid"
        if (Test-Path -LiteralPath $profileKey) {
            $img = (Get-ItemProperty -LiteralPath $profileKey -Name 'ProfileImagePath' -ErrorAction SilentlyContinue).ProfileImagePath
            if (-not [string]::IsNullOrWhiteSpace($img)) {
                return [string]$img
            }
        }
    }
    return $env:USERPROFILE
}

function Test-AppInstalled {
    param(
        [string]$WingetExe,
        [string]$PackageId,
        [string[]]$ExePaths
    )
    foreach ($ep in $ExePaths) {
        if (-not [string]::IsNullOrWhiteSpace($ep) -and (Test-Path -LiteralPath $ep)) {
            return $true
        }
    }
    if (-not [string]::IsNullOrWhiteSpace($WingetExe)) {
        $listOut = (& $WingetExe list --id $PackageId --exact --source winget --accept-source-agreements --disable-interactivity 2>&1) -join ' | '
        if ($LASTEXITCODE -eq 0 -and $listOut -match [regex]::Escape($PackageId)) {
            return $true
        }
    }
    return $false
}

function Install-WingetPackage {
    param(
        [string]$WingetExe,
        [string]$PackageId,
        [string]$PreferredScope,
        [string[]]$ExePaths
    )
    if (Test-AppInstalled -WingetExe $WingetExe -PackageId $PackageId -ExePaths $ExePaths) {
        Write-GulOSLog -Level INFO -Component 'everything' -Message ("{0} is already installed." -f $PackageId)
        return $true
    }
    if ([string]::IsNullOrWhiteSpace($WingetExe)) {
        Write-GulOSLog -Level WARN -Component 'everything' -Message ("winget.exe not found (user={0}); cannot install {1}." -f $env:USERNAME, $PackageId)
        return $false
    }

    $attempts = @($PreferredScope, 'default')
    $lastCode = -1
    $lastMsg = ''
    for ($round = 1; $round -le 2; $round++) {
        foreach ($mode in $attempts) {
            try {
                $wArgs = @('install', '--id', $PackageId, '--exact', '--source', 'winget', '--silent', '--accept-package-agreements', '--accept-source-agreements', '--disable-interactivity')
                if ($mode -ne 'default') { $wArgs += @('--scope', $mode) }
                $rawOut = @(& $WingetExe @wArgs 2>&1)
                $lastCode = $LASTEXITCODE
                $lastMsg = Format-WingetSnippet $rawOut
                if ($lastCode -eq 0 -or (Test-AppInstalled -WingetExe $WingetExe -PackageId $PackageId -ExePaths $ExePaths)) {
                    Write-GulOSLog -Level OK -Component 'everything' -Message ("Installed {0} [{1} scope, user={2}]." -f $PackageId, $mode, $env:USERNAME)
                    return $true
                }
                if ($lastCode -eq -1978335189) {
                    Write-GulOSLog -Level INFO -Component 'everything' -Message ("{0} is already installed / no applicable update." -f $PackageId)
                    return $true
                }
            } catch {
                $lastCode = -1
                $lastMsg = Format-WingetSnippet $_.Exception.Message
            }
        }
        if ($round -eq 1) {
            Write-GulOSLog -Level INFO -Component 'everything' -Message ("Retrying {0} in 5s (exit={1}: {2})" -f $PackageId, $lastCode, $lastMsg)
            if ($lastCode -eq -1978335217) {
                & $WingetExe source update --name winget --disable-interactivity 2>&1 | Out-Null
            }
            Start-Sleep -Seconds 5
        }
    }
    Write-GulOSLog -Level WARN -Component 'everything' -Message ("winget install failed for {0} (user={1}, exit={2}): {3}" -f $PackageId, $env:USERNAME, $lastCode, $lastMsg)
    return $false
}

$wingetExe = Find-WingetExe
$userSid = Get-InteractiveUserSid
$userProfile = Get-InteractiveUserProfileDir -UserSid $userSid

$everythingExes = @(
    (Join-Path $env:ProgramFiles 'Everything\Everything.exe'),
    (Join-Path ${env:ProgramFiles(x86)} 'Everything\Everything.exe')
)
$toolbarExes = @(
    (Join-Path $env:ProgramFiles 'EverythingToolbar\EverythingToolbar.Launcher.exe'),
    (Join-Path ${env:ProgramFiles(x86)} 'EverythingToolbar\EverythingToolbar.Launcher.exe'),
    (Join-Path $userProfile 'AppData\Local\Programs\EverythingToolbar\EverythingToolbar.Launcher.exe')
)

# Step 1: Ensure voidtools Everything (standard edition, not Lite) is installed
$everythingOk = Install-WingetPackage -WingetExe $wingetExe -PackageId $everythingId -PreferredScope 'machine' -ExePaths $everythingExes
if ($everythingOk) {
    $evSvc = Get-Service -Name 'Everything' -ErrorAction SilentlyContinue
    if ($null -ne $evSvc) {
        try {
            Set-Service -Name 'Everything' -StartupType Automatic -ErrorAction SilentlyContinue
            if ($evSvc.Status -ne 'Running') {
                Start-Service -Name 'Everything' -ErrorAction SilentlyContinue
            }
            Write-GulOSLog -Level OK -Component 'everything' -Message 'Everything indexing service ensured Automatic and started.'
        } catch {
            Write-GulOSLog -Level WARN -Component 'everything' -Message ("Could not start Everything service: {0}" -f $_.Exception.Message)
        }
    }
}

# Step 2: Ensure EverythingToolbar Launcher is installed
$toolbarOk = Install-WingetPackage -WingetExe $wingetExe -PackageId $toolbarId -PreferredScope 'machine' -ExePaths $toolbarExes

# Re-verify both binaries/packages before hiding native taskbar Search button
$everythingVerified = $everythingOk -and (Test-AppInstalled -WingetExe $wingetExe -PackageId $everythingId -ExePaths $everythingExes)
$toolbarVerified = $toolbarOk -and (Test-AppInstalled -WingetExe $wingetExe -PackageId $toolbarId -ExePaths $toolbarExes)

# Step 3: Safe In-Place safeguard
if (-not ($everythingVerified -and $toolbarVerified)) {
    $missing = @()
    if (-not $everythingVerified) { $missing += $everythingId }
    if (-not $toolbarVerified) { $missing += $toolbarId }
    $msg = "Missing package(s): {0}. Native Windows taskbar Search button was kept intact." -f ($missing -join ', ')
    $msg | Set-Content -LiteralPath $skippedFlag -Encoding ASCII
    Write-GulOSLog -Level WARN -Component 'everything' -Message $msg
    exit 0
}

# Hide ONLY the taskbar Search button (Start Menu search remains intact)
try {
    $hiveRoot = if (-not [string]::IsNullOrWhiteSpace($userSid) -and (Test-Path -LiteralPath ("Registry::HKEY_USERS\{0}" -f $userSid))) {
        "Registry::HKEY_USERS\{0}" -f $userSid
    } else {
        'HKCU:'
    }
    $searchKey = Join-Path $hiveRoot 'Software\Microsoft\Windows\CurrentVersion\Search'
    if (-not (Test-Path -LiteralPath $searchKey)) {
        New-Item -Path $searchKey -Force | Out-Null
    }
    New-ItemProperty -LiteralPath $searchKey -Name 'SearchboxTaskbarMode' -PropertyType DWord -Value 0 -Force | Out-Null

    $okMsg = 'Installed voidtools.Everything and srwi.EverythingToolbar.Launcher. Taskbar Search button hidden (SearchboxTaskbarMode=0); Start Menu search remains intact.'
    $okMsg | Set-Content -LiteralPath $installedFlag -Encoding ASCII
    Write-GulOSLog -Level OK -Component 'everything' -Message $okMsg
} catch {
    $errMsg = "Installed packages, but failed to update SearchboxTaskbarMode: {0}" -f $_.Exception.Message
    $errMsg | Set-Content -LiteralPath $skippedFlag -Encoding ASCII
    Write-GulOSLog -Level WARN -Component 'everything' -Message $errMsg
}

exit 0
