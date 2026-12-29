# GulOS Playbook - 02 Wi-Fi MAC Randomization
# Enables Windows random hardware addresses for Wi-Fi adapters when supported.

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-GulOSDirs
Write-GulOSLog -Component 'wifi-mac' -Message 'Configuring Wi-Fi MAC randomization...'

$wifiAdapters = Get-NetAdapter -Physical -ErrorAction SilentlyContinue |
    Where-Object { $_.PhysicalMediaType -match '802\.11|Wireless|Native 802\.11' -or $_.MediaType -match 'Native 802\.11' }

if ($null -eq $wifiAdapters -or @($wifiAdapters).Count -eq 0) {
    Write-GulOSLog -Level INFO -Component 'wifi-mac' -Message 'No physical Wi-Fi adapter detected. Nothing to do.'
    exit 0
}

$updated = 0
$classRoot = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}'
$classKeys = Get-ChildItem -Path $classRoot -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^\d{4}$' }

foreach ($adapter in $wifiAdapters) {
    $matched = $false
    foreach ($key in $classKeys) {
        $props = Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction SilentlyContinue
        if ($null -ne $props -and $props.NetCfgInstanceId -eq $adapter.InterfaceGuid) {
            try {
                New-ItemProperty -LiteralPath $key.PSPath -Name 'MacRandomizationEnabled' -PropertyType DWord -Value 1 -Force -ErrorAction Stop | Out-Null
                Write-GulOSLog -Level OK -Component 'wifi-mac' -Message ("Enabled MacRandomizationEnabled for adapter: {0}" -f $adapter.Name)
                $updated++
                $matched = $true
            } catch {
                Write-GulOSLog -Level WARN -Component 'wifi-mac' -Message ("Could not set registry flag on {0}: {1}" -f $adapter.Name, $_.Exception.Message)
            }
            break
        }
    }
    if (-not $matched) {
        Write-GulOSLog -Level INFO -Component 'wifi-mac' -Message ("Class key not matched for Wi-Fi adapter: {0}" -f $adapter.Name)
    }
}

# Also enable global WLAN random MAC flag when supported by WlanSvc
if (-not (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\WlanSvc\Interfaces')) {
    Write-GulOSLog -Level INFO -Component 'wifi-mac' -Message 'WLAN Interfaces key not present (no profiles yet).'
} else {
    $ifaceKeys = Get-ChildItem -Path 'HKLM:\SOFTWARE\Microsoft\WlanSvc\Interfaces' -ErrorAction SilentlyContinue
    foreach ($ifKey in $ifaceKeys) {
        $randPath = Join-Path $ifKey.PSPath 'RandomMacState'
        if (Test-Path -LiteralPath $randPath) {
            try {
                New-ItemProperty -LiteralPath $randPath -Name 'RandomMacState' -PropertyType DWord -Value 1 -Force -ErrorAction SilentlyContinue | Out-Null
            } catch {
                # Ignore unsupported subkeys
            }
        }
    }
}

Write-GulOSLog -Level OK -Component 'wifi-mac' -Message ("Wi-Fi MAC randomization pass complete ({0} adapter(s) updated)." -f $updated)
exit 0
