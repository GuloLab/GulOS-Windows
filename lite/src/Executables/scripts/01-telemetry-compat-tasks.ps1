# GulOS Lite - 01 Telemetry & Compatibility Scheduled Tasks
# Handles Win10 22H2 and Win11 22H2-26H2 cleanly (skips absent tasks like 26H2 legacy AppCompat tasks).

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

$disabledCount = 0
$skippedCount = 0

foreach ($fullPath in $script:GulOSTargetTasks) {
    $lastSlash = $fullPath.LastIndexOf('\')
    $tPath = $fullPath.Substring(0, $lastSlash + 1)
    $tName = $fullPath.Substring($lastSlash + 1)
    try {
        $task = Get-ScheduledTask -TaskPath $tPath -TaskName $tName -ErrorAction SilentlyContinue
        if ($null -eq $task) {
            $skippedCount++
            continue
        }
        if ($task.State -eq 'Disabled') {
            $skippedCount++
            continue
        }
        Disable-ScheduledTask -TaskPath $tPath -TaskName $tName -ErrorAction Stop | Out-Null
        $disabledCount++
        Write-GulOSLog -Level OK -Component 'telemetry' -Message ("Disabled task: {0}" -f $fullPath)
    } catch {
        Write-GulOSLog -Level WARN -Component 'telemetry' -Message ("Could not disable task {0}: {1}" -f $fullPath, $_.Exception.Message)
    }
}

Write-GulOSLog -Level INFO -Component 'telemetry' -Message ("Telemetry task pass complete: disabled={0}, absent_or_already_disabled={1}" -f $disabledCount, $skippedCount)
exit 0
