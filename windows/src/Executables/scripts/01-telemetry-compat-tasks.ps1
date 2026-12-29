# GulOS Playbook - 01 Disable legacy Application Experience telemetry tasks if present
# Windows 11 26H2 (Build 26300) removes or protects some legacy AppCompat tasks.

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-GulOSDirs
$taskPath = '\Microsoft\Windows\Application Experience\'
$taskNames = @(
    'Microsoft Compatibility Appraiser',
    'ProgramDataUpdater'
)

foreach ($tn in $taskNames) {
    $t = Get-ScheduledTask -TaskPath $taskPath -TaskName $tn -ErrorAction SilentlyContinue
    if ($null -eq $t) {
        Write-GulOSLog -Level INFO -Component 'telemetry' -Message ("Task not present on this build (skipped): {0}{1}" -f $taskPath, $tn)
        continue
    }
    if ($t.State -eq 'Disabled') {
        Write-GulOSLog -Level INFO -Component 'telemetry' -Message ("Task already disabled: {0}{1}" -f $taskPath, $tn)
        continue
    }
    try {
        Disable-ScheduledTask -TaskPath $taskPath -TaskName $tn -ErrorAction Stop | Out-Null
        Write-GulOSLog -Level OK -Component 'telemetry' -Message ("Disabled scheduled task: {0}{1}" -f $taskPath, $tn)
    } catch {
        Write-GulOSLog -Level WARN -Component 'telemetry' -Message ("Could not disable task {0}{1}: {2}" -f $taskPath, $tn, $_.Exception.Message)
    }
}

exit 0
