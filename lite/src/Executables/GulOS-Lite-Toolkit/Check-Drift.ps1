# GulOS Lite Toolkit - Win10/11-aware Drift Checker

param(
    [switch]$CheckOnly,
    [switch]$Quiet,
    [switch]$NoPrompt
)

$ErrorActionPreference = 'Continue'
. (Join-Path (Split-Path -Path $MyInvocation.MyCommand.Path -Parent) 'Toolkit-Common.ps1')

$build = Get-LiteBuildNumber
$checks = @(
    @{ Name = 'AllowTelemetry';      Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Value = 'AllowTelemetry'; Expected = 0 },
    @{ Name = 'CEIPEnable';          Path = 'HKLM:\SOFTWARE\Policies\Microsoft\SQMClient\Windows';      Value = 'CEIPEnable';     Expected = 0 },
    @{ Name = 'ConsumerFeatures';    Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent';   Value = 'DisableWindowsConsumerFeatures'; Expected = 1 },
    @{ Name = 'TurnOffCopilot';      Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'; Value = 'TurnOffWindowsCopilot'; Expected = 1 },
    @{ Name = 'DODownloadMode';      Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization'; Value = 'DODownloadMode'; Expected = 0 },
    @{ Name = 'SMB1';                Path = 'HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters'; Value = 'SMB1'; Expected = 0 }
)

if ($build -ge 22000) {
    $checks += @{ Name = 'TaskbarDa'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Value = 'TaskbarDa'; Expected = 0 }
} else {
    $checks += @{ Name = 'ShellFeedsTaskbarViewMode'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Feeds'; Value = 'ShellFeedsTaskbarViewMode'; Expected = 2 }
}

# Only report SearchOrderConfig as drift if user opted into excluding WU drivers
$wuExcl = (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -Name 'ExcludeWUDriversInQualityUpdate' -ErrorAction SilentlyContinue).ExcludeWUDriversInQualityUpdate
if ($wuExcl -eq 1) {
    $checks += @{ Name = 'SearchOrderConfig'; Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching'; Value = 'SearchOrderConfig'; Expected = 0 }
}

$drifts = @()
foreach ($c in $checks) {
    $actual = $null
    if (Test-Path -LiteralPath $c.Path) {
        $actual = (Get-ItemProperty -LiteralPath $c.Path -Name $c.Value -ErrorAction SilentlyContinue).($c.Value)
    }
    if ($null -eq $actual -or [int]$actual -ne [int]$c.Expected) {
        $drifts += ("{0} (expected={1}, actual={2})" -f $c.Name, $c.Expected, $(if ($null -eq $actual) { 'unset' } else { $actual }))
    }
}

if (-not $Quiet) {
    if ($drifts.Count -eq 0) {
        Write-Host ("All {0} checked settings match GulOS Lite expectations (Build {1})." -f $checks.Count, $build) -ForegroundColor Green
    } else {
        Write-Host ("Detected {0} drift(s) on Build {1}:" -f $drifts.Count, $build) -ForegroundColor Yellow
        foreach ($d in $drifts) { Write-Host ("  - {0}" -f $d) }
    }
}
exit 0
