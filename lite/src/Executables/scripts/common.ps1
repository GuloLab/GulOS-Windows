# GulOS Lite - Shared PowerShell 5.1 helpers
# Pure ASCII, idempotent, Safe In-Place utilities for Windows 10 (19045) and Windows 11 (22621-26300).

$script:GulOSRoot = 'C:\ProgramData\GulOS-Lite'
$script:GulOSLogsDir = Join-Path $script:GulOSRoot 'Logs'
$script:GulOSBackupsDir = Join-Path $script:GulOSRoot 'Backups'
$script:GulOSBaselineDir = Join-Path $script:GulOSBackupsDir 'baseline'
$script:GulOSSnapshotsDir = Join-Path $script:GulOSBackupsDir 'snapshots'
$script:GulOSToolkitDir = Join-Path $script:GulOSRoot 'Toolkit'
$script:GulOSAssetsDir = Join-Path $script:GulOSRoot 'Assets'
$script:GulOSInstallLog = Join-Path $script:GulOSLogsDir 'install.log'

# version.txt is injected by build-apbx.ps1; it does not exist in the source tree
$script:GulOSVersion = 'dev'
$versionFile = Join-Path (Split-Path -Path $PSScriptRoot -Parent) 'GulOS-Lite-Toolkit\version.txt'
if (Test-Path -LiteralPath $versionFile) { $script:GulOSVersion = 'v' + (Get-Content -LiteralPath $versionFile -Raw).Trim() }

$script:GulOSTargetServices = @(
    'DiagTrack',
    'dmwappushservice',
    'MapsBroker',
    'RetailDemo',
    'RemoteRegistry',
    'WerSvc',
    'WSearch',
    'SysMain',
    'Spooler',
    'bthserv'
)

$script:GulOSTargetTasks = @(
    '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser',
    '\Microsoft\Windows\Application Experience\ProgramDataUpdater',
    '\Microsoft\Windows\Application Experience\StartupAppTask',
    '\Microsoft\Windows\Application Experience\PcaPatchDbTask',
    '\Microsoft\Windows\Autochk\Proxy',
    '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator',
    '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip',
    '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector',
    '\Microsoft\Windows\Feedback\Siuf\DmClient',
    '\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload',
    '\Microsoft\Windows\Windows Error Reporting\QueueReporting',
    '\Microsoft\Windows\CloudExperienceHost\CreateObjectTask',
    '\Microsoft\Windows\Maps\MapsToastTask',
    '\Microsoft\Windows\Maps\MapsUpdateTask'
)

function Get-WindowsBuildNumber {
    try {
        $cb = (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name 'CurrentBuildNumber' -ErrorAction Stop).CurrentBuildNumber
        return [int]$cb
    } catch {
        return [int][Environment]::OSVersion.Version.Build
    }
}

function Initialize-GulOSDirs {
    $dirs = @(
        $script:GulOSRoot,
        $script:GulOSLogsDir,
        $script:GulOSBackupsDir,
        $script:GulOSSnapshotsDir,
        $script:GulOSToolkitDir,
        $script:GulOSAssetsDir
    )
    foreach ($dir in $dirs) {
        if (-not (Test-Path -LiteralPath $dir)) {
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
        }
    }
}

function Write-GulOSLog {
    param(
        [Parameter(Mandatory = $true)][string]$Message,
        [ValidateSet('INFO', 'WARN', 'ERROR', 'OK')][string]$Level = 'INFO',
        [string]$Component = 'GulOSLite'
    )
    try {
        Initialize-GulOSDirs
        $timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
        $line = "[{0}] [{1}] [{2}] {3}" -f $timestamp, $Level, $Component, $Message
        Add-Content -LiteralPath $script:GulOSInstallLog -Value $line -Encoding ASCII
        Write-Host $line
    } catch {
        Write-Host ("[{0}] [{1}] {2}" -f $Level, $Component, $Message)
    }
}

