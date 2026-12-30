# GulOS Lite Toolkit - Baseline Restore
# Restores exact original registry values, services, scheduled tasks, DNS, CompactOS and hibernation.

param(
    [ValidateSet('All', 'Registry', 'Appearance', 'Services', 'Tasks', 'Dns', 'Storage')]
    [string]$Scope = 'All',
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'
$tkDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $tkDir 'Toolkit-Common.ps1')
. (Join-Path $tkDir 'Registry-State.ps1')

$baselineDir = $script:LiteBaselineDir
$problems = New-Object System.Collections.Generic.List[string]

function ConvertTo-RegDWordInt32 {
    param([Parameter(Mandatory = $true)]$Value)
    $u64 = [int64]$Value
    if ($u64 -lt 0) { return [int]$u64 }
    $bytes = [BitConverter]::GetBytes([uint32]($u64 -band 0xFFFFFFFFL))
    return [BitConverter]::ToInt32($bytes, 0)
}

function Read-GulOSJsonArray {
    param([Parameter(Mandatory = $true)][string]$Path)
    $raw = Get-Content -LiteralPath $Path -Raw -Encoding UTF8
    if ([string]::IsNullOrWhiteSpace($raw)) { return }
    $parsed = $raw | ConvertFrom-Json
    if ($null -eq $parsed) { return }
    foreach ($item in $parsed) {
        if ($null -ne $item) { $item }
    }
}

function Restore-RegistryGroup {
    param([Parameter(Mandatory = $true)][ValidateSet('Registry', 'Appearance')][string]$Group)
    $jsonFile = Join-Path $baselineDir 'registry-values.json'
    if (-not (Test-Path -LiteralPath $jsonFile)) {
        $problems.Add("Missing baseline file: $jsonFile") | Out-Null
        return
    }
    $items = @(Read-GulOSJsonArray -Path $jsonFile)
    $restored = 0
    foreach ($it in $items) {
        if ((Get-GulOSRegistryTargetGroup -Path ([string]$it.Path) -Name ([string]$it.Name)) -ne $Group) { continue }
        try {
            if (Restore-GulOSRegistryValue -State $it) { $restored++ }
        } catch {
            $problems.Add(("{0} [{1}]: {2}" -f $it.Path, $it.Name, $_.Exception.Message)) | Out-Null
        }
    }
    Write-Host ("{0}: restored {1} value(s)." -f $Group, $restored)
}

function Restore-Services {
    $file = Join-Path $baselineDir 'services.json'
    if (-not (Test-Path -LiteralPath $file)) { $problems.Add("Missing $file") | Out-Null; return }
    $svcs = @(Read-GulOSJsonArray -Path $file)
    foreach ($s in $svcs) {
        if (-not (Get-Service -Name $s.Name -ErrorAction SilentlyContinue)) { continue }
        $mode = switch ($s.StartMode) {
            'Auto'     { 'Automatic' }
            'Manual'   { 'Manual' }
            'Disabled' { 'Disabled' }
            default    { '' }
        }
        if (-not $mode) { continue }
        try {
            Set-Service -Name $s.Name -StartupType $mode -ErrorAction Stop
            $check = Get-CimInstance -ClassName Win32_Service -Filter ("Name='{0}'" -f $s.Name) -ErrorAction SilentlyContinue
            if ($null -ne $check -and $check.StartMode -ne $s.StartMode) {
                $problems.Add(("Service {0} stayed {1} (expected {2})" -f $s.Name, $check.StartMode, $s.StartMode)) | Out-Null
            }
        } catch {
            $problems.Add(("Service {0}: {1}" -f $s.Name, $_.Exception.Message)) | Out-Null
        }
    }
    Write-Host ("Services restored from baseline ({0} entries)." -f $svcs.Count)
}

