# GulOS Lite - 05 Configure Safe Power Profile
# S0ix (Modern Standby) and S3 aware; never breaks laptop sleep.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Lite', 'High')]
    [string]$Profile
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

$balancedGuid = '381b4222-f694-41f0-9685-ff5bb260df2e'
$highGuid = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
$betterPerfOverlay = '00000000-0000-0000-0000-000000000000'
$bestPerfOverlay = 'ded574b5-45a0-4f42-8737-46345c09c238'

$powercfgOut = @(& powercfg.exe /a 2>&1)
$isS0 = Test-ModernStandbyAvailable -PowercfgOutput $powercfgOut

if ($Profile -eq 'Lite') {
    & powercfg.exe /setactive $balancedGuid 2>&1 | Out-Null
    $overlayKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes'
    if (Test-Path -LiteralPath $overlayKey) {
        New-ItemProperty -LiteralPath $overlayKey -Name 'ActiveOverlayAcPowerScheme' -PropertyType String -Value $betterPerfOverlay -Force -ErrorAction SilentlyContinue | Out-Null
        New-ItemProperty -LiteralPath $overlayKey -Name 'ActiveOverlayDcPowerScheme' -PropertyType String -Value $betterPerfOverlay -Force -ErrorAction SilentlyContinue | Out-Null
    }
    Write-GulOSLog -Level OK -Component 'power' -Message ("Applied Balanced-Lite profile (ModernStandby={0})." -f $isS0)
} else {
    if ($isS0) {
        & powercfg.exe /setactive $balancedGuid 2>&1 | Out-Null
        $overlayKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes'
        if (Test-Path -LiteralPath $overlayKey) {
            New-ItemProperty -LiteralPath $overlayKey -Name 'ActiveOverlayAcPowerScheme' -PropertyType String -Value $bestPerfOverlay -Force -ErrorAction SilentlyContinue | Out-Null
        }
        Write-GulOSLog -Level OK -Component 'power' -Message 'Modern Standby detected: applied Balanced + Best Performance AC overlay.'
    } else {
        & powercfg.exe /setactive $highGuid 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0) {
            & powercfg.exe /setactive $balancedGuid 2>&1 | Out-Null
            Write-GulOSLog -Level INFO -Component 'power' -Message 'High Performance scheme unavailable; kept Balanced.'
        } else {
            Write-GulOSLog -Level OK -Component 'power' -Message 'Applied High Performance-Lite profile.'
        }
    }
}
exit 0
