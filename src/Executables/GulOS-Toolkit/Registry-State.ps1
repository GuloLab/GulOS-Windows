# GulOS Toolkit - Value-level registry backup & restore
# Dot-sourced by scripts\00-preflight-backup.ps1 (save) and Restore-Baseline.ps1 (restore).
#
# Every registry value written by the playbook or a Toolkit toggle MUST be listed below:
# it is the only thing that makes the change reversible (enforced by tests\Run-Tests.ps1).
# HKCU entries are saved for every loaded user hive. '*' matches one existing subkey level.
# Values marked 'legacy' are no longer written: they stay listed so installs made by v0.2.0 can be reverted.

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
            'IconsOnly', 'TaskbarAnimations', 'HideFileExt', 'Hidden', 'ShowTaskViewButton', 'TaskbarDa'
        )
        # 02 Privacy & network
        'HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' = @('EnableMulticast')
        'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Internet Settings\WinHttp' = @('DisableWpad')
        'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Internet Settings\Wpad' = @('WpadOverride') # legacy
        'HKLM\SOFTWARE\Microsoft\WcmSvc\wifinetworkmanager\config' = @('AutoConnectAllowedOEM')
        'HKLM\SOFTWARE\Microsoft\PolicyManager\default\WiFi\AllowWiFiHotSpotReporting' = @('value')
        'HKLM\SYSTEM\CurrentControlSet\Control\Remote Assistance' = @('fAllowToGetHelp')
        'HKLM\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}\*' = @('MacRandomizationEnabled')
        'HKLM\SOFTWARE\Microsoft\WlanSvc\Interfaces\*\RandomMacState' = @('RandomMacState')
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
        'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard' = @('EnableVirtualizationBasedSecurity')
        'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' = @('Enabled')
        'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' = @('ExcludeWUDriversInQualityUpdate')
        'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' = @('NoAutoRebootWithLoggedOnUsers') # legacy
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
        'HKCU\Software\Microsoft\GameBar' = @('AllowAutoGameMode', 'AutoGameModeEnabled')
        'HKCU\System\GameConfigStore' = @('GameDVR_Enabled')
        'HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR' = @('AllowGameDVR')
        'HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR' = @('AppCaptureEnabled')
        'HKCU\Software\Microsoft\DirectX\UserGpuPreferences' = @('DirectXUserGlobalSettings')
        'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' = @('SystemResponsiveness')
        'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' = @('Scheduling Category', 'GPU Priority', 'Priority', 'SFIO Priority') # legacy: all but the first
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
        'HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' = @('AppsUseLightTheme', 'SystemUsesLightTheme')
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
    # Loaded profiles of real users: local / AD (S-1-5-21) and Entra ID (S-1-12-1), without *_Classes hives
    return @((Get-GulOSRegistryRoot -Hive 'HKU').GetSubKeyNames() | Where-Object { $_ -match '^S-1-(5-21|12-1)(-\d+)+$' })
}

