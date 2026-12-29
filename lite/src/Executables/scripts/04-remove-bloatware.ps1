# GulOS Lite - 04 Exact-Name UWP Bloatware Removal (Win10 + Win11)
# Zero wildcards. Removes provisioned packages before user packages.
# Strictly protects Store, DesktopAppInstaller, Terminal, Calculator, Photos, Paint, ScreenSketch, WebView and drivers.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Core', 'Clipchamp', 'Teams', 'Outlook', 'PhoneLink', 'XboxApps', 'PowerAutomate', 'DevHome', 'QuickAssist')]
    [string]$Group
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

$packageLists = @{
    Core = @(
        # Shared & Win11
        'Microsoft.BingNews',
        'Microsoft.BingWeather',
        'Microsoft.BingSearch',
        'Microsoft.MicrosoftSolitaireCollection',
        'Microsoft.WindowsFeedbackHub',
        'Microsoft.GetHelp',
        'Microsoft.Getstarted',
        'Microsoft.MicrosoftOfficeHub',
        'Microsoft.ZuneMusic',
        'Microsoft.ZuneVideo',
        'Microsoft.WindowsMaps',
        'Microsoft.MicrosoftStickyNotes',
        'Microsoft.Todos',
        'Microsoft.People',
        'Microsoft.WindowsAlarms',
        'Microsoft.WindowsSoundRecorder',
        'MicrosoftWindows.CrossDevice',
        # Win10 legacy bloat
        'Microsoft.549981C3F5F10',
        'Microsoft.Microsoft3DViewer',
        'Microsoft.Print3D',
        'Microsoft.MixedReality.Portal',
        'Microsoft.SkypeApp',
        'Microsoft.Office.OneNote'
    )
    Clipchamp     = @('Clipchamp.Clipchamp')
    Teams         = @('MicrosoftTeams', 'MSTeams')
    Outlook       = @('Microsoft.OutlookForWindows', 'microsoft.windowscommunicationsapps')
    PhoneLink     = @('Microsoft.YourPhone')
    XboxApps      = @('Microsoft.GamingApp', 'Microsoft.XboxApp', 'Microsoft.Xbox.TCUI', 'Microsoft.XboxGameOverlay', 'Microsoft.XboxGamingOverlay', 'Microsoft.XboxSpeechToTextOverlay')
    PowerAutomate = @('Microsoft.PowerAutomateDesktop')
    DevHome       = @('Microsoft.Windows.DevHome')
    QuickAssist   = @('MicrosoftCorporationII.QuickAssist')
}

$targets = @($packageLists[$Group])
$provAll = @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue)
$userAll = @(Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue)

$removedProv = 0
$removedUser = 0

# Step 1: Provisioned packages first (prevents re-provisioning on new profiles)
foreach ($exactName in $targets) {
    $matches = @($provAll | Where-Object { $_.DisplayName -eq $exactName })
    foreach ($p in $matches) {
        try {
            Remove-AppxProvisionedPackage -Online -PackageName $p.PackageName -ErrorAction Stop | Out-Null
            $removedProv++
            Write-GulOSLog -Level OK -Component 'bloatware' -Message ("Removed provisioned package: {0}" -f $p.DisplayName)
        } catch {
            Write-GulOSLog -Level WARN -Component 'bloatware' -Message ("Could not remove provisioned package {0}: {1}" -f $p.DisplayName, $_.Exception.Message)
        }
    }
}

# Step 2: Installed user packages
foreach ($exactName in $targets) {
    $matches = @($userAll | Where-Object { $_.Name -eq $exactName })
    foreach ($u in $matches) {
        try {
            Remove-AppxPackage -Package $u.PackageFullName -AllUsers -ErrorAction Stop | Out-Null
            $removedUser++
            Write-GulOSLog -Level OK -Component 'bloatware' -Message ("Removed user package: {0}" -f $u.Name)
        } catch {
            Write-GulOSLog -Level WARN -Component 'bloatware' -Message ("Could not remove user package {0}: {1}" -f $u.Name, $_.Exception.Message)
        }
    }
}

Write-GulOSLog -Level INFO -Component 'bloatware' -Message ("Group '{0}' complete: provisioned={1}, user={2}" -f $Group, $removedProv, $removedUser)
exit 0
