# GulOS Playbook - 04 Targeted Appx Bloatware Removal
# Strict exact-match list only. Zero wildcards. Never removes Store, Winget,
# Terminal, Calculator, Photos, Paint, Snipping Tool, WebView2 or OEM drivers.

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Core', 'Clipchamp', 'Teams', 'Outlook', 'PhoneLink', 'Todos', 'XboxApps', 'PowerAutomate', 'DevHome', 'QuickAssist')]
    [string]$Mode
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-GulOSDirs

$packageLists = @{
    'Core' = @(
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
        'Microsoft.ZuneVideo'
    )
    'Clipchamp' = @('Clipchamp.Clipchamp')
    'Teams'     = @('MSTeams')
    'Outlook'   = @('Microsoft.OutlookForWindows')
    'PhoneLink'     = @('Microsoft.YourPhone', 'MicrosoftWindows.CrossDevice')
    'Todos'         = @('Microsoft.Todos')
    'PowerAutomate' = @('Microsoft.PowerAutomateDesktop')
    'DevHome'       = @('Microsoft.Windows.DevHome')
    'QuickAssist'   = @('MicrosoftCorporationII.QuickAssist')
    'XboxApps'  = @(
        'Microsoft.GamingApp',
        'Microsoft.XboxGamingOverlay',
        'Microsoft.XboxGameOverlay',
        'Microsoft.Xbox.TCUI'
    )
}

$targets = $packageLists[$Mode]
Write-GulOSLog -Component 'bloatware' -Message ("Removing Appx targets for mode: {0} ({1} exact entries)" -f $Mode, $targets.Count)

$useBulk = ($targets.Count -gt 3)
$allAppx = if ($useBulk) { Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue } else { $null }
$allProvisioned = Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue

$removedUserCount = 0
$removedProvCount = 0

foreach ($pkgName in $targets) {
    # Remove provisioned package FIRST so staging cleanup does not emit missing-path warnings
    $matchedProv = @($allProvisioned | Where-Object { $_.DisplayName -eq $pkgName })
    if ($matchedProv.Count -gt 0) {
        foreach ($prov in $matchedProv) {
            try {
                Remove-AppxProvisionedPackage -Online -PackageName $prov.PackageName -ErrorAction Stop | Out-Null
                Write-GulOSLog -Level OK -Component 'bloatware' -Message ("Removed provisioned Appx: {0}" -f $prov.PackageName)
                $removedProvCount++
            } catch {
                Write-GulOSLog -Level WARN -Component 'bloatware' -Message ("Could not remove provisioned Appx {0}: {1}" -f $prov.PackageName, $_.Exception.Message)
            }
        }
    }

    $matchedUser = if ($useBulk) {
        @($allAppx | Where-Object { $_.Name -eq $pkgName })
    } else {
        @(Get-AppxPackage -AllUsers -Name $pkgName -ErrorAction SilentlyContinue)
    }
    if ($matchedUser.Count -gt 0) {
        foreach ($pkg in $matchedUser) {
            try {
                Remove-AppxPackage -Package $pkg.PackageFullName -AllUsers -ErrorAction Stop
                Write-GulOSLog -Level OK -Component 'bloatware' -Message ("Removed Appx: {0}" -f $pkg.PackageFullName)
                $removedUserCount++
            } catch {
                Write-GulOSLog -Level WARN -Component 'bloatware' -Message ("Could not remove Appx {0}: {1}" -f $pkg.PackageFullName, $_.Exception.Message)
            }
        }
    }
}

Write-GulOSLog -Level OK -Component 'bloatware' -Message ("Mode {0} complete (user removed: {1}, provisioned removed: {2})." -f $Mode, $removedUserCount, $removedProvCount)
exit 0