function Resolve-GulOSRegistryPath {
    # Expands a target path to real HKLM\... / HKU\<sid>\... paths
    param([Parameter(Mandatory = $true)][string]$Path)
    if ($Path -like 'HKCU\*') {
        foreach ($sid in (Get-GulOSUserSids)) { 'HKU\' + $sid + $Path.Substring(4) }
        return
    }
    if (-not $Path.Contains('\*')) { return $Path }
    $at = $Path.IndexOf('\*')
    $parent = $Path.Substring(0, $at)
    $key = Open-GulOSRegistryKey -Path $parent
    if ($null -eq $key) { return }
    try { $names = $key.GetSubKeyNames() } finally { $key.Close() }
    foreach ($name in $names) {
        # Class\{guid}\Properties is a protected system key, never a network adapter
        if ($name -ne 'Properties') { $parent + '\' + $name + $Path.Substring($at + 2) }
    }
}

function Get-GulOSRegistryTargetGroup {
    # Returns 'Registry' / 'Appearance' for a value GulOS manages, otherwise an empty string
    param([string]$Path, [AllowEmptyString()][string]$Name)
    $generic = $Path -replace '^HKU\\S-1-[\d-]+\\', 'HKCU\'
    foreach ($group in $script:GulOSRegistryTargets.Keys) {
        foreach ($target in $script:GulOSRegistryTargets[$group].Keys) {
            $pattern = '^' + [regex]::Escape($target).Replace('\*', '[^\\]+') + '$'
            if ($generic -match $pattern -and $script:GulOSRegistryTargets[$group][$target] -contains $Name) { return $group }
        }
    }
    return ''
}

function Get-GulOSRegistryValueState {
    param([Parameter(Mandatory = $true)][string]$Path, [AllowEmptyString()][string]$Name)
    $state = [PSCustomObject]@{ Path = $Path; Name = $Name; Existed = $false; Kind = ''; Data = $null; MissingRoot = '' }
    $key = Open-GulOSRegistryKey -Path $Path
    if ($null -eq $key) {
        # Remember the topmost missing key, so that restore can remove what GulOS creates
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
    # Current state of every managed value, ready for registry-values.json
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
    # Deletes empty keys from $Path up to $MissingRoot, the topmost key that did not exist before GulOS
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
    # Returns $true when something changed, $false when already in the saved state. Throws on failure.
    param([Parameter(Mandatory = $true)]$State)
    $path = [string]$State.Path
    $name = [string]$State.Name
    if ([string]::IsNullOrEmpty((Get-GulOSRegistryTargetGroup -Path $path -Name $name))) {
        throw 'not a value managed by GulOS, ignored'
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
            # Windows (UCPD driver) protects a few keys from deletion. An empty key has no effect, except
            # InprocServer32: its mere presence keeps the classic context menu.
            if ($path -like '*\InprocServer32') { throw }
            Write-Host ("  Left an empty key protected by Windows: {0}" -f $path) -ForegroundColor DarkGray
        }
    }
    return $changed
}

function ConvertFrom-RegExport {
    # Parses a reg.exe export to @{ 'HKLM\Key' = @{ Name = @{ Kind; Data } } } (baselines made by v0.2.0 and earlier)
    param([Parameter(Mandatory = $true)][string]$File)
    $sections = @{}
    $section = $null
    $text = ((Get-Content -LiteralPath $File -ErrorAction Stop) -join "`n") -replace '\\\n\s*', ''
    foreach ($line in ($text -split "`n")) {
        if ($line -match '^\[(.+)\]$') {
            $section = $Matches[1] -replace '^HKEY_LOCAL_MACHINE', 'HKLM' -replace '^HKEY_USERS', 'HKU'
            $sections[$section] = @{}
            continue
        }
        if ($null -eq $section -or $line -notmatch '^(?:@|"((?:[^"\\]|\\.)*)")=(.+)$') { continue }
        $name = ([string]$Matches[1]) -replace '\\(.)', '$1'
        $raw = $Matches[2]
        if ($raw -match '^dword:([0-9a-fA-F]{8})$') {
            $sections[$section][$name] = @{ Kind = 'DWord'; Data = [Convert]::ToInt32($Matches[1], 16) }
        } elseif ($raw -match '^"(.*)"$') {
            $sections[$section][$name] = @{ Kind = 'String'; Data = ($Matches[1] -replace '\\(.)', '$1') }
        } elseif ($raw -match '^hex(?:\(([0-9a-fA-F]+)\))?:(.*)$') {
            $type = [string]$Matches[1]
            [byte[]]$bytes = @($Matches[2] -split ',' | Where-Object { $_.Trim() } | ForEach-Object { [Convert]::ToByte($_.Trim(), 16) })
            switch ($type) {
                ''      { $sections[$section][$name] = @{ Kind = 'Binary'; Data = $bytes } }
                '2'     { $sections[$section][$name] = @{ Kind = 'ExpandString'; Data = [Text.Encoding]::Unicode.GetString($bytes).TrimEnd([char]0) } }
                '7'     { $sections[$section][$name] = @{ Kind = 'MultiString'; Data = @([Text.Encoding]::Unicode.GetString($bytes).TrimEnd([char]0) -split [char]0) } }
                'b'     { $sections[$section][$name] = @{ Kind = 'QWord'; Data = [BitConverter]::ToInt64($bytes, 0) } }
                default { $sections[$section][$name] = @{ Kind = 'Unsupported'; Data = $null } }
            }
        }
    }
    return $sections
}
