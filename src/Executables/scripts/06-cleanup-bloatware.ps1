# GulOS OSINT - 06 Strict Exact-Match Bloatware Cleanup & OneDrive Manager
# Zero wildcards. Never removes Store, Winget, Terminal, Calculator, Photos, Paint, WebView2 or OEM drivers.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('CoreBloatware', 'OneDriveNoAutostart', 'OneDriveRemove', 'FastStartupOff', 'Clipchamp', 'Teams', 'Outlook', 'PhoneLink')]
    [string]$Mode
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-OsintDirs

if ($Mode -eq 'FastStartupOff') {
    $pk = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power'
    if (-not (Test-Path -LiteralPath $pk)) { New-Item -Path $pk -Force | Out-Null }
    New-ItemProperty -LiteralPath $pk -Name 'HiberbootEnabled' -PropertyType DWord -Value 0 -Force | Out-Null
    Write-OsintLog -Level OK -Component 'power' -Message 'Fast Startup disabled (HiberbootEnabled=0).'
    exit 0
}

function Remove-ExactAppxList {
    param([string[]]$Names)
    $allProv = Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue
    $allAppx = Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue
    foreach ($name in $Names) {
        # Remove provisioned package FIRST to avoid staging-path warnings
        foreach ($prov in @($allProv | Where-Object { $_.DisplayName -eq $name })) {
            Remove-AppxProvisionedPackage -Online -PackageName $prov.PackageName -ErrorAction SilentlyContinue | Out-Null
            Write-OsintLog -Level OK -Component 'bloatware' -Message ("Removed provisioned: {0}" -f $prov.PackageName)
        }
        foreach ($pkg in @($allAppx | Where-Object { $_.Name -eq $name })) {
            Remove-AppxPackage -Package $pkg.PackageFullName -AllUsers -ErrorAction SilentlyContinue
            Write-OsintLog -Level OK -Component 'bloatware' -Message ("Removed Appx: {0}" -f $pkg.PackageFullName)
        }
    }
}

if ($Mode -eq 'CoreBloatware') {
    $targets = @(
        'Microsoft.BingNews',
        'Microsoft.BingWeather',
        'Microsoft.BingFinance',
        'Microsoft.BingSports',
        'Microsoft.BingSearch',
        'Microsoft.MicrosoftSolitaireCollection',
        'Microsoft.WindowsFeedbackHub',
        'Microsoft.GetHelp',
        'Microsoft.Getstarted',
        'Microsoft.MicrosoftOfficeHub',
        'Microsoft.Copilot',
        'Microsoft.ZuneMusic',
        'Microsoft.ZuneVideo',
        'MicrosoftCorporationII.QuickAssist',
        'Microsoft.PowerAutomateDesktop',
        'Microsoft.Windows.DevHome',
        'MicrosoftWindows.CrossDevice'
    )
    Remove-ExactAppxList -Names $targets
    exit 0
}

if ($Mode -eq 'Clipchamp') { Remove-ExactAppxList -Names @('Clipchamp.Clipchamp'); exit 0 }
if ($Mode -eq 'Teams')     { Remove-ExactAppxList -Names @('MSTeams'); exit 0 }
if ($Mode -eq 'Outlook')   { Remove-ExactAppxList -Names @('Microsoft.OutlookForWindows'); exit 0 }
if ($Mode -eq 'PhoneLink') { Remove-ExactAppxList -Names @('Microsoft.YourPhone', 'MicrosoftWindows.CrossDevice'); exit 0 }

if ($Mode -eq 'OneDriveNoAutostart') {
    $sid = Get-InteractiveUserSid
    if (-not [string]::IsNullOrWhiteSpace($sid)) {
        $runKey = "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\CurrentVersion\Run"
        if (Test-Path -LiteralPath $runKey) {
            Remove-ItemProperty -LiteralPath $runKey -Name 'OneDrive' -ErrorAction SilentlyContinue
            Write-OsintLog -Level OK -Component 'onedrive' -Message 'Disabled OneDrive autostart.'
        }
    }
    exit 0
}

if ($Mode -eq 'OneDriveRemove') {
    $procs = Get-Process -Name 'OneDrive' -ErrorAction SilentlyContinue
    if ($null -ne $procs) {
        Stop-Process -Name 'OneDrive' -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
    }
    foreach ($c in @("$env:SystemRoot\SysWOW64\OneDriveSetup.exe", "$env:SystemRoot\System32\OneDriveSetup.exe")) {
        if (Test-Path -LiteralPath $c) {
            $p = Start-Process -FilePath $c -ArgumentList '/uninstall' -Wait -PassThru -WindowStyle Hidden
            Write-OsintLog -Level OK -Component 'onedrive' -Message ("OneDriveSetup /uninstall exit {0}. Personal files preserved." -f $p.ExitCode)
            break
        }
    }
    exit 0
}

exit 0
