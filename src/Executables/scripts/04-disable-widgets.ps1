# GulOS Playbook - 04 Disable Widgets / News and Interests safely (26H2 UCPD-safe)
# Always sets per-user TaskbarDa=0. Attempts HKLM Policies\Microsoft\Dsh\AllowNewsAndInterests=0
# best-effort without touching UCPD.sys.

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Initialize-GulOSDirs

$sid = Get-InteractiveUserSid
if (-not [string]::IsNullOrWhiteSpace($sid)) {
    try {
        $advKey = "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
        if (-not (Test-Path -LiteralPath $advKey)) {
            New-Item -Path $advKey -Force -ErrorAction Stop | Out-Null
        }
        New-ItemProperty -LiteralPath $advKey -Name 'TaskbarDa' -PropertyType DWord -Value 0 -Force -ErrorAction Stop | Out-Null
        Write-GulOSLog -Level OK -Component 'widgets' -Message 'Disabled taskbar Widgets via HKCU TaskbarDa=0.'
    } catch {
        Write-GulOSLog -Level WARN -Component 'widgets' -Message ("Could not set TaskbarDa=0: {0}" -f $_.Exception.Message)
    }
} else {
    Write-GulOSLog -Level WARN -Component 'widgets' -Message 'Could not resolve interactive user SID for TaskbarDa=0.'
}

try {
    $dshKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh'
    if (-not (Test-Path -LiteralPath $dshKey)) {
        New-Item -Path $dshKey -Force -ErrorAction Stop | Out-Null
    }
    New-ItemProperty -LiteralPath $dshKey -Name 'AllowNewsAndInterests' -PropertyType DWord -Value 0 -Force -ErrorAction Stop | Out-Null
    Write-GulOSLog -Level OK -Component 'widgets' -Message 'Set HKLM Policies\Microsoft\Dsh\AllowNewsAndInterests=0.'
} catch {
    Write-GulOSLog -Level INFO -Component 'widgets' -Message 'Policies\Microsoft\Dsh protected by OS; taskbar Widgets disabled via TaskbarDa=0.'
}

exit 0