function Get-InteractiveUserSid {
    try {
        $explorer = Get-CimInstance -ClassName Win32_Process -Filter "Name='explorer.exe'" -ErrorAction SilentlyContinue |
            Select-Object -First 1
        if ($null -ne $explorer) {
            $owner = Invoke-CimMethod -InputObject $explorer -MethodName GetOwnerSid -ErrorAction SilentlyContinue
            if ($null -ne $owner -and $owner.ReturnValue -eq 0 -and -not [string]::IsNullOrWhiteSpace($owner.Sid)) {
                return $owner.Sid
            }
        }
    } catch {
        Write-GulOSLog -Level WARN -Component 'common' -Message ("Failed to query explorer.exe owner SID: {0}" -f $_.Exception.Message)
    }

    try {
        $hives = Get-ChildItem -Path 'Registry::HKEY_USERS' -ErrorAction SilentlyContinue |
            Where-Object { $_.PSChildName -match '^S-1-(5-21|12-1)(-\d+)+$' }
        foreach ($hive in $hives) {
            return $hive.PSChildName
        }
    } catch { }
    return $null
}

function Protect-GulOSLiteRoot {
    param(
        [string]$Root = $script:GulOSRoot,
        [string[]]$TrustedSids = @('S-1-5-18', 'S-1-5-32-544', 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464')
    )
    $sidType = [Security.Principal.SecurityIdentifier]
    $isTrusted = {
        param($Item)
        if ($Item.Attributes -band [IO.FileAttributes]::ReparsePoint) { return $false }
        return ($TrustedSids -contains $Item.GetAccessControl('Owner').GetOwner($sidType).Value)
    }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $moved = @()

    $rootItem = Get-Item -LiteralPath $Root -Force -ErrorAction SilentlyContinue
    if ($null -ne $rootItem -and -not (& $isTrusted $rootItem)) {
        $aside = "$Root.untrusted-$stamp"
        [IO.Directory]::Move($Root, $aside)
        $moved += $aside
        $rootItem = $null
    }
    if ($null -eq $rootItem) { $rootItem = New-Item -ItemType Directory -Path $Root -ErrorAction Stop }

    $acl = New-Object Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($sid in ($TrustedSids + 'S-1-5-32-545')) {
        $rights = if ($sid -eq 'S-1-5-32-545') { 'ReadAndExecute' } else { 'FullControl' }
        $acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule(
            (New-Object Security.Principal.SecurityIdentifier($sid)), $rights, 'ContainerInherit, ObjectInherit', 'None', 'Allow')))
    }
    $rootItem.SetAccessControl($acl)

    $quarantine = Join-Path $Root "Quarantine-$stamp"
    $queue = New-Object System.Collections.Queue
    $queue.Enqueue($rootItem)
    while ($queue.Count -gt 0) {
        foreach ($child in $queue.Dequeue().GetFileSystemInfos()) {
            if (& $isTrusted $child) {
                if ($child -is [IO.DirectoryInfo] -and $child.Name -notlike 'Quarantine-*') { $queue.Enqueue($child) }
                continue
            }
            if (-not (Test-Path -LiteralPath $quarantine)) { New-Item -ItemType Directory -Path $quarantine -ErrorAction Stop | Out-Null }
            $aside = Join-Path $quarantine ("{0}-{1}" -f $moved.Count, $child.Name)
            [IO.Directory]::Move($child.FullName, $aside)
            $moved += $aside
        }
    }
    return $moved
}

function Test-ModernStandbyAvailable {
    param([string[]]$PowercfgOutput)
    foreach ($line in (($PowercfgOutput -join "`n").Trim() -split "`n")) {
        if ([string]::IsNullOrWhiteSpace($line)) { return $false }
        if ($line -match '\bS0\b') { return $true }
    }
    return $false
}

function Get-CompactOSState {
    try {
        $out = (& compact.exe /CompactOS:query 2>&1) -join ' '
        if ($LASTEXITCODE -eq 0 -and $out -match '(?i)(is in the compact state|est dans l''.+tat compact|compacted|compresse)') {
            return 'Compact'
        }
        return 'Standard'
    } catch {
        return 'Unknown'
    }
}

