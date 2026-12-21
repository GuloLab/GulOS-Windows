# GulOS OSINT - 00 Preflight & Immutable Baseline Backup
# Safe In-Place: preserves existing baseline; subsequent runs write dated snapshots.

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-OsintDirs
Write-OsintLog -Component 'preflight' -Message '=== GulOS OSINT v0.2.0 preflight started ==='

# 1. OS build check
try {
    $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
    $build = [int]$os.BuildNumber
    Write-OsintLog -Component 'preflight' -Message ("Detected OS: {0} (Build {1})" -f $os.Caption, $build)
    if ($build -notin @(26100, 26200, 26300)) {
        Write-OsintLog -Level WARN -Component 'preflight' -Message ("Build {0} is outside tested 24H2/25H2/26H2 (26100/26200/26300)." -f $build)
    }
} catch {
    Write-OsintLog -Level WARN -Component 'preflight' -Message ("Could not query OS build: {0}" -f $_.Exception.Message)
}

# 2. System Restore point (best effort)
try {
    $sysDrive = $env:SystemDrive
    if (-not [string]::IsNullOrWhiteSpace($sysDrive)) {
        Enable-ComputerRestore -Drive "$sysDrive\" -ErrorAction SilentlyContinue
    }
    Checkpoint-Computer -Description 'GulOS OSINT Pre-Install' -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
    Write-OsintLog -Level OK -Component 'preflight' -Message 'System Restore point created.'
} catch {
    Write-OsintLog -Level WARN -Component 'preflight' -Message ("System Restore point skipped/failed: {0}" -f $_.Exception.Message)
}

# 3. Backup destination (immutable baseline)
if (-not (Test-Path -LiteralPath $script:OsintBaselineDir)) {
    $backupDir = $script:OsintBaselineDir
    $backupKind = 'baseline'
} else {
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $backupDir = Join-Path $script:OsintSnapshotsDir $stamp
    $backupKind = 'snapshot'
}
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$regBackupDir = Join-Path $backupDir 'registry'
New-Item -ItemType Directory -Path $regBackupDir -Force | Out-Null
Write-OsintLog -Component 'preflight' -Message ("Backup destination ({0}): {1}" -f $backupKind, $backupDir)

# 4. Services backup (single CIM query)
$svcBackup = @()
$svcFilter = ($script:OsintTargetServices | ForEach-Object { "Name='$_'" }) -join ' OR '
foreach ($svc in @(Get-CimInstance -ClassName Win32_Service -Filter $svcFilter -ErrorAction SilentlyContinue)) {
    $svcBackup += [PSCustomObject]@{
        Name      = $svc.Name
        StartMode = $svc.StartMode
        State     = $svc.State
    }
}
ConvertTo-Json -InputObject @($svcBackup) -Depth 4 | Set-Content -LiteralPath (Join-Path $backupDir 'services.json') -Encoding UTF8

