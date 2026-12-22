# GulOS OSINT Toolkit - Reversible MAC Spoofing (Ethernet & Wi-Fi)
# Generates valid Unicast Locally Administered Addresses (LAA): second hex nibble in [2, 6, A, E].
# Warning: may disconnect 802.1X or MAC-filtered networks; restore original anytime.

param(
    [ValidateSet('', 'ListAdapters', 'Random', 'Vendor', 'Custom', 'Restore')][string]$Action = '',
    [string]$AdapterName = '',
    [ValidateSet('a', 'b', 'c', 'd')][string]$VendorCode = 'a',
    [string]$CustomMac = '',
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'
$baselineMacFile = 'C:\ProgramData\GulOS-OSINT\Backups\baseline\mac.json'
$classRoot = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}'

function New-ValidLaaMacAddress {
    param(
        [string]$OuiPrefix = ''
    )
    $rng = New-Object System.Random
    $laaNibbles = @('2', '6', 'A', 'E')
    $hexChars = '0123456789ABCDEF'

    if (-not [string]::IsNullOrWhiteSpace($OuiPrefix)) {
        $clean = ($OuiPrefix -replace '[^0-9A-Fa-f]', '').ToUpperInvariant()
        if ($clean.Length -eq 6) {
            # Force LAA + Unicast bits on the first octet (bit 0 = 0, bit 1 = 1)
            $b0 = [Convert]::ToByte($clean.Substring(0, 2), 16)
            $b0 = ($b0 -band 0xFE) -bor 0x02
            $prefix = ('{0:X2}' -f $b0) + $clean.Substring(2, 4)
            $tail = ''
            for ($i = 0; $i -lt 6; $i++) { $tail += $hexChars[$rng.Next(0, 16)] }
            return ($prefix + $tail)
        }
    }

    $first = $hexChars[$rng.Next(0, 16)]
    $second = $laaNibbles[$rng.Next(0, $laaNibbles.Count)]
    $rest = ''
    for ($i = 0; $i -lt 10; $i++) { $rest += $hexChars[$rng.Next(0, 16)] }
    return ($first + $second + $rest)
}

function Test-ValidMacFormat([string]$Mac) {
    $clean = ($Mac -replace '[^0-9A-Fa-f]', '').ToUpperInvariant()
    if ($clean.Length -ne 12) { return $null }
    if ($clean -notmatch '^[0-9A-F][02468ACE][0-9A-F]{10}$') { return $null }
    return $clean
}

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$p = New-Object Security.Principal.WindowsPrincipal($id)
if ($Action -ne 'ListAdapters' -and -not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Output 'Administrator privileges required.'
    if (-not $NoPrompt) { Read-Host 'Press Enter to continue' | Out-Null }
    exit 1
}

function Get-AdapterRegKey([string]$InterfaceGuid) {
    $keys = Get-ChildItem -Path $classRoot -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^\d{4}$' }
    foreach ($k in $keys) {
        $props = Get-ItemProperty -LiteralPath $k.PSPath -ErrorAction SilentlyContinue
        if ($null -ne $props -and $props.NetCfgInstanceId -eq $InterfaceGuid) { return $k }
    }
    return $null
}

$baselineMacs = @{}
if (Test-Path -LiteralPath $baselineMacFile) {
    try {
        $rawList = Get-Content -LiteralPath $baselineMacFile -Raw | ConvertFrom-Json
        foreach ($bm in $rawList) {
            if (-not [string]::IsNullOrWhiteSpace($bm.InterfaceGuid)) {
                $baselineMacs[$bm.InterfaceGuid] = $bm
            }
        }
    } catch { }
}

$phys = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue)
if ($Action -eq 'ListAdapters') {
    $rows = @()
    foreach ($ad in $phys) {
        $orig = if ($baselineMacs.ContainsKey($ad.InterfaceGuid)) { [string]$baselineMacs[$ad.InterfaceGuid].OriginalMacAddress } else { 'unknown' }
        $rows += [PSCustomObject]@{ Name = [string]$ad.Name; Status = [string]$ad.Status; Current = [string]$ad.MacAddress; Origin = $orig }
    }
    ConvertTo-Json -InputObject @($rows) -Compress
    exit 0
}
if ($phys.Count -eq 0) {
    Write-Output 'No physical network adapters detected.'
    if (-not $NoPrompt) { Read-Host 'Press Enter to continue' | Out-Null }
    exit 0
}
if (-not [string]::IsNullOrWhiteSpace($Action)) {
    $target = if (-not [string]::IsNullOrWhiteSpace($AdapterName)) {
        $phys | Where-Object { $_.Name -eq $AdapterName } | Select-Object -First 1
    } else {
        $phys | Select-Object -First 1
    }
    if ($null -eq $target) { Write-Output ("Adapter not found: {0}" -f $AdapterName); exit 1 }
    $regKey = Get-AdapterRegKey -InterfaceGuid $target.InterfaceGuid
    if ($null -eq $regKey) { Write-Output 'Driver registry key not found for this adapter.'; exit 1 }
    $newMac = $null
    $restore = $false
    switch ($Action) {
        'Random' { $newMac = New-ValidLaaMacAddress }
        'Vendor' {
            $oui = switch ($VendorCode) { 'a' { '001B21' } 'b' { '00E04C' } 'c' { '14FEB5' } 'd' { '28D244' } default { '' } }
            $newMac = New-ValidLaaMacAddress -OuiPrefix $oui
        }
        'Custom' {
            $newMac = Test-ValidMacFormat -Mac $CustomMac
            if ($null -eq $newMac) { Write-Output 'Invalid unicast MAC address (12 hex chars required).'; exit 1 }
        }
        'Restore' { $restore = $true }
    }
    if ($restore) {
        Remove-ItemProperty -LiteralPath $regKey.PSPath -Name 'NetworkAddress' -ErrorAction SilentlyContinue
        Write-Output ("Removed NetworkAddress override on {0}. Cycling adapter..." -f $target.Name)
    } else {
        New-ItemProperty -LiteralPath $regKey.PSPath -Name 'NetworkAddress' -PropertyType String -Value $newMac -Force | Out-Null
        Write-Output ("Set NetworkAddress={0} on {1}. Cycling adapter..." -f $newMac, $target.Name)
    }
    Restart-NetAdapter -Name $target.Name -Confirm:$false -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    $after = Get-NetAdapter -Name $target.Name -ErrorAction SilentlyContinue
    if ($null -ne $after) {
        Write-Output ("Current MAC after cycle: {0}" -f $after.MacAddress)
    }
    exit 0
}

