# GulOS Toolkit - Restore from Baseline Backup
# Reads C:\ProgramData\GulOS\Backups\baseline\ and restores selected items.

param(
    [ValidateSet('', 'All', 'Services', 'Tasks', 'Power', 'Dns', 'Registry', 'Appearance', 'SystemRestore')][string]$Action = '',
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$p = New-Object Security.Principal.WindowsPrincipal($id)
if (-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'Administrator privileges required.' -ForegroundColor Red
    Read-Host 'Press Enter to continue' | Out-Null
    exit 1
}

$baselineDir = 'C:\ProgramData\GulOS\Backups\baseline'

function ConvertTo-RegDWordInt32 {
    param([Parameter(Mandatory = $true)]$Value)
    # Safely converts UInt32 / Int64 / signed Int32 JSON numbers to Int32 for REG_DWORD without overflow
    $raw = [int64]$Value
    $u32 = [uint32]($raw -band 0xFFFFFFFFL)
    return [BitConverter]::ToInt32([BitConverter]::GetBytes($u32), 0)
}

function Restore-Services {
    $file = Join-Path $baselineDir 'services.json'
    if (-not (Test-Path -LiteralPath $file)) {
        Write-Host 'services.json not found in baseline.' -ForegroundColor Yellow
        return
    }
    $items = Get-Content -LiteralPath $file -Raw | ConvertFrom-Json
    foreach ($s in $items) {
        $startup = switch ($s.StartMode) {
            'Auto'     { 'Automatic' }
            'Manual'   { 'Manual' }
            'Disabled' { 'Disabled' }
            default    { 'Manual' }
        }
        try {
            Set-Service -Name $s.Name -StartupType $startup -ErrorAction SilentlyContinue
            if ($s.State -eq 'Running') {
                Start-Service -Name $s.Name -ErrorAction SilentlyContinue
            }
            Write-Host ("  Restored service {0} -> {1} ({2})" -f $s.Name, $startup, $s.State) -ForegroundColor Green
        } catch {
            Write-Host ("  Failed service {0}: {1}" -f $s.Name, $_.Exception.Message) -ForegroundColor Yellow
        }
    }
}

function Restore-Tasks {
    $file = Join-Path $baselineDir 'tasks.json'
    if (-not (Test-Path -LiteralPath $file)) {
        Write-Host 'tasks.json not found in baseline.' -ForegroundColor Yellow
        return
    }
    $items = Get-Content -LiteralPath $file -Raw | ConvertFrom-Json
    foreach ($t in $items) {
        try {
            if ($t.State -eq 'Disabled') {
                Disable-ScheduledTask -TaskPath $t.TaskPath -TaskName $t.TaskName -ErrorAction SilentlyContinue | Out-Null
            } else {
                Enable-ScheduledTask -TaskPath $t.TaskPath -TaskName $t.TaskName -ErrorAction SilentlyContinue | Out-Null
            }
            Write-Host ("  Restored task {0}{1} -> {2}" -f $t.TaskPath, $t.TaskName, $t.State) -ForegroundColor Green
        } catch {
            Write-Host ("  Skipped task {0}{1}" -f $t.TaskPath, $t.TaskName) -ForegroundColor Yellow
        }
    }
}

function Restore-Power {
    $file = Join-Path $baselineDir 'power.json'
    if (-not (Test-Path -LiteralPath $file)) {
        Write-Host 'power.json not found in baseline.' -ForegroundColor Yellow
        return
    }
    $obj = Get-Content -LiteralPath $file -Raw | ConvertFrom-Json
    if (-not [string]::IsNullOrWhiteSpace($obj.Guid)) {
        & powercfg.exe /setactive $obj.Guid | Out-Null
        Write-Host ("  Restored active power plan: {0}" -f $obj.Guid) -ForegroundColor Green
    }
}

function Restore-Dns {
    $file = Join-Path $baselineDir 'dns.json'
    if (-not (Test-Path -LiteralPath $file)) {
        Write-Host 'dns.json not found in baseline.' -ForegroundColor Yellow
        return
    }
    $items = Get-Content -LiteralPath $file -Raw | ConvertFrom-Json
    foreach ($d in $items) {
        $adapter = Get-NetAdapter -InterfaceIndex ([int]$d.InterfaceIndex) -ErrorAction SilentlyContinue
        if ($null -eq $adapter) {
            continue
        }
        try {
            $hasStaticV4 = -not [string]::IsNullOrWhiteSpace([string]$d.StaticNameServerV4)
            if (-not $hasStaticV4) {
                Set-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -ResetServerAddresses -ErrorAction SilentlyContinue
                Write-Host ("  Reset DNS to DHCP on {0}" -f $adapter.Name) -ForegroundColor Green
            } else {
                $servers = @()
                foreach ($s in ($d.StaticNameServerV4 -split ',')) {
                    $st = $s.Trim()
                    if (-not [string]::IsNullOrWhiteSpace($st)) { $servers += $st }
                }
                if (-not [string]::IsNullOrWhiteSpace([string]$d.StaticNameServerV6)) {
                    foreach ($s6 in ($d.StaticNameServerV6 -split ',')) {
                        $s6t = $s6.Trim()
                        if (-not [string]::IsNullOrWhiteSpace($s6t)) { $servers += $s6t }
                    }
                }
                if ($servers.Count -gt 0) {
                    Set-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -ServerAddresses $servers -ErrorAction SilentlyContinue
                    Write-Host ("  Restored static DNS on {0}: {1}" -f $adapter.Name, ($servers -join ', ')) -ForegroundColor Green
                }
            }
        } catch {
            Write-Host ("  Failed DNS restore on {0}: {1}" -f $adapter.Name, $_.Exception.Message) -ForegroundColor Yellow
        }
    }
}

function Restore-Registry {
    $regDir = Join-Path $baselineDir 'registry'
    if (-not (Test-Path -LiteralPath $regDir)) {
        Write-Host 'registry backup folder not found in baseline.' -ForegroundColor Yellow
    } else {
        $regFiles = Get-ChildItem -LiteralPath $regDir -Filter '*.reg' -ErrorAction SilentlyContinue
        foreach ($rf in $regFiles) {
            & reg.exe import $rf.FullName | Out-Null
            if ($LASTEXITCODE -eq 0) {
                Write-Host ("  Imported {0}" -f $rf.Name) -ForegroundColor Green
            } else {
                Write-Host ("  Failed to import {0}" -f $rf.Name) -ForegroundColor Yellow
            }
        }
    }

    # Remove only HKLM\SOFTWARE\Policies\* keys that did NOT exist in baseline
    $manifestPath = Join-Path $baselineDir 'registry-manifest.json'
    if (Test-Path -LiteralPath $manifestPath) {
        $manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
        foreach ($entry in $manifest) {
            if ($entry.Existed -eq $false -and $entry.IsPolicyKey -eq $true -and ($entry.Path -like 'HKLM\SOFTWARE\Policies\*')) {
                $psPath = $entry.Path -replace '^HKLM\\', 'HKLM:\'
                if (Test-Path -LiteralPath $psPath) {
                    Remove-Item -LiteralPath $psPath -Recurse -Force -ErrorAction SilentlyContinue
                    Write-Host ("  Removed added policy key: {0}" -f $entry.Path) -ForegroundColor Green
                }
            }
        }
    }
}

function Restore-Appearance {
    $file = Join-Path $baselineDir 'appearance.json'
    if (-not (Test-Path -LiteralPath $file)) {
        Write-Host 'appearance.json not found in baseline.' -ForegroundColor Yellow
        return
    }
    $ap = Get-Content -LiteralPath $file -Raw | ConvertFrom-Json
    $rootUser = if (-not [string]::IsNullOrWhiteSpace($ap.UserSid) -and (Test-Path -LiteralPath ("Registry::HKEY_USERS\{0}" -f $ap.UserSid))) {
        "Registry::HKEY_USERS\{0}" -f $ap.UserSid
    } else {
        'HKCU:'
    }

    # Wallpaper
    if (-not [string]::IsNullOrWhiteSpace($ap.WallPaper)) {
        $deskKey = Join-Path $rootUser 'Control Panel\Desktop'
        if (Test-Path -LiteralPath $deskKey) {
            Set-ItemProperty -LiteralPath $deskKey -Name 'WallPaper' -Value $ap.WallPaper -ErrorAction SilentlyContinue
            if ($null -ne $ap.WallpaperStyle) {
                Set-ItemProperty -LiteralPath $deskKey -Name 'WallpaperStyle' -Value $ap.WallpaperStyle -ErrorAction SilentlyContinue
            }
            if ($null -ne $ap.TileWallpaper) {
                Set-ItemProperty -LiteralPath $deskKey -Name 'TileWallpaper' -Value $ap.TileWallpaper -ErrorAction SilentlyContinue
            }
            Write-Host ("  Restored wallpaper: {0}" -f $ap.WallPaper) -ForegroundColor Green
        }
    }

    # Light/Dark theme
    $persKey = Join-Path $rootUser 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
    if (Test-Path -LiteralPath $persKey) {
        if ($null -ne $ap.AppsUseLightTheme) {
            New-ItemProperty -LiteralPath $persKey -Name 'AppsUseLightTheme' -PropertyType DWord -Value ([int]$ap.AppsUseLightTheme) -Force -ErrorAction SilentlyContinue | Out-Null
        }
        if ($null -ne $ap.SystemUsesLightTheme) {
            New-ItemProperty -LiteralPath $persKey -Name 'SystemUsesLightTheme' -PropertyType DWord -Value ([int]$ap.SystemUsesLightTheme) -Force -ErrorAction SilentlyContinue | Out-Null
        }
    }

    # Accent / Colorization (safe unsigned->Int32 conversion for PS 5.1)
    if ($null -ne $ap.AccentColor) {
        $accInt = ConvertTo-RegDWordInt32 -Value $ap.AccentColor
        $dwmKey = Join-Path $rootUser 'Software\Microsoft\Windows\DWM'
        if (Test-Path -LiteralPath $dwmKey) {
            New-ItemProperty -LiteralPath $dwmKey -Name 'AccentColor' -PropertyType DWord -Value $accInt -Force -ErrorAction SilentlyContinue | Out-Null
        }
        $accentKey = Join-Path $rootUser 'Software\Microsoft\Windows\CurrentVersion\Explorer\Accent'
        if (Test-Path -LiteralPath $accentKey) {
            New-ItemProperty -LiteralPath $accentKey -Name 'AccentColorMenu' -PropertyType DWord -Value $accInt -Force -ErrorAction SilentlyContinue | Out-Null
        }
    }
    if ($null -ne $ap.ColorizationColor) {
        $colInt = ConvertTo-RegDWordInt32 -Value $ap.ColorizationColor
        $dwmKey = Join-Path $rootUser 'Software\Microsoft\Windows\DWM'
        if (Test-Path -LiteralPath $dwmKey) {
            New-ItemProperty -LiteralPath $dwmKey -Name 'ColorizationColor' -PropertyType DWord -Value $colInt -Force -ErrorAction SilentlyContinue | Out-Null
        }
    }

    # Lockscreen CSP override
    $cspKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP'
    if ([string]::IsNullOrWhiteSpace($ap.LockScreenImagePath)) {
        if (Test-Path -LiteralPath $cspKey) {
            Remove-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImagePath' -ErrorAction SilentlyContinue
            Remove-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImageUrl' -ErrorAction SilentlyContinue
            Remove-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImageStatus' -ErrorAction SilentlyContinue
        }
        Write-Host '  Cleared PersonalizationCSP lockscreen override.' -ForegroundColor Green
    } else {
        if (-not (Test-Path -LiteralPath $cspKey)) { New-Item -Path $cspKey -Force | Out-Null }
        New-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImagePath' -PropertyType String -Value $ap.LockScreenImagePath -Force -ErrorAction SilentlyContinue | Out-Null
        New-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImageUrl' -PropertyType String -Value $ap.LockScreenImagePath -Force -ErrorAction SilentlyContinue | Out-Null
        New-ItemProperty -LiteralPath $cspKey -Name 'LockScreenImageStatus' -PropertyType DWord -Value 1 -Force -ErrorAction SilentlyContinue | Out-Null
        Write-Host ("  Restored lockscreen: {0}" -f $ap.LockScreenImagePath) -ForegroundColor Green
    }

    # Taskbar "End task" setting
    $apProps = @($ap.PSObject.Properties.Name)
    if ($apProps -contains 'TaskbarEndTask') {
        $tbDevKey = Join-Path $rootUser 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings'
        if ($null -eq $ap.TaskbarEndTask) {
            if (Test-Path -LiteralPath $tbDevKey) {
                Remove-ItemProperty -LiteralPath $tbDevKey -Name 'TaskbarEndTask' -ErrorAction SilentlyContinue
            }
            Write-Host '  Cleared TaskbarEndTask override (returned to Windows default).' -ForegroundColor Green
        } else {
            if (-not (Test-Path -LiteralPath $tbDevKey)) { New-Item -Path $tbDevKey -Force | Out-Null }
            $endTaskInt = ConvertTo-RegDWordInt32 -Value $ap.TaskbarEndTask
            New-ItemProperty -LiteralPath $tbDevKey -Name 'TaskbarEndTask' -PropertyType DWord -Value $endTaskInt -Force -ErrorAction SilentlyContinue | Out-Null
            Write-Host ("  Restored TaskbarEndTask -> {0}" -f $endTaskInt) -ForegroundColor Green
        }
    }

    # Taskbar Search button mode
    if ($apProps -contains 'SearchboxTaskbarMode') {
        $searchKey = Join-Path $rootUser 'Software\Microsoft\Windows\CurrentVersion\Search'
        if ($null -eq $ap.SearchboxTaskbarMode) {
            if (Test-Path -LiteralPath $searchKey) {
                Remove-ItemProperty -LiteralPath $searchKey -Name 'SearchboxTaskbarMode' -ErrorAction SilentlyContinue
            }
            Write-Host '  Cleared SearchboxTaskbarMode override (returned to Windows default).' -ForegroundColor Green
        } else {
            if (-not (Test-Path -LiteralPath $searchKey)) { New-Item -Path $searchKey -Force | Out-Null }
            $searchInt = ConvertTo-RegDWordInt32 -Value $ap.SearchboxTaskbarMode
            New-ItemProperty -LiteralPath $searchKey -Name 'SearchboxTaskbarMode' -PropertyType DWord -Value $searchInt -Force -ErrorAction SilentlyContinue | Out-Null
            Write-Host ("  Restored SearchboxTaskbarMode -> {0}" -f $searchInt) -ForegroundColor Green
        }
        if ((Test-Path -LiteralPath "$env:ProgramFiles\EverythingToolbar\EverythingToolbar.Launcher.exe") -or
            (Test-Path -LiteralPath "${env:ProgramFiles(x86)}\EverythingToolbar\EverythingToolbar.Launcher.exe")) {
            Write-Host '  Tip: to uninstall EverythingToolbar, run: winget uninstall srwi.EverythingToolbar.Launcher' -ForegroundColor DarkGray
        }
    }

    Write-Host '  Appearance baseline restore finished (sign out/in to refresh).' -ForegroundColor Green
}

if (-not [string]::IsNullOrWhiteSpace($Action)) {
    switch ($Action) {
        'All' {
            Restore-Services
            Restore-Tasks
            Restore-Power
            Restore-Dns
            Restore-Registry
            Restore-Appearance
            Write-Output 'Full baseline restore finished. Reboot Windows to apply all changes.'
        }
        'Services'      { Restore-Services }
        'Tasks'         { Restore-Tasks }
        'Power'         { Restore-Power }
        'Dns'           { Restore-Dns }
        'Registry'      { Restore-Registry }
        'Appearance'    { Restore-Appearance }
        'SystemRestore' { Start-Process rstrui.exe; Write-Output 'Launched Windows System Restore (rstrui.exe).' }
    }
    exit 0
}

Write-Host ''
Write-Host '--- Restore from GulOS Baseline Backup ---' -ForegroundColor Cyan
Write-Host ("Baseline path: {0}" -f $baselineDir)
if (-not (Test-Path -LiteralPath $baselineDir)) {
    Write-Host 'No baseline backup found yet.' -ForegroundColor Yellow
    Write-Host 'You can still launch Windows System Restore (rstrui.exe).'
}
Write-Host ''
Write-Host '  1. Restore ALL (services + tasks + power + DNS + registry + appearance)'
Write-Host '  2. Restore services only'
Write-Host '  3. Restore scheduled tasks only'
Write-Host '  4. Restore active power plan only'
Write-Host '  5. Restore DNS settings only'
Write-Host '  6. Re-import baseline .reg exports & remove added policy keys'
Write-Host '  7. Restore appearance only (wallpaper / theme / accent / lockscreen)'
Write-Host '  8. Launch Windows System Restore (rstrui.exe)'
Write-Host '  0. Cancel'
$c = Read-Host 'Select'

switch ($c) {
    '1' {
        Restore-Services
        Restore-Tasks
        Restore-Power
        Restore-Dns
        Restore-Registry
        Restore-Appearance
        Write-Host 'Full baseline restore finished. Reboot Windows to apply all changes.' -ForegroundColor Green
    }
    '2' { Restore-Services }
    '3' { Restore-Tasks }
    '4' { Restore-Power }
    '5' { Restore-Dns }
    '6' { Restore-Registry }
    '7' { Restore-Appearance }
    '8' { Start-Process rstrui.exe }
    default { }
}

Read-Host 'Press Enter to continue' | Out-Null
