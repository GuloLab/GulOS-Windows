# GulOS Toolkit - Restore from Baseline Backup
# Reads C:\ProgramData\GulOS\Backups\baseline\ and restores selected items.
# A line is green only after the restored state was read back; any problem gives exit code 1.

param(
    [ValidateSet('', 'All', 'Services', 'Tasks', 'Power', 'Dns', 'Registry', 'Appearance', 'SystemRestore')][string]$Action = '',
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$p = New-Object Security.Principal.WindowsPrincipal($id)
if (-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'Administrator privileges required.' -ForegroundColor Red
    if (-not $NoPrompt) { Read-Host 'Press Enter to continue' | Out-Null }
    exit 1
}

. (Join-Path $PSScriptRoot 'Registry-State.ps1')
$baselineDir = 'C:\ProgramData\GulOS\Backups\baseline'
$problems = New-Object System.Collections.Generic.List[string]

function Add-RestoreProblem {
    param([string]$Message)
    $problems.Add($Message)
    Write-Host ("  FAILED {0}" -f $Message) -ForegroundColor Yellow
}

function Read-BaselineJson {
    param([string]$Name)
    $file = Join-Path $baselineDir $Name
    try {
        return (Get-Content -LiteralPath $file -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json)
    } catch {
        Add-RestoreProblem ("{0} is missing or unreadable in the baseline" -f $Name)
    }
}

function ConvertTo-RegDWordInt32 {
    param([Parameter(Mandatory = $true)]$Value)
    # Safely converts UInt32 / Int64 / signed Int32 JSON numbers to Int32 for REG_DWORD without overflow
    $raw = [int64]$Value
    $u32 = [uint32]($raw -band 0xFFFFFFFFL)
    return [BitConverter]::ToInt32([BitConverter]::GetBytes($u32), 0)
}

function Restore-Services {
    foreach ($s in @(Read-BaselineJson 'services.json')) {
        if ($null -eq $s) { continue }
        if ($null -eq (Get-Service -Name $s.Name -ErrorAction SilentlyContinue)) {
            Write-Host ("  Skipped service {0}: no longer present on this system" -f $s.Name) -ForegroundColor DarkGray
            continue
        }
        $startup = if ($s.StartMode -eq 'Auto') { 'Automatic' } else { $s.StartMode }
        try {
            Set-Service -Name $s.Name -StartupType $startup -ErrorAction Stop
            $now = (Get-CimInstance -ClassName Win32_Service -Filter ("Name='{0}'" -f $s.Name) -ErrorAction Stop).StartMode
            if ($now -ne $s.StartMode) { throw ("startup type is still {0}" -f $now) }
            Write-Host ("  Restored service {0} -> {1}" -f $s.Name, $startup) -ForegroundColor Green
        } catch {
            Add-RestoreProblem ("service {0}: {1}" -f $s.Name, $_.Exception.Message)
            continue
        }
        if ($s.State -eq 'Running') {
            try {
                Start-Service -Name $s.Name -ErrorAction Stop
            } catch {
                Write-Host ("  Service {0} did not start now; Windows will start it after a reboot or on demand" -f $s.Name) -ForegroundColor Yellow
            }
        }
    }
}

function Restore-Tasks {
    foreach ($t in @(Read-BaselineJson 'tasks.json')) {
        if ($null -eq $t) { continue }
        $label = $t.TaskPath + $t.TaskName
        $task = Get-ScheduledTask -TaskPath $t.TaskPath -TaskName $t.TaskName -ErrorAction SilentlyContinue
        if ($null -eq $task) {
            Write-Host ("  Skipped task {0}: no longer present on this system" -f $label) -ForegroundColor DarkGray
            continue
        }
        $wantDisabled = ($t.State -eq 'Disabled')
        try {
            if (([string]$task.State -eq 'Disabled') -ne $wantDisabled) {
                if ($wantDisabled) {
                    Disable-ScheduledTask -TaskPath $t.TaskPath -TaskName $t.TaskName -ErrorAction Stop | Out-Null
                } else {
                    Enable-ScheduledTask -TaskPath $t.TaskPath -TaskName $t.TaskName -ErrorAction Stop | Out-Null
                }
                $now = [string](Get-ScheduledTask -TaskPath $t.TaskPath -TaskName $t.TaskName -ErrorAction Stop).State
                if (($now -eq 'Disabled') -ne $wantDisabled) { throw ("state is still {0}" -f $now) }
            }
            Write-Host ("  Restored task {0} -> {1}" -f $label, $(if ($wantDisabled) { 'Disabled' } else { 'Enabled' })) -ForegroundColor Green
        } catch {
            Add-RestoreProblem ("task {0}: {1}" -f $label, $_.Exception.Message)
        }
    }
}

function Restore-Power {
    $obj = Read-BaselineJson 'power.json'
    if ($null -eq $obj) { return }
    if ([string]::IsNullOrWhiteSpace($obj.Guid)) {
        Add-RestoreProblem 'power plan: the baseline holds no plan GUID'
        return
    }
    & powercfg.exe /setactive $obj.Guid | Out-Null
    if (((& powercfg.exe /getactivescheme) -join ' ') -match [regex]::Escape($obj.Guid)) {
        Write-Host ("  Restored active power plan: {0}" -f $obj.Guid) -ForegroundColor Green
    } else {
        Add-RestoreProblem ("power plan {0} could not be activated (deleted?)" -f $obj.Guid)
    }
}

function Get-StaticDnsServers {
    # Static DNS servers configured on an adapter (empty = DHCP), IPv4 first then IPv6
    param([string]$InterfaceGuid)
    foreach ($stack in @('Tcpip', 'Tcpip6')) {
        $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$stack\Parameters\Interfaces\$InterfaceGuid"
        $raw = [string](Get-ItemProperty -LiteralPath $key -Name 'NameServer' -ErrorAction SilentlyContinue).NameServer
        $raw -split '[,\s]+' | Where-Object { $_ }
    }
}

function Restore-Dns {
    $adapters = @(Get-NetAdapter -ErrorAction SilentlyContinue)
    foreach ($d in @(Read-BaselineJson 'dns.json')) {
        if ($null -eq $d) { continue }
        # Never match on InterfaceIndex: Windows may give it to another adapter after a reboot
        $adapter = $adapters | Where-Object { $_.InterfaceGuid -eq $d.InterfaceGuid } | Select-Object -First 1
        if ($null -eq $adapter) {
            Write-Host ("  Skipped DNS on {0}: adapter not present" -f $d.Name) -ForegroundColor DarkGray
            continue
        }
        $wanted = @(("{0},{1}" -f $d.StaticNameServerV4, $d.StaticNameServerV6) -split '[,\s]+' | Where-Object { $_ })
        try {
            if ((@(Get-StaticDnsServers $d.InterfaceGuid) -join ',') -ne ($wanted -join ',')) {
                Set-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -ResetServerAddresses -ErrorAction Stop
                if ($wanted.Count -gt 0) {
                    Set-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -ServerAddresses $wanted -ErrorAction Stop
                }
                $now = @(Get-StaticDnsServers $d.InterfaceGuid) -join ','
                if ($now -ne ($wanted -join ',')) { throw ("servers are now '{0}'" -f $now) }
            }
            Write-Host ("  Restored DNS on {0} -> {1}" -f $adapter.Name, $(if ($wanted.Count -gt 0) { $wanted -join ', ' } else { 'DHCP' })) -ForegroundColor Green
        } catch {
            Add-RestoreProblem ("DNS on {0}: {1}" -f $adapter.Name, $_.Exception.Message)
        }
    }
}

function Get-LegacyRegistryState {
    # Rebuilds value states from a v0.2.0 (or older) baseline: .reg exports + registry-manifest.json + appearance.json
    $states = New-Object System.Collections.Generic.List[object]
    $regDir = Join-Path $baselineDir 'registry'
    $ap = Read-BaselineJson 'appearance.json'
    $hku = 'HKU\' + $ap.UserSid
    $cv = '\Software\Microsoft\Windows\CurrentVersion\'

    if ($null -ne $ap) {
        $map = @(
            @('HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP', 'LockScreenImagePath', 'LockScreenImagePath', 'String'),
            @('HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP', 'LockScreenImageUrl', 'LockScreenImagePath', 'String')
        )
        if (-not [string]::IsNullOrWhiteSpace($ap.UserSid)) {
            $map += @(
                @(($hku + '\Control Panel\Desktop'), 'WallPaper', 'WallPaper', 'String'),
                @(($hku + '\Control Panel\Desktop'), 'WallpaperStyle', 'WallpaperStyle', 'String'),
                @(($hku + '\Control Panel\Desktop'), 'TileWallpaper', 'TileWallpaper', 'String'),
                @(($hku + $cv + 'Themes\Personalize'), 'AppsUseLightTheme', 'AppsUseLightTheme', 'DWord'),
                @(($hku + $cv + 'Themes\Personalize'), 'SystemUsesLightTheme', 'SystemUsesLightTheme', 'DWord'),
                @(($hku + '\Software\Microsoft\Windows\DWM'), 'AccentColor', 'AccentColor', 'DWord'),
                @(($hku + $cv + 'Explorer\Accent'), 'AccentColorMenu', 'AccentColor', 'DWord'),
                @(($hku + '\Software\Microsoft\Windows\DWM'), 'ColorizationColor', 'ColorizationColor', 'DWord'),
                @(($hku + $cv + 'Explorer\Advanced\TaskbarDeveloperSettings'), 'TaskbarEndTask', 'TaskbarEndTask', 'DWord'),
                @(($hku + $cv + 'Search'), 'SearchboxTaskbarMode', 'SearchboxTaskbarMode', 'DWord')
            )
        }
        foreach ($m in $map) {
            if (@($ap.PSObject.Properties.Name) -notcontains $m[2]) { continue }
            $value = $ap.($m[2])
            if ($null -ne $value -and $m[3] -eq 'DWord') { $value = ConvertTo-RegDWordInt32 -Value $value }
            $states.Add([PSCustomObject]@{ Path = $m[0]; Name = $m[1]; Existed = ($null -ne $value); Kind = $m[3]; Data = $value; MissingRoot = '' })
        }
        # Written by GulOS together with the image path; meaningless without it
        if ($null -eq $ap.LockScreenImagePath) {
            $states.Add([PSCustomObject]@{ Path = $map[0][0]; Name = 'LockScreenImageStatus'; Existed = $false; Kind = ''; Data = $null; MissingRoot = '' })
        }
    }

    $roots = @()
    foreach ($e in @(Read-BaselineJson 'registry-manifest.json')) {
        if ($null -eq $e) { continue }
        $file = Join-Path $regDir ("{0}.reg" -f $e.Name)
        if (-not $e.Existed) {
            $roots += @{ Path = $e.Path; Missing = $true; Sections = @{} }
        } elseif ($e.Exported -and (Test-Path -LiteralPath $file)) {
            $roots += @{ Path = $e.Path; Missing = $false; Sections = (ConvertFrom-RegExport -File $file) }
        }
    }
    $hkuFiles = @{
        hku_cdm = $cv + 'ContentDeliveryManager'; hku_advinfo = $cv + 'AdvertisingInfo'; hku_explorer = $cv + 'Explorer\Advanced'
        hku_search = $cv + 'Search'; hku_gamebar = '\Software\Microsoft\GameBar'; hku_gamecfg = '\System\GameConfigStore'; hku_run = $cv + 'Run'
    }
    foreach ($name in $hkuFiles.Keys) {
        $file = Join-Path $regDir ("{0}.reg" -f $name)
        if (Test-Path -LiteralPath $file) {
            $roots += @{ Path = $hku + $hkuFiles[$name]; Missing = $false; Sections = (ConvertFrom-RegExport -File $file) }
        }
    }

    foreach ($current in @(Get-GulOSRegistryState)) {
        if (@($states | Where-Object { $_.Path -eq $current.Path -and $_.Name -eq $current.Name }).Count -gt 0) { continue }
        $root = $roots | Where-Object {
            $current.Path -eq $_.Path -or $current.Path.StartsWith($_.Path + '\', [System.StringComparison]::OrdinalIgnoreCase)
        } | Select-Object -First 1
        if ($null -eq $root) { continue }
        $state = [PSCustomObject]@{ Path = $current.Path; Name = $current.Name; Existed = $false; Kind = ''; Data = $null; MissingRoot = '' }
        $section = $root.Sections[$current.Path]
        if ($root.Missing) {
            $state.MissingRoot = $root.Path
        } elseif ($null -eq $section) {
            $state.MissingRoot = $current.Path
        } elseif ($section.ContainsKey($current.Name)) {
            $state.Existed = $true
            $state.Kind = $section[$current.Name].Kind
            $state.Data = $section[$current.Name].Data
        }
        $states.Add($state)
    }
    return $states.ToArray()
}

function Get-BaselineRegistryState {
    if (Test-Path -LiteralPath (Join-Path $baselineDir 'registry-values.json')) {
        return @(Read-BaselineJson 'registry-values.json' | ForEach-Object { $_ })
    }
    Write-Host '  Baseline made by GulOS v0.2.0 or older: using its .reg exports.' -ForegroundColor DarkGray
    return @(Get-LegacyRegistryState)
}

function Restore-RegistryGroup {
    param([ValidateSet('Registry', 'Appearance')][string]$Group)
    if (-not (Test-Path -LiteralPath $baselineDir)) {
        Add-RestoreProblem 'no baseline backup found'
        return
    }
    $states = @(Get-BaselineRegistryState | Where-Object { $null -ne $_ -and (Get-GulOSRegistryTargetGroup -Path $_.Path -Name $_.Name) -eq $Group })
    $saved = @{}
    $changed = 0
    foreach ($s in $states) {
        $label = "{0} [{1}]" -f $s.Path, $s.Name
        $saved[$label] = $true
        try {
            if (Restore-GulOSRegistryValue -State $s) {
                $changed++
                Write-Host ("  Restored {0} -> {1}" -f $label, $(if ($s.Existed) { @($s.Data) -join ',' } else { 'removed (not set before GulOS)' })) -ForegroundColor Green
            }
        } catch {
            Add-RestoreProblem ("{0}: {1}" -f $label, $_.Exception.Message)
        }
    }
    foreach ($current in @(Get-GulOSRegistryState)) {
        $label = "{0} [{1}]" -f $current.Path, $current.Name
        if ($current.Existed -and -not $saved.ContainsKey($label) -and (Get-GulOSRegistryTargetGroup -Path $current.Path -Name $current.Name) -eq $Group) {
            Add-RestoreProblem ("{0}: original state unknown (not in this baseline), left as is" -f $label)
        }
    }
    Write-Host ("  {0}: {1} saved value(s), {2} changed back." -f $Group, $states.Count, $changed)
}

function Restore-Registry { Restore-RegistryGroup -Group 'Registry' }

function Restore-Appearance {
    Restore-RegistryGroup -Group 'Appearance'
    Write-Host '  Sign out and back in to refresh the wallpaper and colors.'
}

function Invoke-RestoreAction {
    param([string]$Name)
    switch ($Name) {
        'All' {
            Restore-Services
            Restore-Tasks
            Restore-Power
            Restore-Dns
            Restore-Registry
            Restore-Appearance
        }
        'Services'      { Restore-Services }
        'Tasks'         { Restore-Tasks }
        'Power'         { Restore-Power }
        'Dns'           { Restore-Dns }
        'Registry'      { Restore-Registry }
        'Appearance'    { Restore-Appearance }
        'SystemRestore' { Start-Process rstrui.exe; Write-Host 'Launched Windows System Restore (rstrui.exe).'; return }
    }
    if ($problems.Count -gt 0) {
        Write-Host ("Restore INCOMPLETE: {0} problem(s) listed above." -f $problems.Count) -ForegroundColor Yellow
    } else {
        Write-Host 'Restore finished and verified. Reboot Windows to apply all changes.' -ForegroundColor Green
    }
}

if (-not [string]::IsNullOrWhiteSpace($Action)) {
    Invoke-RestoreAction -Name $Action
    if ($problems.Count -gt 0) { exit 1 }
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
Write-Host '  6. Restore registry values changed by GulOS'
Write-Host '  7. Restore appearance only (wallpaper / theme / accent / lockscreen)'
Write-Host '  8. Launch Windows System Restore (rstrui.exe)'
Write-Host '  0. Cancel'
$c = Read-Host 'Select'

$menu = @{ '1' = 'All'; '2' = 'Services'; '3' = 'Tasks'; '4' = 'Power'; '5' = 'Dns'; '6' = 'Registry'; '7' = 'Appearance'; '8' = 'SystemRestore' }
if ($menu.ContainsKey($c)) { Invoke-RestoreAction -Name $menu[$c] }

Read-Host 'Press Enter to continue' | Out-Null
