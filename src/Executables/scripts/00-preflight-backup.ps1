# GulOS Playbook - 00 Preflight & Immutable Baseline Backup
# Safe In-Place: never overwrites an existing baseline directory.

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-GulOSDirs
Write-GulOSLog -Component 'preflight' -Message '=== GulOS Playbook v0.1.0 preflight started ==='

# 1. OS build check (warn only, do not corrupt or crash)
try {
    $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
    $build = [int]$os.BuildNumber
    Write-GulOSLog -Component 'preflight' -Message ("Detected OS: {0} (Build {1})" -f $os.Caption, $build)
    if ($build -notin @(26100, 26200, 26300)) {
        Write-GulOSLog -Level WARN -Component 'preflight' -Message ("Build {0} is outside tested 24H2/25H2/26H2 (26100/26200/26300). Proceeding carefully." -f $build)
    }
} catch {
    Write-GulOSLog -Level WARN -Component 'preflight' -Message ("Could not query OS build: {0}" -f $_.Exception.Message)
}

# 2. System Restore point (best effort; respects 24h cooldown or disabled restore)
try {
    $sysDrive = $env:SystemDrive
    if (-not [string]::IsNullOrWhiteSpace($sysDrive)) {
        Enable-ComputerRestore -Drive "$sysDrive\" -ErrorAction SilentlyContinue
    }
    Checkpoint-Computer -Description 'GulOS Playbook Pre-Install' -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
    Write-GulOSLog -Level OK -Component 'preflight' -Message 'System Restore point created.'
} catch {
    Write-GulOSLog -Level WARN -Component 'preflight' -Message ("System Restore point skipped/failed: {0}" -f $_.Exception.Message)
}

# 3. Determine backup directory (preserve immutable baseline)
if (-not (Test-Path -LiteralPath $script:GulOSBaselineDir)) {
    $backupDir = $script:GulOSBaselineDir
    $backupKind = 'baseline'
} else {
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $backupDir = Join-Path $script:GulOSSnapshotsDir $stamp
    $backupKind = 'snapshot'
}
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$regBackupDir = Join-Path $backupDir 'registry'
New-Item -ItemType Directory -Path $regBackupDir -Force | Out-Null
Write-GulOSLog -Component 'preflight' -Message ("Backup destination ({0}): {1}" -f $backupKind, $backupDir)

# 4. Save targeted services state (single CIM query)
$servicesBackup = @()
$svcFilter = ($script:GulOSTargetServices | ForEach-Object { "Name='$_'" }) -join ' OR '
$svcRows = @(Get-CimInstance -ClassName Win32_Service -Filter $svcFilter -ErrorAction SilentlyContinue)
foreach ($svc in $svcRows) {
    $servicesBackup += [PSCustomObject]@{
        Name      = $svc.Name
        StartMode = $svc.StartMode
        State     = $svc.State
    }
}
ConvertTo-Json -InputObject @($servicesBackup) -Depth 4 | Set-Content -LiteralPath (Join-Path $backupDir 'services.json') -Encoding UTF8

# 5. Save targeted scheduled tasks state (single query indexed by full path)
$tasksBackup = @()
$taskIndex = @{}
try {
    foreach ($st in (Get-ScheduledTask -ErrorAction SilentlyContinue)) {
        $taskIndex[($st.TaskPath + $st.TaskName).ToLowerInvariant()] = $st
    }
} catch { }
foreach ($fullTask in $script:GulOSTargetTasks) {
    $key = $fullTask.ToLowerInvariant()
    if ($taskIndex.ContainsKey($key)) {
        $task = $taskIndex[$key]
        $tasksBackup += [PSCustomObject]@{
            TaskPath = $task.TaskPath
            TaskName = $task.TaskName
            State    = [string]$task.State
        }
    }
}
ConvertTo-Json -InputObject @($tasksBackup) -Depth 4 | Set-Content -LiteralPath (Join-Path $backupDir 'tasks.json') -Encoding UTF8

