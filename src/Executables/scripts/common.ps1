# GulOS Playbook - Shared PowerShell 5.1 helpers
# Pure ASCII, idempotent, Safe In-Place utilities

$script:GulOSRoot = 'C:\ProgramData\GulOS'
$script:GulOSLogsDir = Join-Path $script:GulOSRoot 'Logs'
$script:GulOSBackupsDir = Join-Path $script:GulOSRoot 'Backups'
$script:GulOSBaselineDir = Join-Path $script:GulOSBackupsDir 'baseline'
$script:GulOSSnapshotsDir = Join-Path $script:GulOSBackupsDir 'snapshots'
$script:GulOSToolkitDir = Join-Path $script:GulOSRoot 'Toolkit'
$script:GulOSInstallLog = Join-Path $script:GulOSLogsDir 'install.log'

$script:GulOSTargetServices = @(
    'DiagTrack',
    'dmwappushservice',
    'MapsBroker',
    'RetailDemo',
    'RemoteRegistry',
    'WerSvc',
    'Spooler',
    'bthserv',
    'WSearch'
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

function Initialize-GulOSDirs {
    $dirs = @(
        $script:GulOSRoot,
        $script:GulOSLogsDir,
        $script:GulOSBackupsDir,
        $script:GulOSSnapshotsDir,
        $script:GulOSToolkitDir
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
        [string]$Component = 'GulOS'
    )
    try {
        Initialize-GulOSDirs
        $timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
        $line = "[{0}] [{1}] [{2}] {3}" -f $timestamp, $Level, $Component, $Message
        Add-Content -LiteralPath $script:GulOSInstallLog -Value $line -Encoding ASCII
        Write-Output $line
    } catch {
        Write-Output ("[{0}] [{1}] {2}" -f $Level, $Component, $Message)
    }
}

function Get-InteractiveUserSid {
    # TrustedInstaller/SYSTEM contexts cannot rely on HKCU:.
    # Resolve the SID of the active interactive user owning explorer.exe.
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

    # Fallback: first loaded non-system user hive under HKEY_USERS
    try {
        $hives = Get-ChildItem -Path 'Registry::HKEY_USERS' -ErrorAction SilentlyContinue |
            Where-Object { $_.PSChildName -match '^S-1-5-21-\d+-\d+-\d+-\d+$' }
        foreach ($hive in $hives) {
            return $hive.PSChildName
        }
    } catch {
        # Ignore fallback error
    }
    return $null
}

function Export-RegistryKeySafe {
    param(
        [Parameter(Mandatory = $true)][string]$RegistryPath,
        [Parameter(Mandatory = $true)][string]$OutputFile
    )
    $parent = Split-Path -Path $OutputFile -Parent
    if (-not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    # reg.exe expects HKLM\... or HKU\... format
    $regOutput = & reg.exe export $RegistryPath $OutputFile /y 2>&1
    if ($LASTEXITCODE -eq 0) {
        return $true
    }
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

        # Check if static DNS was manually configured in registry (preserve Pi-hole/AdGuard/custom DNS)
        $hasStaticDns = $false
        if (-not [string]::IsNullOrWhiteSpace($adapter.InterfaceGuid)) {
            $ifaceKey = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\{0}" -f $adapter.InterfaceGuid
            if (Test-Path -LiteralPath $ifaceKey) {
                $nameServer = (Get-ItemProperty -LiteralPath $ifaceKey -Name 'NameServer' -ErrorAction SilentlyContinue).NameServer
                if (-not [string]::IsNullOrWhiteSpace($nameServer)) {
                    $hasStaticDns = $true
                }
            }
            $ifaceKey6 = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters\Interfaces\{0}" -f $adapter.InterfaceGuid
            if (Test-Path -LiteralPath $ifaceKey6) {
                $nameServer6 = (Get-ItemProperty -LiteralPath $ifaceKey6 -Name 'NameServer' -ErrorAction SilentlyContinue).NameServer
                if (-not [string]::IsNullOrWhiteSpace($nameServer6)) {
                    $hasStaticDns = $true
                }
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

function Test-IsAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
