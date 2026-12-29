# GulOS Lite Toolkit - Shared helpers for GUI, CLI and autonomous scripts (pure ASCII)

$script:LiteRoot = 'C:\ProgramData\GulOS-Lite'
$script:LiteLogsDir = Join-Path $script:LiteRoot 'Logs'
$script:LiteBackupsDir = Join-Path $script:LiteRoot 'Backups'
$script:LiteBaselineDir = Join-Path $script:LiteBackupsDir 'baseline'
$script:LiteAssetsDir = Join-Path $script:LiteRoot 'Assets'
$script:LiteToolkitDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent

function Get-LiteVersion {
    $vFile = Join-Path $script:LiteToolkitDir 'version.txt'
    if (Test-Path -LiteralPath $vFile) {
        return (Get-Content -LiteralPath $vFile -Raw -Encoding UTF8).Trim()
    }
    return 'dev'
}

function Get-LiteLang {
    $prefFile = Join-Path $script:LiteAssetsDir 'lang.txt'
    if (Test-Path -LiteralPath $prefFile) {
        $v = (Get-Content -LiteralPath $prefFile -Raw -Encoding UTF8).Trim().ToLowerInvariant()
        if ($v -in @('fr', 'en')) { return $v }
    }
    $alt = Join-Path (Split-Path -Path $script:LiteToolkitDir -Parent) 'GulOS-Lite-Assets\lang.txt'
    if (Test-Path -LiteralPath $alt) {
        $v = (Get-Content -LiteralPath $alt -Raw -Encoding UTF8).Trim().ToLowerInvariant()
        if ($v -in @('fr', 'en')) { return $v }
    }
    if ((Get-UICulture).TwoLetterISOLanguageName -eq 'fr') { return 'fr' }
    return 'en'
}

function Get-LiteStrings {
    param([string]$Lang = '')
    if ([string]::IsNullOrWhiteSpace($Lang)) { $Lang = Get-LiteLang }
    $path = Join-Path $script:LiteToolkitDir ("strings-{0}.json" -f $Lang)
    if (-not (Test-Path -LiteralPath $path)) {
        $path = Join-Path $script:LiteToolkitDir 'strings-en.json'
    }
    return (Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json)
}

function Get-LiteTheme {
    return @{
        BgNight         = '#0F1419'
        PanelDark       = '#182028'
        CardBg          = '#141C24'
        CardHover       = '#1E2A35'
        BtnSlate        = '#22303C'
        BorderSubtle    = '#2A3947'
        Accent          = '#34D399'
        AccentSecondary = '#A7F3D0'
        TextPrimary     = '#F1F5F9'
        TextMuted       = '#94A3B8'
        StatusOk        = '#34D399'
        StatusWarn      = '#F59E0B'
        StatusBad       = '#EF4444'
    }
}

function Get-LiteAssetsPath {
    if (Test-Path -LiteralPath (Join-Path $script:LiteAssetsDir 'wallpaper.png')) {
        return $script:LiteAssetsDir
    }
    $repoRel = Join-Path (Split-Path -Path $script:LiteToolkitDir -Parent) 'GulOS-Lite-Assets'
    if (Test-Path -LiteralPath $repoRel) { return $repoRel }
    return $script:LiteAssetsDir
}

function Test-LiteIsAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-LiteBuildNumber {
    try {
        return [int](Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name 'CurrentBuildNumber' -ErrorAction Stop).CurrentBuildNumber
    } catch {
        return [int][Environment]::OSVersion.Version.Build
    }
}

function Get-LiteCompactOS {
    try {
        $out = (& compact.exe /CompactOS:query 2>&1) -join ' '
        if ($LASTEXITCODE -eq 0 -and $out -match '(?i)(is in the compact state|est dans l''.+tat compact|compacted|compresse)') {
            return 'Compact'
        }
        return 'Standard'
    } catch {
        return 'Unknown'
    }
}

function Get-LiteHibernation {
    $hf = Join-Path $env:SystemDrive 'hiberfil.sys'
    if (Test-Path -LiteralPath $hf -ErrorAction SilentlyContinue) { return $true }
    try {
        $v = (Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -Name 'HibernateEnabled' -ErrorAction SilentlyContinue).HibernateEnabled
        if ($null -ne $v) { return ([int]$v -eq 1) }
    } catch { }
    return $false
}

function Get-LiteSystemSummary {
    $defOn = $null
    try {
        $mp = Get-MpComputerStatus -ErrorAction Stop
        $defOn = [bool]$mp.RealTimeProtectionEnabled
    } catch { }

    $usedMb = 0
    $totalMb = 0
    try {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
        $totalMb = [math]::Round($os.TotalVisibleMemorySize / 1KB, 0)
        $usedMb = [math]::Round(($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / 1KB, 0)
    } catch { }

    $freeGb = 0.0
    try {
        $disk = Get-CimInstance -ClassName Win32_LogicalDisk -Filter ("DeviceID='{0}'" -f $env:SystemDrive) -ErrorAction Stop
        $freeGb = [math]::Round($disk.FreeSpace / 1GB, 1)
    } catch { }

    $build = Get-LiteBuildNumber
    $osLabel = if ($build -ge 22000) { "Win 11 ($build)" } else { "Win 10 ($build)" }

    return [PSCustomObject]@{
        DefenderRT = $defOn
        UsedRamMB  = $usedMb
        TotalRamMB = $totalMb
        DiskFreeGB = $freeGb
        Build      = $build
        OSLabel    = $osLabel
    }
}
