# GulOS Lite - Wrapper for read-only System Audit

param(
    [string]$OutputPath = '',
    [switch]$Quiet,
    [switch]$NoPrompt
)

$repoRoot = Split-Path -Path $PSScriptRoot -Parent
$audit = Join-Path $repoRoot 'src\Executables\GulOS-Lite-Toolkit\Audit-System.ps1'
& $audit -OutputPath $OutputPath -Quiet:$Quiet -NoPrompt:$NoPrompt
exit $LASTEXITCODE