function Get-HibernationState {
    $hiberFile = Join-Path $env:SystemDrive 'hiberfil.sys'
    if (Test-Path -LiteralPath $hiberFile -ErrorAction SilentlyContinue) {
        return $true
    }
    try {
        $v = (Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -Name 'HibernateEnabled' -ErrorAction SilentlyContinue).HibernateEnabled
        if ($null -ne $v) { return ([int]$v -eq 1) }
    } catch { }
    return $false
}

function Get-ActivePhysicalDhcpAdapters {
    $excludePattern = '(?i)(TAP|TUN|Wintun|WireGuard|Tailscale|ZeroTier|OpenVPN|Hyper-V|vEthernet|WSL|Loopback|VMware|VirtualBox|Bluetooth|Cisco|Fortinet|AnyConnect|NordLynx|Proton)'
    $result = @()

    try {
        $adapters = Get-NetAdapter -Physical -ErrorAction Stop | Where-Object { $_.Status -eq 'Up' }
    } catch {
        Write-GulOSLog -Level WARN -Component 'net' -Message ("Get-NetAdapter failed: {0}" -f $_.Exception.Message)
        return @()
    }

    foreach ($adapter in $adapters) {
        $label = "{0} ({1})" -f $adapter.Name, $adapter.InterfaceDescription
        if ($adapter.Name -match $excludePattern -or $adapter.InterfaceDescription -match $excludePattern) {
            Write-GulOSLog -Level INFO -Component 'net' -Message ("Skipping virtual/VPN adapter: {0}" -f $label)
            continue
        }

        $ipIfV4 = Get-NetIPInterface -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue
        if ($null -eq $ipIfV4 -or $ipIfV4.Dhcp -ne 'Enabled') {
            Write-GulOSLog -Level INFO -Component 'net' -Message ("Skipping non-DHCP IPv4 adapter: {0}" -f $label)
            continue
        }

        $hasStaticDns = $false
        if (-not [string]::IsNullOrWhiteSpace($adapter.InterfaceGuid)) {
            $ifaceKey = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\{0}" -f $adapter.InterfaceGuid
            if (Test-Path -LiteralPath $ifaceKey) {
                $nameServer = (Get-ItemProperty -LiteralPath $ifaceKey -Name 'NameServer' -ErrorAction SilentlyContinue).NameServer
                if (-not [string]::IsNullOrWhiteSpace($nameServer)) { $hasStaticDns = $true }
            }
            $ifaceKey6 = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters\Interfaces\{0}" -f $adapter.InterfaceGuid
            if (Test-Path -LiteralPath $ifaceKey6) {
                $nameServer6 = (Get-ItemProperty -LiteralPath $ifaceKey6 -Name 'NameServer' -ErrorAction SilentlyContinue).NameServer
                if (-not [string]::IsNullOrWhiteSpace($nameServer6)) { $hasStaticDns = $true }
            }
        }

        if ($hasStaticDns) {
            Write-GulOSLog -Level INFO -Component 'net' -Message ("Skipping adapter with static DNS configured: {0}" -f $label)
            continue
        }

        $result += $adapter
    }
    return $result
}

