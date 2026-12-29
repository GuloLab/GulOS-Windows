# GulOS Playbook - Proxy wrapper for read-only Audit-System.ps1

param(
    [string]$OutputPath = '',
    [string]$CompareWith = '',
    [switch]$Quiet,
    [switch]$NoPrompt
)

$scriptsDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
$repoRoot = Split-Path -Path $scriptsDir -Parent
$auditScript = Join-Path $repoRoot 'src\Executables\GulOS-Toolkit\Audit-System.ps1'

if (-not (Test-Path -LiteralPath $auditScript)) {
    throw ("Audit script not found: {0}" -f $auditScript)
}

& $auditScript @PSBoundParameters
exit $LASTEXITCODE