# 5. Scheduled tasks backup (single query indexed by full path)
$tasksBackup = @()
$taskIndex = @{}
try {
    foreach ($st in (Get-ScheduledTask -ErrorAction SilentlyContinue)) {
        $taskIndex[($st.TaskPath + $st.TaskName).ToLowerInvariant()] = $st
    }
} catch { }
foreach ($fullTask in $script:OsintTargetTasks) {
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

# 6. DNS backup (with static NameServer flags)
try {
    $dnsBackup = @()
    $adapters = Get-NetAdapter -ErrorAction SilentlyContinue
    foreach ($ad in $adapters) {
        $s4 = Get-DnsClientServerAddress -InterfaceIndex $ad.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue
        $s6 = Get-DnsClientServerAddress -InterfaceIndex $ad.ifIndex -AddressFamily IPv6 -ErrorAction SilentlyContinue
        $staticV4 = ''
        $staticV6 = ''
        if (-not [string]::IsNullOrWhiteSpace($ad.InterfaceGuid)) {
            $k4 = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\{0}" -f $ad.InterfaceGuid
            if (Test-Path -LiteralPath $k4) {
                $v4 = (Get-ItemProperty -LiteralPath $k4 -Name 'NameServer' -ErrorAction SilentlyContinue).NameServer
                if (-not [string]::IsNullOrWhiteSpace($v4)) { $staticV4 = [string]$v4 }
            }
            $k6 = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters\Interfaces\{0}" -f $ad.InterfaceGuid
            if (Test-Path -LiteralPath $k6) {
                $v6 = (Get-ItemProperty -LiteralPath $k6 -Name 'NameServer' -ErrorAction SilentlyContinue).NameServer
                if (-not [string]::IsNullOrWhiteSpace($v6)) { $staticV6 = [string]$v6 }
            }
        }
        $dnsBackup += [PSCustomObject]@{
            Name               = $ad.Name
            InterfaceIndex     = $ad.ifIndex
            InterfaceGuid      = $ad.InterfaceGuid
            IPv4Servers        = if ($null -ne $s4) { @($s4.ServerAddresses) } else { @() }
            IPv6Servers        = if ($null -ne $s6) { @($s6.ServerAddresses) } else { @() }
            StaticNameServerV4 = $staticV4
            StaticNameServerV6 = $staticV6
        }
    }
    ConvertTo-Json -InputObject @($dnsBackup) -Depth 4 | Set-Content -LiteralPath (Join-Path $backupDir 'dns.json') -Encoding UTF8
} catch {
    Write-OsintLog -Level WARN -Component 'preflight' -Message ("DNS backup failed: {0}" -f $_.Exception.Message)
}

# 7. Original hardware MAC backup for physical adapters
try {
    $macBackup = @()
    $classRoot = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}'
    $classKeys = Get-ChildItem -Path $classRoot -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^\d{4}$' }
    $physAdapters = Get-NetAdapter -Physical -ErrorAction SilentlyContinue
    foreach ($ad in $physAdapters) {
        $regSubKey = ''
        $existingNetAddr = ''
        foreach ($ck in $classKeys) {
            $props = Get-ItemProperty -LiteralPath $ck.PSPath -ErrorAction SilentlyContinue
            if ($null -ne $props -and $props.NetCfgInstanceId -eq $ad.InterfaceGuid) {
                $regSubKey = $ck.PSChildName
                if (-not [string]::IsNullOrWhiteSpace($props.NetworkAddress)) {
                    $existingNetAddr = [string]$props.NetworkAddress
                }
                break
            }
        }
        $macBackup += [PSCustomObject]@{
            Name                   = $ad.Name
            InterfaceDescription   = $ad.InterfaceDescription
            InterfaceGuid          = $ad.InterfaceGuid
            ClassSubKey            = $regSubKey
            OriginalMacAddress     = $ad.MacAddress
            OriginalNetworkAddress = $existingNetAddr
        }
    }
    ConvertTo-Json -InputObject @($macBackup) -Depth 4 | Set-Content -LiteralPath (Join-Path $backupDir 'mac.json') -Encoding UTF8
} catch {
    Write-OsintLog -Level WARN -Component 'preflight' -Message ("MAC backup failed: {0}" -f $_.Exception.Message)
}

# 8. Timezone & Network profiles backup
try {
    $tz = Get-TimeZone -ErrorAction Stop
    [PSCustomObject]@{ Id = $tz.Id; DisplayName = $tz.DisplayName } |
        ConvertTo-Json -Depth 2 | Set-Content -LiteralPath (Join-Path $backupDir 'timezone.json') -Encoding UTF8
} catch {
    Write-OsintLog -Level WARN -Component 'preflight' -Message ("Timezone backup failed: {0}" -f $_.Exception.Message)
}

try {
    $np = @(Get-NetConnectionProfile -ErrorAction SilentlyContinue | ForEach-Object {
        [PSCustomObject]@{
            InterfaceIndex  = $_.InterfaceIndex
            InterfaceAlias  = $_.InterfaceAlias
            NetworkCategory = [string]$_.NetworkCategory
        }
    })
    ConvertTo-Json -InputObject @($np) -Depth 3 | Set-Content -LiteralPath (Join-Path $backupDir 'netprofiles.json') -Encoding UTF8
} catch {
    Write-OsintLog -Level WARN -Component 'preflight' -Message ("Network profiles backup failed: {0}" -f $_.Exception.Message)
}

