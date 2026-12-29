# GulOS Lite Toolkit - Value-level registry backup & restore
# Every registry value written by the playbook or a Toolkit toggle MUST be listed below.

$script:GulOSRegistryTargets = @{
    Registry   = @{
        # 01 Telemetry
        'HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection' = @('AllowTelemetry', 'DoNotShowFeedbackNotifications', 'DisableOneSettingsDownloads', 'AllowDeviceNameInTelemetry', 'AllowCommercialDataPipeline')
        'HKLM\SOFTWARE\Policies\Microsoft\SQMClient\Windows' = @('CEIPEnable')
        'HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat' = @('AITEnable', 'DisableInventory', 'DisableUAR')
        'HKLM\SOFTWARE\Microsoft\Windows\Windows Error Reporting' = @('DontSendAdditionalData')
        'HKCU\Software\Microsoft\Siuf\Rules' = @('NumberOfSIUFInPeriod', 'PeriodInNanoSeconds')
        'HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent' = @('DisableWindowsConsumerFeatures', 'DisableSoftLanding', 'DisableTailoredExperiencesWithDiagnosticData')
        'HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' = @(
            'ContentDeliveryAllowed', 'SilentInstalledAppsEnabled', 'SystemPaneSuggestionsEnabled', 'SoftLandingEnabled',
            'OemPreInstalledAppsEnabled', 'PreInstalledAppsEnabled', 'PreInstalledAppsEverEnabled', 'RotatingLockScreenOverlayEnabled',
            'SubscribedContent-338387Enabled', 'SubscribedContent-338388Enabled', 'SubscribedContent-338389Enabled', 'SubscribedContent-338393Enabled',
            'SubscribedContent-353694Enabled', 'SubscribedContent-353696Enabled', 'SubscribedContent-353698Enabled'
        )
        'HKCU\Software\Microsoft\Windows\CurrentVersion\Privacy' = @('TailoredExperiencesWithDiagnosticDataEnabled')
        'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' = @(
            'Start_IrisRecommendations', 'Start_AccountNotifications', 'ShowSyncProviderNotifications', 'Start_TrackProgs', 'ShowCopilotButton',
            'IconsOnly', 'TaskbarAnimations', 'HideFileExt', 'TaskbarDa'
        )
        'HKCU\Software\Microsoft\Windows\CurrentVersion\Feeds' = @('ShellFeedsTaskbarViewMode')
        # 02 Privacy & network
        'HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' = @('EnableMulticast')
        'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Internet Settings\WinHttp' = @('DisableWpad')
        'HKLM\SOFTWARE\Microsoft\WcmSvc\wifinetworkmanager\config' = @('AutoConnectAllowedOEM')
        'HKLM\SOFTWARE\Microsoft\PolicyManager\default\WiFi\AllowWiFiHotSpotReporting' = @('value')
        'HKLM\SYSTEM\CurrentControlSet\Control\Remote Assistance' = @('fAllowToGetHelp')
        'HKLM\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo' = @('DisabledByGroupPolicy')
        'HKCU\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' = @('Enabled')
        'HKLM\SOFTWARE\Policies\Microsoft\Windows\System' = @('PublishUserActivities', 'UploadUserActivities', 'EnableActivityFeed')
        'HKCU\Software\Policies\Microsoft\Windows\Explorer' = @('DisableSearchBoxSuggestions')
        'HKCU\Software\Microsoft\Windows\CurrentVersion\Search' = @('BingSearchEnabled')
        'HKCU\Software\Microsoft\InputPersonalization' = @('RestrictImplicitInkCollection', 'RestrictImplicitTextCollection')
        'HKCU\Software\Microsoft\InputPersonalization\TrainedDataStore' = @('HarvestContacts')
        'HKCU\Software\Microsoft\Speech_OneCore\Settings\OnlineSpeechPrivacy' = @('HasAccepted')
        # 03 Security & Windows Update
        'HKLM\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters' = @('SMB1')
        'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer' = @('NoDriveTypeAutoRun')
        'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' = @('ExcludeWUDriversInQualityUpdate')
        'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching' = @('SearchOrderConfig')
        'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Device Metadata' = @('PreventDeviceMetadataFromNetwork')
        'HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization' = @('DODownloadMode')
        # 04 AI, widgets, Edge, OneDrive
        'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' = @('TurnOffWindowsCopilot')
        'HKCU\Software\Policies\Microsoft\Windows\WindowsCopilot' = @('TurnOffWindowsCopilot')
        'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' = @('DisableAIDataAnalysis', 'AllowRecallEnablement')
        'HKLM\SOFTWARE\Policies\Microsoft\Dsh' = @('AllowNewsAndInterests')
        'HKLM\SOFTWARE\Policies\Microsoft\Edge' = @(
            'DiagnosticData', 'PersonalizationReportingEnabled', 'HubsSidebarEnabled', 'ShoppingAssistantEnabled', 'StartupBoostEnabled',
            'BackgroundModeEnabled', 'EdgeCollectionsEnabled', 'NewTabPageHideDefaultTopSites', 'ShowRecommendationsEnabled',
            'SpotlightExperiencesAndRecommendationsEnabled', 'HideFirstRunExperience'
        )
        'HKCU\Software\Microsoft\Windows\CurrentVersion\Run' = @('OneDrive')
        # 05 Performance, power & visuals
        'HKCU\System\GameConfigStore' = @('GameDVR_Enabled')
        'HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR' = @('AllowGameDVR')
        'HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR' = @('AppCaptureEnabled')
        'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' = @('SystemResponsiveness')
        'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Power' = @('HiberbootEnabled')
        'HKLM\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes' = @('ActiveOverlayAcPowerScheme', 'ActiveOverlayDcPowerScheme')
        'HKLM\SOFTWARE\Microsoft\Windows\Dwm' = @('OverlayTestMode')
        'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects' = @('VisualFXSetting')
        'HKCU\Control Panel\Desktop' = @('FontSmoothing', 'MenuShowDelay')
        'HKCU\Control Panel\Desktop\WindowMetrics' = @('MinAnimate')
        # 07 Explorer
        'HKCU\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32' = @('')
    }
    Appearance = @{
        'HKCU\Control Panel\Desktop' = @('WallPaper', 'WallpaperStyle', 'TileWallpaper')
        'HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' = @('AppsUseLightTheme', 'SystemUsesLightTheme', 'EnableTransparency')
        'HKCU\Software\Microsoft\Windows\DWM' = @('AccentColor', 'ColorizationColor', 'ColorizationAfterglow', 'ColorPrevalence')
        'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent' = @('AccentColorMenu', 'StartColorMenu', 'AccentPalette')
        'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP' = @('LockScreenImagePath', 'LockScreenImageUrl', 'LockScreenImageStatus')
        'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings' = @('TaskbarEndTask')
        'HKCU\Software\Microsoft\Windows\CurrentVersion\Search' = @('SearchboxTaskbarMode')
    }
}