# 6. Save active power plan GUID
try {
    $activePower = (& powercfg.exe /getactivescheme) -join ' '
    $guidMatch = [regex]::Match($activePower, '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}')
    $powerObj = [PSCustomObject]@{
        Raw  = $activePower
        Guid = if ($guidMatch.Success) { $guidMatch.Value } else { '' }
    }
    $powerObj | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath (Join-Path $backupDir 'power.json') -Encoding UTF8
} catch {
    Write-GulOSLog -Level WARN -Component 'preflight' -Message ("Power scheme backup failed: {0}" -f $_.Exception.Message)
}

# 7. Save DNS settings per interface (including static NameServer flags)
try {
    $dnsBackup = @()
    $adapters = Get-NetAdapter -ErrorAction SilentlyContinue
    foreach ($ad in $adapters) {
        $servers4 = Get-DnsClientServerAddress -InterfaceIndex $ad.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue
        $servers6 = Get-DnsClientServerAddress -InterfaceIndex $ad.ifIndex -AddressFamily IPv6 -ErrorAction SilentlyContinue
        $staticV4 = ''
        $staticV6 = ''
        if (-not [string]::IsNullOrWhiteSpace($ad.InterfaceGuid)) {
            $iface4 = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\{0}" -f $ad.InterfaceGuid
            if (Test-Path -LiteralPath $iface4) {
                $val4 = (Get-ItemProperty -LiteralPath $iface4 -Name 'NameServer' -ErrorAction SilentlyContinue).NameServer
                if (-not [string]::IsNullOrWhiteSpace($val4)) { $staticV4 = [string]$val4 }
            }
            $iface6 = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters\Interfaces\{0}" -f $ad.InterfaceGuid
            if (Test-Path -LiteralPath $iface6) {
                $val6 = (Get-ItemProperty -LiteralPath $iface6 -Name 'NameServer' -ErrorAction SilentlyContinue).NameServer
                if (-not [string]::IsNullOrWhiteSpace($val6)) { $staticV6 = [string]$val6 }
            }
        }
        $dnsBackup += [PSCustomObject]@{
            Name               = $ad.Name
            InterfaceIndex     = $ad.ifIndex
            InterfaceGuid      = $ad.InterfaceGuid
            IPv4Servers        = if ($null -ne $servers4) { @($servers4.ServerAddresses) } else { @() }
            IPv6Servers        = if ($null -ne $servers6) { @($servers6.ServerAddresses) } else { @() }
            StaticNameServerV4 = $staticV4
            StaticNameServerV6 = $staticV6
        }
    }
    ConvertTo-Json -InputObject @($dnsBackup) -Depth 4 | Set-Content -LiteralPath (Join-Path $backupDir 'dns.json') -Encoding UTF8
} catch {
    Write-GulOSLog -Level WARN -Component 'preflight' -Message ("DNS backup failed: {0}" -f $_.Exception.Message)
}

