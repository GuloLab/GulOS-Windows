# GulOS Lite - 00 Preflight Checks & Atomic Baseline Backup
# Safe In-Place: builds an immutable baseline before any modification.

$ErrorActionPreference = 'Stop'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

$execRoot = Split-Path -Path $scriptDir -Parent
$toolkitSrc = Join-Path $execRoot 'GulOS-Lite-Toolkit'
. (Join-Path $toolkitSrc 'Registry-State.ps1')

function Write-GulOSJsonList {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [AllowEmptyCollection()][object[]]$Items
    )
    $json = ConvertTo-Json -InputObject @($Items) -Depth 5
    [System.IO.File]::WriteAllText($Path, $json, (New-Object System.Text.UTF8Encoding($false)))
}

function Save-GulOSLiteBackup {
    param([Parameter(Mandatory = $true)][string]$BackupDir)
    $partial = "$BackupDir.partial"
    if (Test-Path -LiteralPath $partial) {
        Remove-Item -LiteralPath $partial -Recurse -Force
    }
    New-Item -ItemType Directory -Path $partial -Force | Out-Null

    try {
        # 1. Target services state
        $svcList = New-Object System.Collections.Generic.List[object]
        foreach ($svcName in $script:GulOSTargetServices) {
            $svc = Get-Service -Name $svcName -ErrorAction SilentlyContinue
            if ($null -eq $svc) { continue }
            $cimSvc = Get-CimInstance -ClassName Win32_Service -Filter "Name='$svcName'" -ErrorAction SilentlyContinue
            $startMode = if ($null -ne $cimSvc) { [string]$cimSvc.StartMode } else { 'Unknown' }
            $svcList.Add([PSCustomObject]@{
                Name      = $svcName
                StartMode = $startMode
                State     = [string]$svc.Status
            }) | Out-Null
        }
        Write-GulOSJsonList -Path (Join-Path $partial 'services.json') -Items $svcList.ToArray()

        # 2. Target scheduled tasks state
        $taskList = New-Object System.Collections.Generic.List[object]
        foreach ($fullPath in $script:GulOSTargetTasks) {
            $lastSlash = $fullPath.LastIndexOf('\')
            $tPath = $fullPath.Substring(0, $lastSlash + 1)
            $tName = $fullPath.Substring($lastSlash + 1)
            $tObj = Get-ScheduledTask -TaskPath $tPath -TaskName $tName -ErrorAction SilentlyContinue
            if ($null -eq $tObj) { continue }
            $taskList.Add([PSCustomObject]@{
                FullPath = $fullPath
                TaskPath = $tPath
                TaskName = $tName
                State    = [string]$tObj.State
            }) | Out-Null
        }
        Write-GulOSJsonList -Path (Join-Path $partial 'tasks.json') -Items $taskList.ToArray()

        # 3. Power plan & storage state
        $activeScheme = (& powercfg.exe /getactivescheme 2>&1) -join ' '
        $pwrObj = [PSCustomObject]@{
            ActiveScheme = $activeScheme.Trim()
            CompactOS    = Get-CompactOSState
            Hibernation  = Get-HibernationState
        }
        $pwrJson = $pwrObj | ConvertTo-Json -Depth 4
        [System.IO.File]::WriteAllText((Join-Path $partial 'power.json'), $pwrJson, (New-Object System.Text.UTF8Encoding($false)))

        # 4. Physical network adapters DNS state
        $dnsList = New-Object System.Collections.Generic.List[object]
        $adapters = Get-NetAdapter -Physical -ErrorAction Stop
        foreach ($ad in $adapters) {
            $v4 = ''
            $v6 = ''
            if (-not [string]::IsNullOrWhiteSpace($ad.InterfaceGuid)) {
                $k4 = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\{0}" -f $ad.InterfaceGuid
                if (Test-Path -LiteralPath $k4) { $v4 = [string](Get-ItemProperty -LiteralPath $k4 -Name 'NameServer' -ErrorAction SilentlyContinue).NameServer }
                $k6 = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters\Interfaces\{0}" -f $ad.InterfaceGuid
                if (Test-Path -LiteralPath $k6) { $v6 = [string](Get-ItemProperty -LiteralPath $k6 -Name 'NameServer' -ErrorAction SilentlyContinue).NameServer }
            }
            $dnsList.Add([PSCustomObject]@{
                Name               = [string]$ad.Name
                InterfaceIndex     = [int]$ad.ifIndex
                InterfaceGuid      = [string]$ad.InterfaceGuid
                StaticNameServerV4 = $v4
                StaticNameServerV6 = $v6
            }) | Out-Null
        }
        Write-GulOSJsonList -Path (Join-Path $partial 'dns.json') -Items $dnsList.ToArray()

        # 5. Value-level registry snapshot
        $regItems = @(Get-GulOSRegistryState)
        Write-GulOSJsonList -Path (Join-Path $partial 'registry-values.json') -Items $regItems

        if (Test-Path -LiteralPath $BackupDir) {
            Remove-Item -LiteralPath $BackupDir -Recurse -Force
        }
        Move-Item -LiteralPath $partial -Destination $BackupDir -Force
        return ("services={0}, tasks={1}, dns={2}, regValues={3}" -f $svcList.Count, $taskList.Count, $dnsList.Count, $regItems.Count)
    } catch {
        if (Test-Path -LiteralPath $partial) {
            Remove-Item -LiteralPath $partial -Recurse -Force -ErrorAction SilentlyContinue
        }
        throw
    }
}

try {
    $moved = @(Protect-GulOSLiteRoot)
    if ($moved.Count -gt 0) {
        Write-GulOSLog -Level WARN -Component 'preflight' -Message ("Quarantined {0} untrusted item(s) under GulOS-Lite root." -f $moved.Count)
    }
    Initialize-GulOSDirs
    Write-GulOSLog -Component 'preflight' -Message ("=== GulOS Lite Playbook {0} preflight ===" -f $script:GulOSVersion)

    $build = Get-WindowsBuildNumber
    $supported = @(19045, 22621, 22631, 26100, 26200, 26300)
    if ($supported -notcontains $build) {
        Write-GulOSLog -Level WARN -Component 'preflight' -Message ("Build {0} is outside the tested list ({1}); continuing carefully." -f $build, ($supported -join ', '))
    } else {
        Write-GulOSLog -Level OK -Component 'preflight' -Message ("Detected supported Windows build: {0}" -f $build)
    }

    # Check free disk space on system drive
    $sysDrive = Get-CimInstance -ClassName Win32_LogicalDisk -Filter ("DeviceID='{0}'" -f $env:SystemDrive) -ErrorAction SilentlyContinue
    if ($null -ne $sysDrive) {
        $freeGb = [math]::Round($sysDrive.FreeSpace / 1GB, 2)
        Write-GulOSLog -Level INFO -Component 'preflight' -Message ("System drive {0} free space: {1} GB" -f $env:SystemDrive, $freeGb)
    }

    # Immutable baseline backup (created only once on first install)
    if (-not (Test-Path -LiteralPath (Join-Path $script:GulOSBaselineDir 'registry-values.json'))) {
        $summary = Save-GulOSLiteBackup -BackupDir $script:GulOSBaselineDir
        Write-GulOSLog -Level OK -Component 'preflight' -Message ("Baseline backup created ({0}): {1}" -f $summary, $script:GulOSBaselineDir)
    } else {
        Write-GulOSLog -Level INFO -Component 'preflight' -Message 'Immutable baseline already exists; preserving original snapshot.'
    }

    # Save pre-install audit JSON
    $auditScript = Join-Path $toolkitSrc 'Audit-System.ps1'
    $beforeJson = Join-Path $script:GulOSLogsDir 'before.json'
    if (Test-Path -LiteralPath $auditScript) {
        & $auditScript -OutputPath $beforeJson -Quiet -NoPrompt
        Write-GulOSLog -Level OK -Component 'preflight' -Message ("Pre-install audit saved: {0}" -f $beforeJson)
    }

    exit 0
} catch {
    Write-GulOSLog -Level ERROR -Component 'preflight' -Message ("Preflight failed: {0}" -f $_.Exception.Message)
    exit 1
}
