# GulOS Playbook - 05 Power Plan & Fast Startup Configuration
# Safe In-Place: never deletes existing OEM or custom power plans.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('GulOSPlan', 'GulOSLaptopPlan', 'FastStartupOff')]
    [string]$Action
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-GulOSDirs

if ($Action -eq 'FastStartupOff') {
    $powerKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power'
    try {
        if (-not (Test-Path -LiteralPath $powerKey)) {
            New-Item -Path $powerKey -Force -ErrorAction Stop | Out-Null
        }
        New-ItemProperty -LiteralPath $powerKey -Name 'HiberbootEnabled' -PropertyType DWord -Value 0 -Force -ErrorAction Stop | Out-Null
        Write-GulOSLog -Level OK -Component 'power' -Message 'Fast Startup disabled (HiberbootEnabled=0).'
    } catch {
        Write-GulOSLog -Level WARN -Component 'power' -Message ("Could not disable Fast Startup: {0}" -f $_.Exception.Message)
    }
    exit 0
}

if ($Action -eq 'GulOSPlan') {
    $planName = 'GulOS Performance'
    $listOutput = (& powercfg.exe /list) -join "`n"
    $existingGuid = $null

    foreach ($line in ($listOutput -split "`n")) {
        if ($line -match $planName) {
            $m = [regex]::Match($line, '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}')
            if ($m.Success) {
                $existingGuid = $m.Value
                break
            }
        }
    }

    if ([string]::IsNullOrWhiteSpace($existingGuid)) {
        # Duplicate High Performance if present, otherwise Balanced
        $sourceGuid = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
        if ($listOutput -notmatch $sourceGuid) {
            $sourceGuid = '381b4222-f694-41f0-9685-ff5bb260df2e'
        }
        $dupOut = (& powercfg.exe /duplicatescheme $sourceGuid) -join ' '
        $m = [regex]::Match($dupOut, '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}')
        if (-not $m.Success) {
            Write-GulOSLog -Level WARN -Component 'power' -Message ("Could not duplicate base power plan: {0}" -f $dupOut)
            exit 0
        }
        $existingGuid = $m.Value
        & powercfg.exe /changename $existingGuid $planName 'Balanced gaming responsiveness plan added by GulOS Playbook.' | Out-Null
        Write-GulOSLog -Level OK -Component 'power' -Message ("Created power plan '{0}' ({1})." -f $planName, $existingGuid)
    } else {
        Write-GulOSLog -Level INFO -Component 'power' -Message ("Power plan '{0}' already exists ({1}). Re-applying settings." -f $planName, $existingGuid)
    }

    # Conservative AC settings (USB selective suspend OFF, PCIe ASPM OFF on AC)
    # USB subgroup: 2a737441-1930-4402-8d77-b2bebba308a3 / Selective suspend: 48e6b7a6-50f5-4782-a5d4-53bb8f07e226
    & powercfg.exe /setacvalueindex $existingGuid 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 | Out-Null
    # PCIe subgroup: 501a4d13-42af-4429-9fd1-a8218c268e20 / ASPM: ee12f906-d277-404b-b6da-e5fa1a576df5
    & powercfg.exe /setacvalueindex $existingGuid 501a4d13-42af-4429-9fd1-a8218c268e20 ee12f906-d277-404b-b6da-e5fa1a576df5 0 | Out-Null

    & powercfg.exe /setactive $existingGuid | Out-Null
    if (((& powercfg.exe /getactivescheme) -join ' ') -match $existingGuid) {
        Write-GulOSLog -Level OK -Component 'power' -Message ("Activated power plan '{0}' ({1}). Existing plans untouched." -f $planName, $existingGuid)
    } else {
        Write-GulOSLog -Level WARN -Component 'power' -Message ("Power plan '{0}' ({1}) could not be activated." -f $planName, $existingGuid)
    }

    # Modern Standby (S0ix) Power Mode Overlay support
    if (Test-ModernStandbyAvailable -PowercfgOutput (& powercfg.exe /a)) {
        $pmKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes'
        if (Test-Path -LiteralPath $pmKey) {
            # Best Performance overlay on AC
            New-ItemProperty -LiteralPath $pmKey -Name 'ActiveOverlayAcPowerScheme' -PropertyType String -Value 'ded574b5-45a0-4f42-8737-46345c09c238' -Force -ErrorAction SilentlyContinue | Out-Null
            Write-GulOSLog -Level INFO -Component 'power' -Message 'Modern Standby (S0ix) detected: set AC overlay to Best Performance.'
        }
    }
}