# 8. Export targeted HKLM & interactive user HKU registry keys
$hklmKeys = @(
    @{ Name = 'hklm_datacollection'; Path = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection' },
    @{ Name = 'hklm_sqmclient';      Path = 'HKLM\SOFTWARE\Policies\Microsoft\SQMClient\Windows' },
    @{ Name = 'hklm_appcompat';      Path = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat' },
    @{ Name = 'hklm_wer';            Path = 'HKLM\SOFTWARE\Microsoft\Windows\Windows Error Reporting' },
    @{ Name = 'hklm_dnsclient';      Path = 'HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' },
    @{ Name = 'hklm_windowsupdate';  Path = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' },
    @{ Name = 'hklm_deliveryopt';    Path = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' },
    @{ Name = 'hklm_deviceguard';    Path = 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard' },
    @{ Name = 'hklm_copilot';        Path = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' },
    @{ Name = 'hklm_windowsai';      Path = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' },
    @{ Name = 'hklm_edge_policy';    Path = 'HKLM\SOFTWARE\Policies\Microsoft\Edge' },
    @{ Name = 'hklm_mmcss';          Path = 'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' },
    @{ Name = 'hklm_session_power';  Path = 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Power' },
    @{ Name = 'hklm_dwm';            Path = 'HKLM\SOFTWARE\Microsoft\Windows\Dwm' }
)

$regManifest = @()
foreach ($item in $hklmKeys) {
    $psPath = $item.Path -replace '^HKLM\\', 'HKLM:\'
    $existed = Test-Path -LiteralPath $psPath
    $isPolicy = $item.Path -like 'HKLM\SOFTWARE\Policies\*'
    $outFile = Join-Path $regBackupDir ("{0}.reg" -f $item.Name)
    $exported = $false
    if ($existed) {
        $exported = Export-RegistryKeySafe -RegistryPath $item.Path -OutputFile $outFile
    }
    $regManifest += [PSCustomObject]@{
        Name        = $item.Name
        Path        = $item.Path
        Existed     = $existed
        Exported    = $exported
        IsPolicyKey = $isPolicy
    }
}
ConvertTo-Json -InputObject @($regManifest) -Depth 4 | Set-Content -LiteralPath (Join-Path $backupDir 'registry-manifest.json') -Encoding UTF8

$userSid = Get-InteractiveUserSid
if (-not [string]::IsNullOrWhiteSpace($userSid)) {
    $hkuKeys = @(
        @{ Name = 'hku_cdm';       Path = "HKU\$userSid\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" },
        @{ Name = 'hku_advinfo';   Path = "HKU\$userSid\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo" },
        @{ Name = 'hku_explorer';  Path = "HKU\$userSid\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" },
        @{ Name = 'hku_search';    Path = "HKU\$userSid\Software\Microsoft\Windows\CurrentVersion\Search" },
        @{ Name = 'hku_gamebar';   Path = "HKU\$userSid\Software\Microsoft\GameBar" },
        @{ Name = 'hku_gamecfg';   Path = "HKU\$userSid\System\GameConfigStore" },
        @{ Name = 'hku_run';       Path = "HKU\$userSid\Software\Microsoft\Windows\CurrentVersion\Run" }
    )
    foreach ($item in $hkuKeys) {
        $outFile = Join-Path $regBackupDir ("{0}.reg" -f $item.Name)
        Export-RegistryKeySafe -RegistryPath $item.Path -OutputFile $outFile | Out-Null
    }
    Write-GulOSLog -Component 'preflight' -Message ("Interactive user SID resolved for registry backup: {0}" -f $userSid)
} else {
    Write-GulOSLog -Level WARN -Component 'preflight' -Message 'Could not resolve interactive user SID; HKU registry backup skipped.'
}

# 8b. Save current visual appearance (for reversible branding options)
try {
    $lockCspPath = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP'
    $lockScreenImage = $null
    if (Test-Path -LiteralPath $lockCspPath) {
        $lockScreenImage = (Get-ItemProperty -LiteralPath $lockCspPath -Name 'LockScreenImagePath' -ErrorAction SilentlyContinue).LockScreenImagePath
    }

    $wallPaper = $null
    $wallPaperStyle = $null
    $tileWallpaper = $null
    $appsUseLight = $null
    $sysUseLight = $null
    $accentColor = $null
    $colorizationColor = $null
    $taskbarEndTask = $null
    $searchboxTaskbarMode = $null

    if (-not [string]::IsNullOrWhiteSpace($userSid)) {
        $deskPath = "Registry::HKEY_USERS\$userSid\Control Panel\Desktop"
        $persPath = "Registry::HKEY_USERS\$userSid\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"
        $accentPath = "Registry::HKEY_USERS\$userSid\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent"
        $dwmUserPath = "Registry::HKEY_USERS\$userSid\Software\Microsoft\Windows\DWM"
        $tbDevPath = "Registry::HKEY_USERS\$userSid\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings"
        $searchUserPath = "Registry::HKEY_USERS\$userSid\Software\Microsoft\Windows\CurrentVersion\Search"

        if (Test-Path -LiteralPath $deskPath) {
            $desk = Get-ItemProperty -LiteralPath $deskPath -ErrorAction SilentlyContinue
            $wallPaper = $desk.WallPaper
            $wallPaperStyle = $desk.WallpaperStyle
            $tileWallpaper = $desk.TileWallpaper
        }
        if (Test-Path -LiteralPath $persPath) {
            $pers = Get-ItemProperty -LiteralPath $persPath -ErrorAction SilentlyContinue
            $appsUseLight = $pers.AppsUseLightTheme
            $sysUseLight = $pers.SystemUsesLightTheme
        }
        if (Test-Path -LiteralPath $accentPath) {
            $acc = Get-ItemProperty -LiteralPath $accentPath -ErrorAction SilentlyContinue
            $accentColor = $acc.AccentColorMenu
        }
        if (Test-Path -LiteralPath $dwmUserPath) {
            $dwmU = Get-ItemProperty -LiteralPath $dwmUserPath -ErrorAction SilentlyContinue
            if ($null -eq $accentColor) { $accentColor = $dwmU.AccentColor }
            $colorizationColor = $dwmU.ColorizationColor
        }
        if (Test-Path -LiteralPath $tbDevPath) {
            $taskbarEndTask = (Get-ItemProperty -LiteralPath $tbDevPath -Name 'TaskbarEndTask' -ErrorAction SilentlyContinue).TaskbarEndTask
        }
        if (Test-Path -LiteralPath $searchUserPath) {
            $searchboxTaskbarMode = (Get-ItemProperty -LiteralPath $searchUserPath -Name 'SearchboxTaskbarMode' -ErrorAction SilentlyContinue).SearchboxTaskbarMode
        }
    }

    $appearanceObj = [PSCustomObject]@{
        UserSid              = $userSid
        WallPaper            = $wallPaper
        WallpaperStyle       = $wallPaperStyle
        TileWallpaper        = $tileWallpaper
        AppsUseLightTheme    = $appsUseLight
        SystemUsesLightTheme = $sysUseLight
        AccentColor          = $accentColor
        ColorizationColor    = $colorizationColor
        LockScreenImagePath  = $lockScreenImage
        TaskbarEndTask       = $taskbarEndTask
        SearchboxTaskbarMode = $searchboxTaskbarMode
    }
    $appearanceObj | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath (Join-Path $backupDir 'appearance.json') -Encoding UTF8
    Write-GulOSLog -Level OK -Component 'preflight' -Message 'Appearance baseline saved (appearance.json).'
} catch {
    Write-GulOSLog -Level WARN -Component 'preflight' -Message ("Appearance backup failed: {0}" -f $_.Exception.Message)
}

# 9. Run before-snapshot audit if Audit-System.ps1 is bundled alongside scripts
$auditScript = Join-Path (Split-Path -Path $scriptDir -Parent) 'GulOS-Toolkit\Audit-System.ps1'
if (Test-Path -LiteralPath $auditScript) {
    $beforePath = Join-Path $script:GulOSLogsDir 'before.json'
    try {
        & $auditScript -OutputPath $beforePath -Quiet -NoPrompt
        Write-GulOSLog -Level OK -Component 'preflight' -Message ("Before-install audit saved: {0}" -f $beforePath)
    } catch {
        Write-GulOSLog -Level WARN -Component 'preflight' -Message ("Before-install audit failed: {0}" -f $_.Exception.Message)
    }
}

Write-GulOSLog -Level OK -Component 'preflight' -Message 'Preflight and backup completed.'
exit 0