# 9. Registry exports + manifest
$hklmKeys = @(
    @{ Name = 'hklm_datacollection'; Path = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection' },
    @{ Name = 'hklm_sqmclient';      Path = 'HKLM\SOFTWARE\Policies\Microsoft\SQMClient\Windows' },
    @{ Name = 'hklm_appcompat';      Path = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat' },
    @{ Name = 'hklm_wer';            Path = 'HKLM\SOFTWARE\Microsoft\Windows\Windows Error Reporting' },
    @{ Name = 'hklm_dnsclient';      Path = 'HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' },
    @{ Name = 'hklm_windowsupdate';  Path = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' },
    @{ Name = 'hklm_deliveryopt';    Path = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' },
    @{ Name = 'hklm_copilot';        Path = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' },
    @{ Name = 'hklm_windowsai';      Path = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' },
    @{ Name = 'hklm_edge_policy';    Path = 'HKLM\SOFTWARE\Policies\Microsoft\Edge' },
    @{ Name = 'hklm_system_pol';     Path = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' },
    @{ Name = 'hklm_location_pol';   Path = 'HKLM\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors' },
    @{ Name = 'hklm_session_power';  Path = 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Power' }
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
    foreach ($item in @(
        @{ Name = 'hku_cdm';      Path = "HKU\$userSid\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" },
        @{ Name = 'hku_advinfo';  Path = "HKU\$userSid\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo" },
        @{ Name = 'hku_explorer'; Path = "HKU\$userSid\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" },
        @{ Name = 'hku_run';      Path = "HKU\$userSid\Software\Microsoft\Windows\CurrentVersion\Run" }
    )) {
        $outFile = Join-Path $regBackupDir ("{0}.reg" -f $item.Name)
        Export-RegistryKeySafe -RegistryPath $item.Path -OutputFile $outFile | Out-Null
    }
}

# 9b. Save current visual appearance (for reversible branding options)
try {
    $lockCspPath = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP'
    $lockImg = if (Test-Path -LiteralPath $lockCspPath) {
        (Get-ItemProperty -LiteralPath $lockCspPath -Name 'LockScreenImagePath' -ErrorAction SilentlyContinue).LockScreenImagePath
    } else { $null }

    $wp = $null; $wpStyle = $null; $tileWp = $null; $appsLight = $null; $sysLight = $null; $accColor = $null; $colColor = $null; $taskbarEndTask = $null
    if (-not [string]::IsNullOrWhiteSpace($userSid)) {
        $deskP = "Registry::HKEY_USERS\$userSid\Control Panel\Desktop"
        $persP = "Registry::HKEY_USERS\$userSid\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"
        $accP  = "Registry::HKEY_USERS\$userSid\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent"
        $dwmP  = "Registry::HKEY_USERS\$userSid\Software\Microsoft\Windows\DWM"
        $tbDevP = "Registry::HKEY_USERS\$userSid\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings"

        if (Test-Path -LiteralPath $deskP) {
            $d = Get-ItemProperty -LiteralPath $deskP -ErrorAction SilentlyContinue
            $wp = $d.WallPaper; $wpStyle = $d.WallpaperStyle; $tileWp = $d.TileWallpaper
        }
        if (Test-Path -LiteralPath $persP) {
            $pr = Get-ItemProperty -LiteralPath $persP -ErrorAction SilentlyContinue
            $appsLight = $pr.AppsUseLightTheme; $sysLight = $pr.SystemUsesLightTheme
        }
        if (Test-Path -LiteralPath $accP) {
            $ac = Get-ItemProperty -LiteralPath $accP -ErrorAction SilentlyContinue
            $accColor = $ac.AccentColorMenu
        }
        if (Test-Path -LiteralPath $dwmP) {
            $dw = Get-ItemProperty -LiteralPath $dwmP -ErrorAction SilentlyContinue
            if ($null -eq $accColor) { $accColor = $dw.AccentColor }
            $colColor = $dw.ColorizationColor
        }
        if (Test-Path -LiteralPath $tbDevP) {
            $taskbarEndTask = (Get-ItemProperty -LiteralPath $tbDevP -Name 'TaskbarEndTask' -ErrorAction SilentlyContinue).TaskbarEndTask
        }
    }

    [PSCustomObject]@{
        UserSid              = $userSid
        WallPaper            = $wp
        WallpaperStyle       = $wpStyle
        TileWallpaper        = $tileWp
        AppsUseLightTheme    = $appsLight
        SystemUsesLightTheme = $sysLight
        AccentColor          = $accColor
        ColorizationColor    = $colColor
        LockScreenImagePath  = $lockImg
        TaskbarEndTask       = $taskbarEndTask
    } | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath (Join-Path $backupDir 'appearance.json') -Encoding UTF8
    Write-OsintLog -Level OK -Component 'preflight' -Message 'Appearance baseline saved (appearance.json).'
} catch {
    Write-OsintLog -Level WARN -Component 'preflight' -Message ("Appearance backup failed: {0}" -f $_.Exception.Message)
}

# 10. Offline before-install OPSEC audit
$leakScript = Join-Path (Split-Path -Path $scriptDir -Parent) 'GulOS-OSINT-Toolkit\Check-OpsecLeaks.ps1'
if (Test-Path -LiteralPath $leakScript) {
    $beforePath = Join-Path $script:OsintLogsDir 'before.json'
    try {
        & $leakScript -OutputPath $beforePath -Quiet -NoPrompt
        Write-OsintLog -Level OK -Component 'preflight' -Message ("Offline before-audit saved: {0}" -f $beforePath)
    } catch {
        Write-OsintLog -Level WARN -Component 'preflight' -Message ("Before-audit failed: {0}" -f $_.Exception.Message)
    }
}

Write-OsintLog -Level OK -Component 'preflight' -Message 'Preflight and baseline backup complete.'
exit 0