if ($Action -eq 'GulOSLaptopPlan') {
    $planName = 'GulOS Laptop Balanced'
    $listOutput = (& powercfg.exe /list) -join "`n"
    $existingGuid = $null

    foreach ($line in ($listOutput -split "`n")) {
        if ($line -match $planName) {
            $m = [regex]::Match($line, '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}')
            if ($m.Success) {
                $existingGuid = $m.Value
                break
            }
        }
    }

    if ([string]::IsNullOrWhiteSpace($existingGuid)) {
        # Duplicate Balanced scheme to preserve laptop battery efficiency and sleep states
        $sourceGuid = '381b4222-f694-41f0-9685-ff5bb260df2e'
        $dupOut = (& powercfg.exe /duplicatescheme $sourceGuid) -join ' '
        $m = [regex]::Match($dupOut, '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}')
        if (-not $m.Success) {
            Write-GulOSLog -Level WARN -Component 'power' -Message ("Could not duplicate Balanced power plan: {0}" -f $dupOut)
            exit 0
        }
        $existingGuid = $m.Value
        & powercfg.exe /changename $existingGuid $planName 'Laptop balanced plan: responsive on AC, power-saving on battery.' | Out-Null
        Write-GulOSLog -Level OK -Component 'power' -Message ("Created power plan '{0}' ({1})." -f $planName, $existingGuid)
    } else {
        Write-GulOSLog -Level INFO -Component 'power' -Message ("Power plan '{0}' already exists ({1}). Re-applying settings." -f $planName, $existingGuid)
    }

    # USB Selective Suspend: OFF on AC (0), ON on DC/battery (1)
    & powercfg.exe /setacvalueindex $existingGuid 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 | Out-Null
    & powercfg.exe /setdcvalueindex $existingGuid 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 1 | Out-Null
    # PCIe ASPM: OFF on AC (0), Moderate Power Savings on DC/battery (1)
    & powercfg.exe /setacvalueindex $existingGuid 501a4d13-42af-4429-9fd1-a8218c268e20 ee12f906-d277-404b-b6da-e5fa1a576df5 0 | Out-Null
    & powercfg.exe /setdcvalueindex $existingGuid 501a4d13-42af-4429-9fd1-a8218c268e20 ee12f906-d277-404b-b6da-e5fa1a576df5 1 | Out-Null

    & powercfg.exe /setactive $existingGuid | Out-Null
    if (((& powercfg.exe /getactivescheme) -join ' ') -match $existingGuid) {
        Write-GulOSLog -Level OK -Component 'power' -Message ("Activated power plan '{0}' ({1}). Existing plans untouched." -f $planName, $existingGuid)
    } else {
        Write-GulOSLog -Level WARN -Component 'power' -Message ("Power plan '{0}' ({1}) could not be activated." -f $planName, $existingGuid)
    }

    # Modern Standby (S0ix) Power Mode Overlay support (AC responsive, DC Better Battery)
    if (Test-ModernStandbyAvailable -PowercfgOutput (& powercfg.exe /a)) {
        $pmKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes'
        if (Test-Path -LiteralPath $pmKey) {
            New-ItemProperty -LiteralPath $pmKey -Name 'ActiveOverlayAcPowerScheme' -PropertyType String -Value 'ded574b5-45a0-4f42-8737-46345c09c238' -Force -ErrorAction SilentlyContinue | Out-Null
            New-ItemProperty -LiteralPath $pmKey -Name 'ActiveOverlayDcPowerScheme' -PropertyType String -Value '961cc777-2547-4f9d-8174-7d86181b8a7a' -Force -ErrorAction SilentlyContinue | Out-Null
            Write-GulOSLog -Level INFO -Component 'power' -Message 'Modern Standby (S0ix) detected: set AC Best Performance / DC Better Battery overlays.'
        }
    }
}

exit 0