function Restore-Tasks {
    $file = Join-Path $baselineDir 'tasks.json'
    if (-not (Test-Path -LiteralPath $file)) { return }
    $tasks = @(Read-GulOSJsonArray -Path $file)
    foreach ($t in $tasks) {
        try {
            if ($t.State -eq 'Ready') {
                Enable-ScheduledTask -TaskPath $t.TaskPath -TaskName $t.TaskName -ErrorAction Stop | Out-Null
            } elseif ($t.State -eq 'Disabled') {
                Disable-ScheduledTask -TaskPath $t.TaskPath -TaskName $t.TaskName -ErrorAction Stop | Out-Null
            }
        } catch {
            $problems.Add(("Task {0}: {1}" -f $t.FullPath, $_.Exception.Message)) | Out-Null
        }
    }
    Write-Host ("Tasks restored from baseline ({0} entries)." -f $tasks.Count)
}

function Restore-Dns {
    $file = Join-Path $baselineDir 'dns.json'
    if (-not (Test-Path -LiteralPath $file)) { return }
    $entries = @(Read-GulOSJsonArray -Path $file)
    $adapters = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue)
    foreach ($e in $entries) {
        $ad = $adapters | Where-Object { $_.InterfaceGuid -eq $e.InterfaceGuid } | Select-Object -First 1
        if ($null -eq $ad) { continue }
        $servers = @()
        if ($e.StaticNameServerV4) { $servers += ($e.StaticNameServerV4 -split '[,;\s]+' | Where-Object { $_ }) }
        if ($e.StaticNameServerV6) { $servers += ($e.StaticNameServerV6 -split '[,;\s]+' | Where-Object { $_ }) }
        try {
            if ($servers.Count -gt 0) {
                Set-DnsClientServerAddress -InterfaceIndex $ad.ifIndex -ServerAddresses $servers -ErrorAction Stop
            } else {
                Set-DnsClientServerAddress -InterfaceIndex $ad.ifIndex -ResetServerAddresses -ErrorAction Stop
            }
        } catch {
            $problems.Add(("DNS {0}: {1}" -f $e.Name, $_.Exception.Message)) | Out-Null
        }
    }
    Write-Host ("DNS restored from baseline ({0} adapter(s))." -f $entries.Count)
}

function Restore-Storage {
    $file = Join-Path $baselineDir 'power.json'
    if (-not (Test-Path -LiteralPath $file)) { return }
    $pwr = Get-Content -LiteralPath $file -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($pwr.CompactOS -eq 'Standard' -and (Get-LiteCompactOS) -eq 'Compact') {
        & compact.exe /CompactOS:never 2>&1 | Out-Null
    } elseif ($pwr.CompactOS -eq 'Compact' -and (Get-LiteCompactOS) -eq 'Standard') {
        & compact.exe /CompactOS:always 2>&1 | Out-Null
    }
    if ($pwr.Hibernation -eq $true -and -not (Get-LiteHibernation)) {
        & powercfg.exe /h on 2>&1 | Out-Null
    } elseif ($pwr.Hibernation -eq $false -and (Get-LiteHibernation)) {
        & powercfg.exe /h off 2>&1 | Out-Null
    }
    Write-Host 'Storage state (CompactOS / Hibernation) restored from baseline.'
}

if (-not (Test-Path -LiteralPath $baselineDir)) {
    Write-Host ("Baseline directory not found: {0}" -f $baselineDir) -ForegroundColor Red
    exit 1
}

if ($Scope -in @('All', 'Registry'))   { Restore-RegistryGroup -Group 'Registry' }
if ($Scope -in @('All', 'Appearance')) { Restore-RegistryGroup -Group 'Appearance' }
if ($Scope -in @('All', 'Services'))   { Restore-Services }
if ($Scope -in @('All', 'Tasks'))      { Restore-Tasks }
if ($Scope -in @('All', 'Dns'))        { Restore-Dns }
if ($Scope -in @('All', 'Storage'))    { Restore-Storage }

if ($problems.Count -gt 0) {
    Write-Host ("Restore finished with {0} issue(s):" -f $problems.Count) -ForegroundColor Yellow
    foreach ($p in $problems) { Write-Host ("  - {0}" -f $p) -ForegroundColor Yellow }
    exit 1
}
Write-Host 'Restore completed cleanly with 0 errors.' -ForegroundColor Green
exit 0
