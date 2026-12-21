# GulOS OSINT - Shared PowerShell 5.1 helpers
# Pure ASCII, idempotent, honest OPSEC & Safe In-Place utilities.

$script:OsintRoot = 'C:\ProgramData\GulOS-OSINT'
$script:OsintLogsDir = Join-Path $script:OsintRoot 'Logs'
$script:OsintBackupsDir = Join-Path $script:OsintRoot 'Backups'
$script:OsintBaselineDir = Join-Path $script:OsintBackupsDir 'baseline'
$script:OsintSnapshotsDir = Join-Path $script:OsintBackupsDir 'snapshots'
$script:OsintAssetsDir = Join-Path $script:OsintRoot 'Assets'
$script:OsintToolkitDir = Join-Path $script:OsintRoot 'Toolkit'
$script:OsintInstallLog = Join-Path $script:OsintLogsDir 'install.log'
$script:OsintCasesDir = 'C:\OSINT-Cases'
$script:OsintToolsDir = 'C:\OSINT-Tools'
$script:OsintKillSwitchPrefix = 'GulOS-OSINT-KS-'

$script:OsintTargetServices = @(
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

$script:OsintTargetTasks = @(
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

function Initialize-OsintDirs {
    $dirs = @(
        $script:OsintRoot,
        $script:OsintLogsDir,
        $script:OsintBackupsDir,
        $script:OsintSnapshotsDir,
        $script:OsintAssetsDir,
        $script:OsintToolkitDir
    )
    foreach ($dir in $dirs) {
        if (-not (Test-Path -LiteralPath $dir)) {
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
        }
    }
}

function Write-OsintLog {
    param(
        [Parameter(Mandatory = $true)][string]$Message,
        [ValidateSet('INFO', 'WARN', 'ERROR', 'OK')][string]$Level = 'INFO',
        [string]$Component = 'GulOS-OSINT'
    )
    try {
        Initialize-OsintDirs
        $ts = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
        $line = "[{0}] [{1}] [{2}] {3}" -f $ts, $Level, $Component, $Message
        Add-Content -LiteralPath $script:OsintInstallLog -Value $line -Encoding ASCII
        Write-Output $line
    } catch {
        Write-Output ("[{0}] [{1}] {2}" -f $Level, $Component, $Message)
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
        Write-OsintLog -Level WARN -Component 'common' -Message ("Failed to query explorer.exe owner SID: {0}" -f $_.Exception.Message)
    }
    try {
        $hives = Get-ChildItem -Path 'Registry::HKEY_USERS' -ErrorAction SilentlyContinue |
            Where-Object { $_.PSChildName -match '^S-1-5-21-\d+-\d+-\d+-\d+$' }
        foreach ($h in $hives) { return $h.PSChildName }
    } catch { }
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
    $null = & reg.exe export $RegistryPath $OutputFile /y 2>&1
    return ($LASTEXITCODE -eq 0)
}

function Get-ActivePhysicalDhcpAdapters {
    $excludePattern = '(?i)(TAP|TUN|Wintun|WireGuard|Tailscale|ZeroTier|OpenVPN|Hyper-V|vEthernet|WSL|Loopback|VMware|VirtualBox|Bluetooth|Cisco|Fortinet|AnyConnect|NordLynx|Proton|Mullvad)'
    $result = @()

    try {
        $adapters = Get-NetAdapter -Physical -ErrorAction Stop | Where-Object { $_.Status -eq 'Up' }
    } catch {
        Write-OsintLog -Level WARN -Component 'net' -Message ("Get-NetAdapter failed: {0}" -f $_.Exception.Message)
        return @()
    }

    foreach ($adapter in $adapters) {
        $label = "{0} ({1})" -f $adapter.Name, $adapter.InterfaceDescription
        if ($adapter.Name -match $excludePattern -or $adapter.InterfaceDescription -match $excludePattern) {
            Write-OsintLog -Level INFO -Component 'net' -Message ("Skipping virtual/VPN adapter: {0}" -f $label)
            continue
        }
        $ipIfV4 = Get-NetIPInterface -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue
        if ($null -eq $ipIfV4 -or $ipIfV4.Dhcp -ne 'Enabled') {
            Write-OsintLog -Level INFO -Component 'net' -Message ("Skipping non-DHCP adapter: {0}" -f $label)
            continue
        }
        $hasStaticDns = $false
        if (-not [string]::IsNullOrWhiteSpace($adapter.InterfaceGuid)) {
            foreach ($fam in @('Tcpip', 'Tcpip6')) {
                $ifaceKey = "HKLM:\SYSTEM\CurrentControlSet\Services\$fam\Parameters\Interfaces\{0}" -f $adapter.InterfaceGuid
                if (Test-Path -LiteralPath $ifaceKey) {
                    $ns = (Get-ItemProperty -LiteralPath $ifaceKey -Name 'NameServer' -ErrorAction SilentlyContinue).NameServer
                    if (-not [string]::IsNullOrWhiteSpace($ns)) { $hasStaticDns = $true }
                }
            }
        }
        if ($hasStaticDns) {
            Write-OsintLog -Level INFO -Component 'net' -Message ("Skipping adapter with static DNS: {0}" -f $label)
            continue
        }
        $result += $adapter
    }
    return $result
}

function Find-WingetExe {
    $cmd = Get-Command -Name 'winget.exe' -ErrorAction SilentlyContinue
    if ($null -ne $cmd -and -not [string]::IsNullOrWhiteSpace($cmd.Source)) {
        return $cmd.Source
    }
    $appDirs = Get-ChildItem -Path "$env:ProgramFiles\WindowsApps" -Filter 'Microsoft.DesktopAppInstaller_*_x64__8wekyb3d8bbwe' -Directory -ErrorAction SilentlyContinue |
        Sort-Object -Property Name -Descending
    foreach ($d in $appDirs) {
        $candidate = Join-Path $d.FullName 'winget.exe'
        if (Test-Path -LiteralPath $candidate) { return $candidate }
    }
    return $null
}

function Install-WingetPackageSafe {
    param(
        [Parameter(Mandatory = $true)][string]$PackageId,
        [Parameter(Mandatory = $true)][string]$DisplayName,
        [ValidateSet('machine', 'user', 'auto')][string]$Scope = 'auto'
    )
    $winget = Find-WingetExe
    if ([string]::IsNullOrWhiteSpace($winget)) {
        Write-OsintLog -Level WARN -Component 'winget' -Message ("winget.exe not found; skipping {0} ({1})." -f $DisplayName, $PackageId)
        return $false
    }
    $listOut = (& $winget list --id $PackageId --exact --accept-source-agreements 2>&1) -join "`n"
    if ($LASTEXITCODE -eq 0 -and $listOut -match [regex]::Escape($PackageId)) {
        Write-OsintLog -Level INFO -Component 'winget' -Message ("{0} ({1}) already installed." -f $DisplayName, $PackageId)
        return $true
    }
    try {
        if ($Scope -in @('machine', 'user')) {
            $argsScoped = @('install', '--id', $PackageId, '--exact', '--silent', '--accept-package-agreements', '--accept-source-agreements', '--scope', $Scope)
            & $winget @argsScoped 2>&1 | Out-Null
            if ($LASTEXITCODE -eq 0) {
                Write-OsintLog -Level OK -Component 'winget' -Message ("Installed {0} ({1}) [{2}]." -f $DisplayName, $PackageId, $Scope)
                return $true
            }
        }
        & $winget install --id $PackageId --exact --silent --accept-package-agreements --accept-source-agreements 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) {
            Write-OsintLog -Level OK -Component 'winget' -Message ("Installed {0} ({1}) [default]." -f $DisplayName, $PackageId)
            return $true
        }
        Write-OsintLog -Level WARN -Component 'winget' -Message ("winget install failed for {0} ({1}), exit code {2}." -f $DisplayName, $PackageId, $LASTEXITCODE)
        return $false
    } catch {
        Write-OsintLog -Level WARN -Component 'winget' -Message ("Error installing {0}: {1}" -f $DisplayName, $_.Exception.Message)
        return $false
    }
}

function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $p = New-Object Security.Principal.WindowsPrincipal($id)
    return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
