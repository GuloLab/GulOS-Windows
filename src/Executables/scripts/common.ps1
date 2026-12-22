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

function Repair-CurrentUserEnvironment {
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        if ($null -eq $id -or $null -eq $id.User) { return }
        $sid = $id.User.Value
        if ($sid -notmatch '^S-1-5-21-\d+-\d+-\d+-\d+$') { return }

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
            if (-not $already) {
                $env:PATH = "$winApps;$env:PATH"
            }
        }
    } catch { }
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

function Install-WingetPackageSafe {
    param(
        [Parameter(Mandatory = $true)][string]$PackageId,
        [Parameter(Mandatory = $true)][string]$DisplayName,
        [ValidateSet('machine', 'user', 'auto')][string]$Scope = 'auto'
    )
    Repair-CurrentUserEnvironment
    $winget = Find-WingetExe
    if ([string]::IsNullOrWhiteSpace($winget)) {
        Write-OsintLog -Level WARN -Component 'winget' -Message ("winget.exe not found (user={0}); skipping {1} ({2})." -f $env:USERNAME, $DisplayName, $PackageId)
        return $false
    }
    $listOut = (& $winget list --id $PackageId --exact --source winget --accept-source-agreements --disable-interactivity 2>&1) -join ' | '
    if ($LASTEXITCODE -eq 0 -and $listOut -match [regex]::Escape($PackageId)) {
        Write-OsintLog -Level INFO -Component 'winget' -Message ("{0} ({1}) already installed." -f $DisplayName, $PackageId)
        return $true
    }
    $attempts = @()
    if ($Scope -in @('machine', 'user')) { $attempts += $Scope }
    $attempts += 'default'

    $lastCode = -1
    $lastMsg = ''
    for ($round = 1; $round -le 2; $round++) {
        foreach ($mode in $attempts) {
            try {
                $wArgs = @('install', '--id', $PackageId, '--exact', '--source', 'winget', '--silent', '--accept-package-agreements', '--accept-source-agreements', '--disable-interactivity')
                if ($mode -ne 'default') { $wArgs += @('--scope', $mode) }
                $rawOut = @(& $winget @wArgs 2>&1)
                $lastCode = $LASTEXITCODE
                $lastMsg = Format-WingetSnippet $rawOut
                if ($lastCode -eq 0) {
                    Write-OsintLog -Level OK -Component 'winget' -Message ("Installed {0} ({1}) [{2}, user={3}]." -f $DisplayName, $PackageId, $mode, $env:USERNAME)
                    return $true
                }
                if ($lastCode -eq -1978335189) {
                    Write-OsintLog -Level INFO -Component 'winget' -Message ("{0} ({1}) already installed / no applicable update." -f $DisplayName, $PackageId)
                    return $true
                }
            } catch {
                $lastCode = -1
                $lastMsg = Format-WingetSnippet $_.Exception.Message
            }
        }
        if ($round -eq 1) {
            Write-OsintLog -Level INFO -Component 'winget' -Message ("Retrying {0} ({1}) in 5s (exit={2}: {3})" -f $DisplayName, $PackageId, $lastCode, $lastMsg)
            if ($lastCode -eq -1978335217) {
                & $winget source update --name winget --disable-interactivity 2>&1 | Out-Null
            }
            Start-Sleep -Seconds 5
        }
    }
    Write-OsintLog -Level WARN -Component 'winget' -Message ("winget install failed for {0} ({1}, user={2}, exit={3}): {4}" -f $DisplayName, $PackageId, $env:USERNAME, $lastCode, $lastMsg)
    return $false
}

function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $p = New-Object Security.Principal.WindowsPrincipal($id)
    return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
