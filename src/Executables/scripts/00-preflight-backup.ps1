# GulOS Playbook - 00 Preflight & Immutable Baseline Backup
# Safe In-Place: never overwrites an existing baseline directory.
# Exits with 1 when no valid baseline exists: main.yml then halts before any change is made.

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')
$toolkitSrc = Join-Path (Split-Path -Path $scriptDir -Parent) 'GulOS-Toolkit'
. (Join-Path $toolkitSrc 'Registry-State.ps1')

# 0. Lock C:\ProgramData\GulOS before trusting or writing anything in it
try {
    $quarantined = @(Protect-GulOSRoot)
} catch {
    Write-Host ("[ERROR] [preflight] Could not secure {0}: {1}. Nothing was changed." -f $script:GulOSRoot, $_.Exception.Message)
    exit 1
}
Initialize-GulOSDirs
Write-GulOSLog -Component 'preflight' -Message "=== GulOS Playbook $script:GulOSVersion preflight started ==="
foreach ($q in $quarantined) {
    Write-GulOSLog -Level WARN -Component 'preflight' -Message ("Item not created by an administrator was moved aside: {0}" -f $q)
}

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

function Save-GulOSBackup {
    # Writes to a temporary folder, renamed only once complete: an interrupted backup never looks valid.
    # Returns a one-line summary. Throws when anything cannot be read or written.
    param([Parameter(Mandatory = $true)][string]$BackupDir)
    $ErrorActionPreference = 'Stop'
    $workDir = $BackupDir + '.partial'
    if (Test-Path -LiteralPath $workDir) { Remove-Item -LiteralPath $workDir -Recurse -Force }
    New-Item -ItemType Directory -Path $workDir -Force | Out-Null
    $save = {
        param([string]$Name, [object[]]$Items)
        ConvertTo-Json -InputObject @($Items) -Depth 4 | Set-Content -LiteralPath (Join-Path $workDir $Name) -Encoding UTF8
    }

    # Targeted services (single CIM query)
    $svcFilter = ($script:GulOSTargetServices | ForEach-Object { "Name='$_'" }) -join ' OR '
    $services = @(Get-CimInstance -ClassName Win32_Service -Filter $svcFilter | ForEach-Object {
        [PSCustomObject]@{ Name = $_.Name; StartMode = $_.StartMode; State = $_.State }
    })
    if ($services.Count -eq 0) { throw 'no targeted service could be read' }
    & $save 'services.json' $services

    # Targeted scheduled tasks (single query; one corrupted task must not hide the others)
    $allTasks = @(Get-ScheduledTask -ErrorAction SilentlyContinue)
    if ($allTasks.Count -eq 0) { throw 'no scheduled task could be read' }
    $tasks = @($allTasks | Where-Object { $script:GulOSTargetTasks -contains ($_.TaskPath + $_.TaskName) } | ForEach-Object {
        [PSCustomObject]@{ TaskPath = $_.TaskPath; TaskName = $_.TaskName; State = [string]$_.State }
    })
    & $save 'tasks.json' $tasks

    # Active power plan
    $activePower = (& powercfg.exe /getactivescheme) -join ' '
    $guidMatch = [regex]::Match($activePower, '[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}')
    if (-not $guidMatch.Success) { throw 'the active power plan could not be read' }
    [PSCustomObject]@{ Raw = $activePower; Guid = $guidMatch.Value } | ConvertTo-Json |
        Set-Content -LiteralPath (Join-Path $workDir 'power.json') -Encoding UTF8

    # Static DNS servers per adapter (empty = DHCP)
    $dns = @(Get-NetAdapter | ForEach-Object {
        $static = @{}
        foreach ($stack in @('Tcpip', 'Tcpip6')) {
            $ifaceKey = "HKLM:\SYSTEM\CurrentControlSet\Services\$stack\Parameters\Interfaces\$($_.InterfaceGuid)"
            $static[$stack] = [string](Get-ItemProperty -LiteralPath $ifaceKey -Name 'NameServer' -ErrorAction SilentlyContinue).NameServer
        }
        [PSCustomObject]@{
            Name               = $_.Name
            InterfaceGuid      = $_.InterfaceGuid
            StaticNameServerV4 = $static['Tcpip']
            StaticNameServerV6 = $static['Tcpip6']
        }
    })
    & $save 'dns.json' $dns

    # Every registry value GulOS can change (see GulOS-Toolkit\Registry-State.ps1)
    $sids = @(Get-GulOSUserSids)
    if ($sids.Count -eq 0) { throw 'no user profile is loaded, per-user settings cannot be saved' }
    $values = @(Get-GulOSRegistryState)
    & $save 'registry-values.json' $values

    Rename-Item -LiteralPath $workDir -NewName (Split-Path -Path $BackupDir -Leaf)
    return ("{0} ({1} registry values, {2} user profile(s), {3} services, {4} tasks, {5} adapters)" -f $BackupDir, $values.Count, $sids.Count, $services.Count, $tasks.Count, $dns.Count)
}

# 3. Immutable baseline on first run, dated snapshot afterwards
$hasBaseline = Test-Path -LiteralPath $script:GulOSBaselineDir
$backupDir = if ($hasBaseline) {
    Join-Path $script:GulOSSnapshotsDir (Get-Date -Format 'yyyyMMdd-HHmmss')
} else {
    $script:GulOSBaselineDir
}
try {
    Write-GulOSLog -Level OK -Component 'preflight' -Message ("Backup complete: {0}" -f (Save-GulOSBackup -BackupDir $backupDir))
} catch {
    if (-not $hasBaseline) {
        Write-GulOSLog -Level ERROR -Component 'preflight' -Message ("Baseline backup failed: {0}. Installation stopped, nothing was changed." -f $_.Exception.Message)
        exit 1
    }
    Write-GulOSLog -Level WARN -Component 'preflight' -Message ("Snapshot failed: {0}. The original baseline is intact." -f $_.Exception.Message)
}

# 4. Run before-snapshot audit if Audit-System.ps1 is bundled alongside scripts
$auditScript = Join-Path $toolkitSrc 'Audit-System.ps1'
if (Test-Path -LiteralPath $auditScript) {
    $beforePath = Join-Path $script:GulOSLogsDir 'before.json'
    try {
        & $auditScript -OutputPath $beforePath -Quiet -NoPrompt
        Write-GulOSLog -Level OK -Component 'preflight' -Message ("Before-install audit saved: {0}" -f $beforePath)
    } catch {
        Write-GulOSLog -Level WARN -Component 'preflight' -Message ("Before-install audit failed: {0}" -f $_.Exception.Message)
    }
}

Write-GulOSLog -Level OK -Component 'preflight' -Message 'Preflight completed.'
exit 0
