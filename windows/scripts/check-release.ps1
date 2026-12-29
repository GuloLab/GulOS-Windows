# GulOS Playbook - Stops a release whose tag, playbook version and changelog disagree
# Used by .github\workflows\release.yml. Can be run locally before tagging.
# Writes nothing on this PC, except the changelog section of the version when -NotesPath is given.

param(
    [Parameter(Mandatory = $true)][string]$Tag,
    [string]$NotesPath = ''
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Path $PSScriptRoot -Parent
$version = ([xml](Get-Content -LiteralPath (Join-Path $repoRoot 'src\playbook.conf.template') -Raw -Encoding UTF8)).Playbook.Version

if ($Tag -cne "v$version") {
    Write-Host ("Tag '{0}' does not match <Version>{1}</Version> in src\playbook.conf.template (expected tag: v{1})." -f $Tag, $version) -ForegroundColor Red
    exit 1
}
$changelog = Get-Content -LiteralPath (Join-Path $repoRoot 'CHANGELOG.md') -Raw -Encoding UTF8
$section = [regex]::Match($changelog, '(?ms)^## \[' + [regex]::Escape($version) + '\] - \d{4}-\d{2}-\d{2}[ \t]*\r?\n(.*?)(?=^## |\z)').Groups[1].Value.Trim()
if (-not $section) {
    Write-Host ("CHANGELOG.md has no dated section '## [{0}] - YYYY-MM-DD', or it is empty." -f $version) -ForegroundColor Red
    exit 1
}
if ($NotesPath) { [System.IO.File]::WriteAllText($NotesPath, $section + "`n", (New-Object System.Text.UTF8Encoding($false))) }
if ($env:GITHUB_OUTPUT) { "version=$version" | Out-File -FilePath $env:GITHUB_OUTPUT -Append -Encoding ASCII }
Write-Host ("Release {0} is consistent." -f $Tag) -ForegroundColor Green
exit 0