Write-Host ''
Write-Host '--- GulOS OSINT MAC Spoofing (Reversible) ---' -ForegroundColor Cyan
Write-Host 'WARNING: Changing MAC may interrupt 802.1X, captive portals, or MAC-filtered routers.' -ForegroundColor Yellow
Write-Host ''
for ($i = 0; $i -lt $phys.Count; $i++) {
    $ad = $phys[$i]
    $orig = if ($baselineMacs.ContainsKey($ad.InterfaceGuid)) { $baselineMacs[$ad.InterfaceGuid].OriginalMacAddress } else { 'unknown' }
    Write-Host ("  [{0}] {1,-14} Status={2,-6} Current={3}  Origin={4}" -f ($i + 1), $ad.Name, $ad.Status, $ad.MacAddress, $orig)
}
Write-Host '  [0] Cancel'
$sel = Read-Host 'Select adapter number'
if ($sel -eq '0' -or -not ($sel -match '^\d+$')) { exit 0 }
$idx = [int]$sel - 1
if ($idx -lt 0 -or $idx -ge $phys.Count) { exit 0 }

$target = $phys[$idx]
$regKey = Get-AdapterRegKey -InterfaceGuid $target.InterfaceGuid
if ($null -eq $regKey) {
    Write-Host 'Driver registry key not found for this adapter.' -ForegroundColor Red
    Read-Host 'Press Enter to continue' | Out-Null
    exit 1
}

Write-Host ''
Write-Host ("Selected: {0} ({1})" -f $target.Name, $target.InterfaceDescription) -ForegroundColor Cyan
Write-Host '  1. Apply random valid LAA MAC'
Write-Host '  2. Apply random LAA MAC with vendor-style prefix (Intel/Realtek/Dell/Lenovo)'
Write-Host '  3. Apply custom MAC address (12 hex chars, unicast)'
Write-Host '  4. Restore ORIGINAL hardware MAC (remove NetworkAddress override)'
Write-Host '  0. Cancel'
$act = Read-Host 'Select action'

$newMac = $null
$restore = $false
switch ($act) {
    '1' { $newMac = New-ValidLaaMacAddress }
    '2' {
        Write-Host '  a) Intel (00:1B:21)  b) Realtek (00:E0:4C)  c) Dell (14:FE:B5)  d) Lenovo (28:D2:44)'
        $vp = (Read-Host 'Select prefix').Trim().ToLowerInvariant()
        $oui = switch ($vp) {
            'a' { '001B21' }
            'b' { '00E04C' }
            'c' { '14FEB5' }
            'd' { '28D244' }
            default { '' }
        }
        $newMac = New-ValidLaaMacAddress -OuiPrefix $oui
    }
    '3' {
        $raw = Read-Host 'Enter MAC (e.g. 02AABBCCDDEE or 02-AA-BB-CC-DD-EE)'
        $newMac = Test-ValidMacFormat -Mac $raw
        if ($null -eq $newMac) {
            Write-Host 'Invalid unicast MAC address.' -ForegroundColor Red
            Read-Host 'Press Enter to continue' | Out-Null
            exit 1
        }
    }
    '4' { $restore = $true }
    default { exit 0 }
}

if ($restore) {
    Remove-ItemProperty -LiteralPath $regKey.PSPath -Name 'NetworkAddress' -ErrorAction SilentlyContinue
    Write-Host 'Removed NetworkAddress override. Cycling adapter...' -ForegroundColor Yellow
} else {
    New-ItemProperty -LiteralPath $regKey.PSPath -Name 'NetworkAddress' -PropertyType String -Value $newMac -Force | Out-Null
    Write-Host ("Set NetworkAddress={0}. Cycling adapter..." -f $newMac) -ForegroundColor Yellow
}

Restart-NetAdapter -Name $target.Name -Confirm:$false -ErrorAction SilentlyContinue
Start-Sleep -Seconds 3
$after = Get-NetAdapter -Name $target.Name -ErrorAction SilentlyContinue
if ($null -ne $after) {
    Write-Host ("Current MAC after cycle: {0}" -f $after.MacAddress) -ForegroundColor Green
    if (-not $restore) {
        $cleanAfter = ($after.MacAddress -replace '[^0-9A-Fa-f]', '').ToUpperInvariant()
        if ($cleanAfter -ne $newMac) {
            Write-Host '[NOTE] Driver may not support custom MAC spoofing or requires a full reboot.' -ForegroundColor Yellow
        }
    }
}

Read-Host 'Press Enter to continue' | Out-Null
