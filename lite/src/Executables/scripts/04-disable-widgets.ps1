# GulOS Lite - 04 Disable Widgets / News and Interests
# Compatible with Windows 10 (ShellFeedsTaskbarViewMode=2) and Windows 11 (TaskbarDa=0).
# Never touches UCPD.sys.

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

$build = Get-WindowsBuildNumber
$sid = Get-InteractiveUserSid

# Machine policy (best effort; UCPD may protect this key on some builds)
try {
    $dshKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh'
    if (-not (Test-Path -LiteralPath $dshKey)) {
        New-Item -Path $dshKey -Force -ErrorAction Stop | Out-Null
    }
    New-ItemProperty -LiteralPath $dshKey -Name 'AllowNewsAndInterests' -PropertyType DWord -Value 0 -Force -ErrorAction Stop | Out-Null
    Write-GulOSLog -Level OK -Component 'widgets' -Message 'Set HKLM Dsh\AllowNewsAndInterests=0.'
} catch {
    Write-GulOSLog -Level INFO -Component 'widgets' -Message 'HKLM Dsh policy protected by Windows (expected on newer builds); applying user-level setting.'
}

if ([string]::IsNullOrWhiteSpace($sid)) {
    Write-GulOSLog -Level WARN -Component 'widgets' -Message 'Could not resolve interactive user SID; skipping user-level widgets tweak.'
    exit 0
}

if ($build -ge 22000) {
    try {
        $advKey = "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
        if (-not (Test-Path -LiteralPath $advKey)) { New-Item -Path $advKey -Force | Out-Null }
        New-ItemProperty -LiteralPath $advKey -Name 'TaskbarDa' -PropertyType DWord -Value 0 -Force -ErrorAction Stop | Out-Null
        Write-GulOSLog -Level OK -Component 'widgets' -Message 'Disabled Win11 Widgets button (TaskbarDa=0).'
    } catch {
        Write-GulOSLog -Level INFO -Component 'widgets' -Message ("TaskbarDa protected on this build: {0}" -f $_.Exception.Message)
    }
} else {
    try {
        $feedsKey = "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\CurrentVersion\Feeds"
        if (-not (Test-Path -LiteralPath $feedsKey)) { New-Item -Path $feedsKey -Force | Out-Null }
        New-ItemProperty -LiteralPath $feedsKey -Name 'ShellFeedsTaskbarViewMode' -PropertyType DWord -Value 2 -Force -ErrorAction Stop | Out-Null
        Write-GulOSLog -Level OK -Component 'widgets' -Message 'Disabled Win10 News and Interests (ShellFeedsTaskbarViewMode=2).'
    } catch {
        Write-GulOSLog -Level WARN -Component 'widgets' -Message ("Could not disable Win10 Feeds: {0}" -f $_.Exception.Message)
    }
}

exit 0