function Get-GulOSRegistryRoot {
    param([Parameter(Mandatory = $true)][ValidateSet('HKLM', 'HKU')][string]$Hive)
    if ($Hive -eq 'HKLM') { return [Microsoft.Win32.Registry]::LocalMachine }
    return [Microsoft.Win32.Registry]::Users
}

function Open-GulOSRegistryKey {
    param([Parameter(Mandatory = $true)][string]$Path, [switch]$Writable, [switch]$Create)
    $hive, $sub = $Path -split '\\', 2
    $root = Get-GulOSRegistryRoot -Hive $hive
    if ($Create) { return $root.CreateSubKey($sub) }
    return $root.OpenSubKey($sub, [bool]$Writable)
}

function Get-GulOSUserSids {
    return @((Get-GulOSRegistryRoot -Hive 'HKU').GetSubKeyNames() | Where-Object { $_ -match '^S-1-(5-21|12-1)(-\d+)+$' })
}

function Resolve-GulOSRegistryPath {
    param([Parameter(Mandatory = $true)][string]$Path)
    if ($Path -like 'HKCU\*') {
        foreach ($sid in (Get-GulOSUserSids)) { 'HKU\' + $sid + $Path.Substring(4) }
        return
    }
    return $Path
}

function Get-GulOSRegistryTargetGroup {
    param([string]$Path, [AllowEmptyString()][string]$Name)
    $generic = $Path -replace '^HKU\\S-1-[\d-]+\\', 'HKCU\'
    foreach ($group in $script:GulOSRegistryTargets.Keys) {
        foreach ($target in $script:GulOSRegistryTargets[$group].Keys) {
            if ($generic -ieq $target -and $script:GulOSRegistryTargets[$group][$target] -contains $Name) { return $group }
        }
    }
    return ''
}

function Get-GulOSRegistryValueState {
    param([Parameter(Mandatory = $true)][string]$Path, [AllowEmptyString()][string]$Name)
    $state = [PSCustomObject]@{ Path = $Path; Name = $Name; Existed = $false; Kind = ''; Data = $null; MissingRoot = '' }
    $key = Open-GulOSRegistryKey -Path $Path
    if ($null -eq $key) {
        $missing = $Path
        while ($true) {
            $parent = $missing.Substring(0, $missing.LastIndexOf('\'))
            if (-not $parent.Contains('\')) { break }
            $parentKey = Open-GulOSRegistryKey -Path $parent
            if ($null -ne $parentKey) { $parentKey.Close(); break }
            $missing = $parent
        }
        $state.MissingRoot = $missing
        return $state
    }
    try {
        if ($key.GetValueNames() -contains $Name) {
            $state.Existed = $true
            $state.Kind = [string]$key.GetValueKind($Name)
            $state.Data = $key.GetValue($Name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        }
    } finally { $key.Close() }
    return $state
}

function Get-GulOSRegistryState {
    foreach ($group in $script:GulOSRegistryTargets.Keys) {
        foreach ($target in $script:GulOSRegistryTargets[$group].Keys) {
            foreach ($path in @(Resolve-GulOSRegistryPath -Path $target)) {
                foreach ($name in $script:GulOSRegistryTargets[$group][$target]) {
                    Get-GulOSRegistryValueState -Path $path -Name $name
                }
            }
        }
    }
}

function Test-GulOSRegistryStateEqual {
    param($Left, $Right)
    if ([bool]$Left.Existed -ne [bool]$Right.Existed) { return $false }
    if (-not $Left.Existed) { return $true }
    if ($Left.Kind -ne $Right.Kind) { return $false }
    return ((@($Left.Data) -join "`n") -ceq (@($Right.Data) -join "`n"))
}

function Remove-GulOSEmptyKey {
    param([string]$Path, [string]$MissingRoot)
    if ([string]::IsNullOrWhiteSpace($MissingRoot)) { return }
    if ($Path -ne $MissingRoot -and -not $Path.StartsWith($MissingRoot + '\', [System.StringComparison]::OrdinalIgnoreCase)) { return }
    $current = $Path
    while ($current.Length -ge $MissingRoot.Length) {
        $at = $current.LastIndexOf('\')
        $key = Open-GulOSRegistryKey -Path $current
        if ($null -ne $key) {
            $isEmpty = ($key.SubKeyCount -eq 0 -and $key.ValueCount -eq 0)
            $key.Close()
            if (-not $isEmpty) { return }
            $parentKey = Open-GulOSRegistryKey -Path $current.Substring(0, $at) -Writable
            try { $parentKey.DeleteSubKey($current.Substring($at + 1), $false) } finally { $parentKey.Close() }
        }
        $current = $current.Substring(0, $at)
    }
}

function Restore-GulOSRegistryValue {
    param([Parameter(Mandatory = $true)]$State)
    $path = [string]$State.Path
    $name = [string]$State.Name
    if ([string]::IsNullOrEmpty((Get-GulOSRegistryTargetGroup -Path $path -Name $name))) {
        throw 'not a value managed by GulOS Lite, ignored'
    }
    if ($path -match '^HKU\\([^\\]+)' -and (Get-GulOSUserSids) -notcontains $Matches[1]) {
        throw 'this user profile is not loaded; sign in with that account and restore again'
    }
    $before = Get-GulOSRegistryValueState -Path $path -Name $name
    $changed = -not (Test-GulOSRegistryStateEqual $State $before)
    if ($changed) {
        if ($State.Existed) {
            $data = $null
            switch ($State.Kind) {
                'DWord'       { $data = [int]$State.Data }
                'QWord'       { $data = [long]$State.Data }
                'Binary'      { $data = [byte[]]@($State.Data) }
                'MultiString' { $data = [string[]]@($State.Data) }
                default       { $data = [string]$State.Data }
            }
            $key = Open-GulOSRegistryKey -Path $path -Create
            try { $key.SetValue($name, $data, [Microsoft.Win32.RegistryValueKind]$State.Kind) } finally { $key.Close() }
        } else {
            $key = Open-GulOSRegistryKey -Path $path -Writable
            try { $key.DeleteValue($name, $false) } finally { $key.Close() }
        }
        if (-not (Test-GulOSRegistryStateEqual $State (Get-GulOSRegistryValueState -Path $path -Name $name))) {
            throw 'the value did not keep its restored state'
        }
    }
    if (-not $State.Existed) {
        try {
            Remove-GulOSEmptyKey -Path $path -MissingRoot ([string]$State.MissingRoot)
        } catch {
            if ($path -like '*\InprocServer32') { throw }
            Write-Host ("  Left an empty key protected by Windows: {0}" -f $path) -ForegroundColor DarkGray
        }
    }
    return $changed
}
