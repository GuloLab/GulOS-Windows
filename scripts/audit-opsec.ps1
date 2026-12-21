# GulOS OSINT - Proxy wrapper for offline Check-OpsecLeaks.ps1

param(
    [string]$OutputPath = '',
    [string]$CompareWith = '',
    [switch]$OnlineCheck,
    [switch]$Quiet,
    [switch]$NoPrompt
)

$repoRoot = Split-Path -Path (Split-Path -Path $MyInvocation.MyCommand.Path -Parent) -Parent
$script = Join-Path $repoRoot 'src\Executables\GulOS-OSINT-Toolkit\Check-OpsecLeaks.ps1'
& $script @PSBoundParameters
exit $LASTEXITCODE
