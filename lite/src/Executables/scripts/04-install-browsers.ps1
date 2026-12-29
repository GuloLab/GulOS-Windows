# GulOS Lite - 04 Install Optional Alternative Browsers
# Uses winget with --source winget and handles Windows 10 missing winget gracefully.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Firefox', 'Brave', 'LibreWolf')]
    [string]$Browser
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Repair-CurrentUserEnvironment

$catalog = @{
    Firefox   = @{ Id = 'Mozilla.Firefox';         Name = 'Mozilla Firefox' }
    Brave     = @{ Id = 'Brave.Brave';             Name = 'Brave Browser' }
    LibreWolf = @{ Id = 'LibreWolf.LibreWolf';     Name = 'LibreWolf' }
}

$wingetExe = Find-WingetExe
if ([string]::IsNullOrWhiteSpace($wingetExe)) {
    Write-GulOSLog -Level WARN -Component 'browsers' -Message ("winget.exe not available (common on fresh Win10 22H2); skipping {0}." -f $Browser)
    exit 0
}

$item = $catalog[$Browser]
$null = Invoke-WingetInstallPackage -WingetPath $wingetExe -PackageId $item.Id -DisplayName $item.Name -Component 'browsers'
exit 0