function Repair-CurrentUserEnvironment {
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        if ($null -eq $id -or $null -eq $id.User) { return }
        $sid = $id.User.Value
        if ($sid -notmatch '^S-1-(5-21|12-1)(-\d+)+$') { return }

        $profileKey = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\$sid"
        if (-not (Test-Path -LiteralPath $profileKey)) { return }
        $profilePath = [string](Get-ItemProperty -LiteralPath $profileKey -Name 'ProfileImagePath' -ErrorAction SilentlyContinue).ProfileImagePath
        if ([string]::IsNullOrWhiteSpace($profilePath) -or -not (Test-Path -LiteralPath $profilePath)) { return }

        $needsRepair = (
            ($env:USERNAME -like '*$') -or
            [string]::IsNullOrWhiteSpace($env:USERPROFILE) -or
            ($env:USERPROFILE -ne $profilePath) -or
            ($env:LOCALAPPDATA -match 'systemprofile')
        )
        if (-not $needsRepair) { return }

        $env:USERNAME = ($id.Name -split '\\')[-1]
        $env:USERPROFILE = $profilePath
        $env:HOMEDRIVE = $profilePath.Substring(0, 2)
        $env:HOMEPATH = $profilePath.Substring(2)
        $env:LOCALAPPDATA = Join-Path $profilePath 'AppData\Local'
        $env:APPDATA = Join-Path $profilePath 'AppData\Roaming'
        $userTemp = Join-Path $env:LOCALAPPDATA 'Temp'
        if (-not (Test-Path -LiteralPath $userTemp)) {
            New-Item -ItemType Directory -Path $userTemp -Force -ErrorAction SilentlyContinue | Out-Null
        }
        $env:TEMP = $userTemp
        $env:TMP = $userTemp

        $winApps = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps'
        if (Test-Path -LiteralPath $winApps) {
            $pathParts = @($env:PATH -split ';' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
            $already = $false
            foreach ($p in $pathParts) {
                if ($p.TrimEnd('\').Equals($winApps.TrimEnd('\'), [System.StringComparison]::OrdinalIgnoreCase)) {
                    $already = $true
                    break
                }
            }
            if (-not $already) { $env:PATH = "$winApps;$env:PATH" }
        }
    } catch { }
}

function Format-WingetSnippet {
    param([object[]]$Lines)
    if ($null -eq $Lines) { return '(empty output)' }
    $kept = New-Object System.Collections.Generic.List[string]
    foreach ($item in @($Lines)) {
        if ($null -eq $item) { continue }
        $raw = [string]$item
        foreach ($part in ($raw -split '[\r\n]+')) {
            $line = ($part -replace '[\x00-\x1F]+', ' ').Trim()
            if ([string]::IsNullOrWhiteSpace($line)) { continue }
            if ($line -match '^[\-\/\\\|\s]+$') { continue }
            if ($line -match '^\s*\d+(\.\d+)?\s*(B|KB|MB|GB)\s*/\s*\d+') { continue }
            $kept.Add($line) | Out-Null
        }
    }
    if ($kept.Count -eq 0) { return '(empty output)' }
    $clean = ($kept -join ' | ').Trim()
    if ([string]::IsNullOrWhiteSpace($clean)) { return '(empty output)' }
    if ($clean.Length -gt 280) { return $clean.Substring(0, 280) + '...' }
    return $clean
}

function Test-IsAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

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
        if (Test-Path -LiteralPath $candidate) { return $candidate }
    }
    return $null
}

function Invoke-WingetInstallPackage {
    param(
        [Parameter(Mandatory = $true)][string]$WingetPath,
        [Parameter(Mandatory = $true)][string]$PackageId,
        [Parameter(Mandatory = $true)][string]$DisplayName,
        [string]$Component = 'apps'
    )
    $baseArgs = @('install', '--id', $PackageId, '--exact', '--source', 'winget', '--accept-package-agreements', '--accept-source-agreements', '--silent', '--disable-interactivity')
    $out = & $WingetPath @baseArgs 2>&1
    $code = $LASTEXITCODE
    # -1978335217 = source agreement / stale source metadata
    if ($code -eq -1978335217) {
        Write-GulOSLog -Level INFO -Component $Component -Message ("Refreshing winget source and retrying {0}..." -f $DisplayName)
        & $WingetPath source update --name winget 2>&1 | Out-Null
        $out = & $WingetPath @baseArgs 2>&1
        $code = $LASTEXITCODE
    }
    # -1978335189 = package already installed and no applicable update
    if ($code -eq 0 -or $code -eq -1978335189) {
        Write-GulOSLog -Level OK -Component $Component -Message ("{0} ready (exit={1})." -f $DisplayName, $code)
        return 0
    }
    Write-GulOSLog -Level WARN -Component $Component -Message ("{0} install failed (exit={1}): {2}" -f $DisplayName, $code, (Format-WingetSnippet -Lines @($out)))
    return $code
}
