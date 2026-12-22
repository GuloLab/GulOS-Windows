# GulOS Playbook - Stops a release whose tag, playbook version and changelog disagree
# Used by .github\workflows\release.yml. Can be run locally before tagging; writes nothing on this PC.

param([Parameter(Mandatory = $true)][string]$Tag)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Path $PSScriptRoot -Parent
$version = ([xml](Get-Content -LiteralPath (Join-Path $repoRoot 'src\playbook.conf.template') -Raw -Encoding UTF8)).Playbook.Version

if ($Tag -cne "v$version") {
    Write-Host ("Tag '{0}' does not match <Version>{1}</Version> in src\playbook.conf.template (expected tag: v{1})." -f $Tag, $version) -ForegroundColor Red
    exit 1
}
$changelog = Get-Content -LiteralPath (Join-Path $repoRoot 'CHANGELOG.md') -Raw -Encoding UTF8
if ($changelog -notmatch ('(?m)^## \[' + [regex]::Escape($version) + '\] - \d{4}-\d{2}-\d{2}\s*$')) {
    Write-Host ("CHANGELOG.md has no dated section '## [{0}] - YYYY-MM-DD'." -f $version) -ForegroundColor Red
    exit 1
}
if ($env:GITHUB_OUTPUT) { "version=$version" | Out-File -FilePath $env:GITHUB_OUTPUT -Append -Encoding ASCII }
Write-Host ("Release {0} is consistent." -f $Tag) -ForegroundColor Green
exit 0
