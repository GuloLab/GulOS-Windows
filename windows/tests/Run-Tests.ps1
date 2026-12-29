# GulOS FOR WINDOWS - Automated Non-Destructive Test Suite (PowerShell 5.1)
# Makes zero persistent changes to the host OS. Temporary files live in %TEMP% and are cleaned up.

$ErrorActionPreference = 'Stop'
$testsDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
$repoRoot = Split-Path -Path $testsDir -Parent
$failures = New-Object System.Collections.Generic.List[string]

function Assert-True {
    param(
        [bool]$Condition,
        [string]$Message
    )
    if ($Condition) {
        Write-Host ("  [PASS] {0}" -f $Message) -ForegroundColor Green
    } else {
        Write-Host ("  [FAIL] {0}" -f $Message) -ForegroundColor Red
        $failures.Add($Message) | Out-Null
    }
}

Write-Host '============================================================' -ForegroundColor Cyan
Write-Host '  GulOS FOR WINDOWS - Automated Test Suite' -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor Cyan

$tmpRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("GulOS-Tests-{0}" -f [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmpRoot -Force | Out-Null

try {
    # ------------------------------------------------------------
    # Group 1: Repository validation
    # ------------------------------------------------------------
    Write-Host "`n[1/7] Repository validation (validate-playbook.ps1)"
    & (Join-Path $repoRoot 'scripts\validate-playbook.ps1') -RepoRoot $repoRoot
    Assert-True ($LASTEXITCODE -eq 0) 'validate-playbook.ps1 exits with code 0'

    # ------------------------------------------------------------
    # Group 2: Color & DWord conversion math
    # ------------------------------------------------------------
    Write-Host "`n[2/7] Color & REG_DWORD conversion math"
    $abgrInt = [BitConverter]::ToInt32([byte[]](0xFF, 0x7A, 0x2F, 0xFF), 0)
    $abgrHex = ('0x{0:X8}' -f [BitConverter]::ToUInt32([BitConverter]::GetBytes($abgrInt), 0))
    Assert-True ($abgrHex -eq '0xFF2F7AFF') ("Horizon Orange ABGR conversion equals 0xFF2F7AFF (got {0})" -f $abgrHex)

    $argbInt = [BitConverter]::ToInt32([byte[]](0x2F, 0x7A, 0xFF, 0xC4), 0)
    $argbHex = ('0x{0:X8}' -f [BitConverter]::ToUInt32([BitConverter]::GetBytes($argbInt), 0))
    Assert-True ($argbHex -eq '0xC4FF7A2F') ("Colorization ARGB conversion equals 0xC4FF7A2F (got {0})" -f $argbHex)

    foreach ($brandFile in @(
        (Join-Path $repoRoot 'src\Executables\scripts\07-apply-branding.ps1'),
        (Join-Path $repoRoot 'src\Executables\GulOS-Toolkit\Toggle-Branding.ps1')
    )) {
        $text = Get-Content -LiteralPath $brandFile -Raw -Encoding ASCII
        $m = [regex]::Match($text, '\[byte\[\]\]\$paletteBytes\s*=\s*@\(([^)]+)\)')
        $hexBytes = @()
        if ($m.Success) {
            $hexBytes = @([regex]::Matches($m.Groups[1].Value, '0x[0-9A-Fa-f]{2}'))
        }
        Assert-True ($hexBytes.Count -eq 32) ("{0} defines 32-byte AccentPalette (got {1})" -f (Split-Path $brandFile -Leaf), $hexBytes.Count)
    }

    # Test ConvertTo-RegDWordInt32 extracted cleanly via AST from Restore-Baseline.ps1
    $restorePath = Join-Path $repoRoot 'src\Executables\GulOS-Toolkit\Restore-Baseline.ps1'
    $tokens = $null
    $parseErrs = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($restorePath, [ref]$tokens, [ref]$parseErrs)
    $funcAst = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'ConvertTo-RegDWordInt32' }, $true)
    Assert-True ($null -ne $funcAst) 'ConvertTo-RegDWordInt32 function found in Restore-Baseline.ps1'
    if ($null -ne $funcAst) {
        Invoke-Expression $funcAst.Extent.Text
        $cases = @(
            @{ In = 0;           ExpectedU32 = [uint32]0 },
            @{ In = 1;           ExpectedU32 = [uint32]1 },
            @{ In = 2147483647;  ExpectedU32 = [uint32]2147483647 },
            @{ In = 2147483648L; ExpectedU32 = [uint32]2147483648 },
            @{ In = 4281301759L; ExpectedU32 = [uint32]4281301759 },
            @{ In = -13665537;   ExpectedU32 = [uint32]4281301759 }
        )
        foreach ($tc in $cases) {
            $res = ConvertTo-RegDWordInt32 -Value $tc.In
            $u32 = [BitConverter]::ToUInt32([BitConverter]::GetBytes($res), 0)
            Assert-True ($res -is [int] -and $u32 -eq $tc.ExpectedU32) ("ConvertTo-RegDWordInt32({0}) -> u32={1}" -f $tc.In, $u32)
        }
    }

    # ------------------------------------------------------------
    # Group 3: Bloatware safety invariants
    # ------------------------------------------------------------
    Write-Host "`n[3/7] Bloatware removal safety invariants"
    $bloatText = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\scripts\04-remove-bloatware.ps1') -Raw -Encoding ASCII
    Assert-True ($bloatText -notmatch 'Remove-Appx(?:Provisioned)?Package[^\r\n]*\*') 'No wildcard used in Remove-AppxPackage / Remove-AppxProvisionedPackage'
    $listMatch = [regex]::Match($bloatText, '(?s)\$packageLists\s*=\s*@\{(.*?)\n\}')
    Assert-True $listMatch.Success 'Located $packageLists dictionary in 04-remove-bloatware.ps1'
    $listBlock = if ($listMatch.Success) { $listMatch.Groups[1].Value } else { '' }
    $protected = @(
        'Microsoft.WindowsStore',
        'Microsoft.DesktopAppInstaller',
        'Microsoft.WindowsTerminal',
        'Microsoft.WindowsCalculator',
        'Microsoft.Windows.Photos',
        'Microsoft.Paint',
        'Microsoft.ScreenSketch',
        'WebView',
        'NVIDIA',
        'Realtek',
        'Intel'
    )
    foreach ($pName in $protected) {
        Assert-True ($listBlock -notmatch [regex]::Escape($pName)) ("Protected package '{0}' absent from removal list" -f $pName)
    }

    # ------------------------------------------------------------
    # Group 4: VPN / Virtual adapter exclusion regex
    # ------------------------------------------------------------
    Write-Host "`n[4/7] VPN / Virtual adapter exclusion regex"
    $commonText = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\scripts\common.ps1') -Raw -Encoding ASCII
    $rxMatch = [regex]::Match($commonText, "\`$excludePattern\s*=\s*'([^']+)'")
    Assert-True $rxMatch.Success 'Loaded $excludePattern from common.ps1'
    if ($rxMatch.Success) {
        $pat = $rxMatch.Groups[1].Value
        $shouldExclude = @(
            'WireGuard Tunnel',
            'Tailscale',
            'vEthernet (WSL)',
            'OpenVPN TAP-Windows6',
            'NordLynx',
            'ProtonVPN',
            'Hyper-V Virtual Ethernet Adapter',
            'VMware Network Adapter VMnet8',
            'Bluetooth Network Connection'
        )
        $shouldKeep = @(
            'Ethernet',
            'Ethernet 2',
            'Wi-Fi',
            'Intel(R) Ethernet Controller I225-V',
            'Realtek Gaming 2.5GbE Family Controller'
        )
        foreach ($name in $shouldExclude) {
            Assert-True ($name -match $pat) ("Excluded virtual/VPN adapter: '{0}'" -f $name)
        }
        foreach ($name in $shouldKeep) {
            Assert-True ($name -notmatch $pat) ("Kept physical adapter: '{0}'" -f $name)
        }
    }

    # ------------------------------------------------------------
    # Group 5: End-to-end APBX build & archive integrity
    # ------------------------------------------------------------
    Write-Host "`n[5/7] End-to-end APBX build & archive integrity"
    & (Join-Path $repoRoot 'scripts\build-apbx.ps1') -SkipValidation
    Assert-True ($LASTEXITCODE -eq 0) 'build-apbx.ps1 exits with code 0'

    $sevenZip = (Get-Command -Name '7z.exe' -ErrorAction Stop).Source
    $version = ([xml](Get-Content -LiteralPath (Join-Path $repoRoot 'src\playbook.conf.template') -Raw -Encoding UTF8)).Playbook.Version
    $scanPaths = @('src', 'scripts', 'tests', 'docs', 'locales', 'README.md', 'README.fr.md' | ForEach-Object { Join-Path $repoRoot $_ })
    $rootGithub = Join-Path (Split-Path -Path $repoRoot -Parent) '.github'
    if (Test-Path -LiteralPath $rootGithub) { $scanPaths += $rootGithub }
    elseif (Test-Path -LiteralPath (Join-Path $repoRoot '.github')) { $scanPaths += (Join-Path $repoRoot '.github') }
    $hardcoded = @(Get-ChildItem -Path $scanPaths -Recurse -File -Include '*.ps1', '*.json', '*.yml', '*.md', '*.html', '*.cmd', '*.vbs' |
        Where-Object { [IO.File]::ReadAllText($_.FullName) -match ('(?<![\d.])' + [regex]::Escape($version) + '(?![\d.])') } | ForEach-Object { $_.Name })
    Assert-True ($hardcoded.Count -eq 0) ("Version {0} is written only in playbook.conf.template (also in: {1})" -f $version, ($hardcoded -join ', '))
    & (Join-Path $repoRoot 'scripts\check-release.ps1') -Tag 'v0.0.0' 6>$null
    Assert-True ($LASTEXITCODE -eq 1) 'check-release.ps1 refuses a tag that does not match the playbook version'

    # Release notes, on a small fake repository
    $fakeRepo = Join-Path $tmpRoot 'fake-repo'
    foreach ($d in @('src', 'scripts')) { New-Item -ItemType Directory -Path (Join-Path $fakeRepo $d) -Force | Out-Null }
    Copy-Item -LiteralPath (Join-Path $repoRoot 'scripts\check-release.ps1') -Destination (Join-Path $fakeRepo 'scripts')
    '<Playbook><Version>9.9.9</Version></Playbook>' | Set-Content -LiteralPath (Join-Path $fakeRepo 'src\playbook.conf.template') -Encoding UTF8
    $eAcute = [string][char]0xE9
    $notesPath = Join-Path $fakeRepo 'notes.md'
    foreach ($case in @(
        @{ Text = "# Changelog`n`n## [9.9.9] - 2030-01-02`n`n### Added`n- new $eAcute`n`n## [9.9.8] - 2030-01-01`n- old`n"; Code = 0; Notes = "### Added`n- new $eAcute`n" },
        @{ Text = "# Changelog`n`n## [9.9.9] - 2030-01-02`n`n## [9.9.8] - 2030-01-01`n- old`n"; Code = 1; Notes = $null },
        @{ Text = "# Changelog`n`n## [Unreleased]`n- new`n"; Code = 1; Notes = $null }
    )) {
        if (Test-Path -LiteralPath $notesPath) { Remove-Item -LiteralPath $notesPath }
        [IO.File]::WriteAllText((Join-Path $fakeRepo 'CHANGELOG.md'), $case.Text)
        & (Join-Path $fakeRepo 'scripts\check-release.ps1') -Tag 'v9.9.9' -NotesPath $notesPath 6>$null
        $gotNotes = if (Test-Path -LiteralPath $notesPath) { [IO.File]::ReadAllText($notesPath) } else { $null }
        Assert-True ($LASTEXITCODE -eq $case.Code -and $gotNotes -ceq $case.Notes) ("check-release.ps1 exits {0} and writes only the notes of the version" -f $case.Code)
    }
    foreach ($lang in @('EN', 'FR')) {
        $apbx = Join-Path $repoRoot ("dist\GulOS-Playbook-{0}-{1}.apbx" -f $version, $lang)
        Assert-True (Test-Path -LiteralPath $apbx) ("Archive exists: {0}" -f (Split-Path $apbx -Leaf))

        & $sevenZip t -pmalte $apbx | Out-Null
        Assert-True ($LASTEXITCODE -eq 0) ("7z integrity test passed for {0}" -f $lang)

        $listing = (& $sevenZip l -pmalte $apbx) -join "`n"
        foreach ($mustHave in @(
            'playbook.conf',
            'playbook.png',
            'Configuration\main.yml',
            'Configuration\custom.yml',
            'Executables\GulOS-Assets\icon.ico',
            'Executables\GulOS-Assets\wallpaper.png',
            'Executables\GulOS-Assets\wallpaper-2560x1440.jpg',
            'Executables\GulOS-Assets\wallpaper-3840x2160.jpg',
            'Executables\GulOS-Assets\wallpaper-3440x1440.jpg',
            'Executables\GulOS-Assets\wallpaper-5120x1440.jpg',
            'Executables\GulOS-Assets\lockscreen.png',
            'Executables\GulOS-Assets\lockscreen-2560x1440.jpg',
            'Executables\GulOS-Assets\lockscreen-3840x2160.jpg',
            'Executables\GulOS-Assets\lockscreen-3440x1440.jpg',
            'Executables\GulOS-Assets\lockscreen-5120x1440.jpg',
            'Executables\GulOS-Assets\lang.txt',
            'Executables\scripts\04-install-browsers.ps1',
            'Executables\scripts\04-install-apps.ps1',
            'Executables\scripts\07-apply-branding.ps1',
            'Executables\scripts\07-install-everything-toolbar.ps1',
            'Executables\GulOS-Toolkit\Check-Drift.ps1',
            'Executables\GulOS-Toolkit\Manage-Apps.ps1',
            'Executables\GulOS-Toolkit\Registry-State.ps1',
            'Executables\GulOS-Toolkit\version.txt',
            'Executables\GulOS-Toolkit\Visual-Assets.ps1',
            'Executables\GulOS-Toolkit\Toolkit-Common.ps1',
            'Executables\GulOS-Toolkit\GulOS-Toolkit-GUI.ps1',
            'Executables\GulOS-Toolkit\Toolkit-Dialogs.ps1',
            'Executables\GulOS-Toolkit\Launch-Toolkit.vbs',
            'Executables\GulOS-Toolkit\docs\help-fr.html',
            'Executables\GulOS-Toolkit\docs\help-en.html',
            'Executables\GulOS-Toolkit\strings-en.json',
            'Executables\GulOS-Toolkit\strings-fr.json',
            'Executables\GulOS-Toolkit\Toggle-Branding.ps1'
        )) {
            Assert-True ($listing -match [regex]::Escape($mustHave)) ("{0} archive contains {1}" -f $lang, $mustHave)
        }
        foreach ($mustNotHave in @('playbook.conf.template', '\raw\', '\proposals\')) {
            Assert-True ($listing -notmatch [regex]::Escape($mustNotHave)) ("{0} archive excludes {1}" -f $lang, $mustNotHave)
        }

        # Extract playbook.conf & lang.txt to temp dir
        $extractDir = Join-Path $tmpRoot ("conf-{0}" -f $lang)
        New-Item -ItemType Directory -Path $extractDir -Force | Out-Null
        & $sevenZip e -y -pmalte "-o$extractDir" $apbx 'playbook.conf' 'Executables\GulOS-Assets\lang.txt' 'Executables\GulOS-Toolkit\version.txt' | Out-Null
        Assert-True ((Get-Content -LiteralPath (Join-Path $extractDir 'version.txt') -Raw) -eq $version) ("{0} archive version.txt equals {1}" -f $lang, $version)
        $langFileExt = Join-Path $extractDir 'lang.txt'
        $langVal = if (Test-Path -LiteralPath $langFileExt) { (Get-Content -LiteralPath $langFileExt -Raw).Trim() } else { '' }
        Assert-True ($langVal -eq $lang.ToLowerInvariant()) ("{0} archive lang.txt equals '{1}' (got '{2}')" -f $lang, $lang.ToLowerInvariant(), $langVal)
        $confFile = Join-Path $extractDir 'playbook.conf'
        $confBytes = [System.IO.File]::ReadAllBytes($confFile)
        $hasBom = ($confBytes.Length -ge 3 -and $confBytes[0] -eq 0xEF -and $confBytes[1] -eq 0xBB -and $confBytes[2] -eq 0xBF)
        Assert-True (-not $hasBom) ("{0} playbook.conf is UTF-8 without BOM" -f $lang)

        $confText = [System.Text.Encoding]::UTF8.GetString($confBytes)
        Assert-True ($confText -notmatch '\{\{[a-zA-Z0-9_]+\}\}') ("{0} playbook.conf has zero unresolved placeholders" -f $lang)
        try {
            $xml = New-Object System.Xml.XmlDocument
            $xml.LoadXml($confText)
            Assert-True ($xml.Playbook.Version -eq $version) ("{0} playbook.conf declares version {1}" -f $lang, $version)
            Assert-True ($xml.Playbook.Title -eq 'GulOS FOR WINDOWS') ("{0} playbook.conf Title is 'GulOS FOR WINDOWS'" -f $lang)
            $builds = @($xml.Playbook.SupportedBuilds.string)
            foreach ($b in @('26100', '26200', '26300')) {
                Assert-True ($builds -contains $b) ("{0} playbook.conf supports build {1}" -f $lang, $b)
            }
            $reqs = @($xml.Playbook.Requirements.Requirement)
            foreach ($r in @('DefenderToggled', 'NoPendingUpdates')) {
                Assert-True ($reqs -contains $r) ("{0} playbook.conf requires {1}" -f $lang, $r)
            }
        } catch {
            Assert-True $false ("{0} playbook.conf XML parse failed: {1}" -f $lang, $_.Exception.Message)
        }
    }

    # ------------------------------------------------------------
    # Group 6: Read-only Audit-System JSON contract & GUI SelfTest
    # ------------------------------------------------------------
    Write-Host "`n[6/7] Read-only Audit-System JSON contract & GUI SelfTest"
    & (Join-Path $repoRoot 'src\Executables\GulOS-Toolkit\GulOS-Toolkit-GUI.ps1') -SelfTest
    Assert-True ($LASTEXITCODE -eq 0) 'GulOS-Toolkit-GUI.ps1 -SelfTest exits with code 0'
    $auditJson = Join-Path $tmpRoot 'audit.json'
    & (Join-Path $repoRoot 'scripts\audit-system.ps1') -OutputPath $auditJson -Quiet -NoPrompt
    Assert-True ($LASTEXITCODE -eq 0) 'audit-system.ps1 exits with code 0'
    Assert-True (Test-Path -LiteralPath $auditJson) 'audit.json created in temp directory'

    $auditObj = Get-Content -LiteralPath $auditJson -Raw | ConvertFrom-Json
    $topProps = @($auditObj.PSObject.Properties.Name)
    foreach ($reqProp in @('Timestamp', 'OS', 'Security', 'Privacy', 'WindowsUpdate', 'GamingHealth', 'Performance', 'Services', 'Tasks')) {
        Assert-True ($topProps -contains $reqProp) ("audit.json contains property '{0}'" -f $reqProp)
    }
    & (Join-Path $repoRoot 'src\Executables\GulOS-Toolkit\Check-Drift.ps1') -CheckOnly -Quiet
    Assert-True ($LASTEXITCODE -eq 0) 'Check-Drift.ps1 -CheckOnly exits with code 0'

    # Taskbar "End task" & EverythingToolbar invariants
    $uiYml = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Configuration\tweaks\07-ui-explorer\main.yml') -Raw -Encoding UTF8
    Assert-True ($uiYml -match "TaskbarEndTask.*option:\s*'ui-taskbar-end-task'") '07-ui-explorer defines TaskbarEndTask under ui-taskbar-end-task'
    Assert-True ($uiYml -match '07-install-everything-toolbar\.ps1' -and $uiYml -match "option:\s*'ui-everything-toolbar'") '07-ui-explorer invokes 07-install-everything-toolbar.ps1 under ui-everything-toolbar'

    $etText = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\scripts\07-install-everything-toolbar.ps1') -Raw -Encoding ASCII
    Assert-True ($etText -match 'voidtools\.Everything') '07-install-everything-toolbar.ps1 references voidtools.Everything'
    Assert-True ($etText -match 'srwi\.EverythingToolbar\.Launcher') '07-install-everything-toolbar.ps1 references srwi.EverythingToolbar.Launcher'
    Assert-True ($etText -match 'SearchboxTaskbarMode') '07-install-everything-toolbar.ps1 updates SearchboxTaskbarMode'
    Assert-True ($etText -match 'everything-toolbar-skipped\.flag') '07-install-everything-toolbar.ps1 writes skipped safeguard flag'
    Assert-True (($etText -notmatch 'Set-Service[^\r\n]*WSearch') -and ($etText -notmatch 'WSearch[^\r\n]*Disabled')) '07-install-everything-toolbar.ps1 does not disable WSearch'

    $pfText = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\scripts\00-preflight-backup.ps1') -Raw -Encoding ASCII
    Assert-True ($pfText -match 'ConvertTo-Json -InputObject @\(\$Items\)') '00-preflight-backup.ps1 uses ConvertTo-Json -InputObject for empty-safe JSON lists'
    $piText = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\scripts\08-postinstall.ps1') -Raw -Encoding ASCII
    Assert-True ($piText -match 'UTF8Encoding') '08-postinstall.ps1 writes install-report.txt as UTF-8'
    Assert-True ($piText -match 'wscript\.exe' -and $piText -match 'Launch-Toolkit\.vbs') '08-postinstall.ps1 creates silent NoConsole VBS shortcut'
    Assert-True ($piText -match 'WScript\.Shell' -and $piText -match 'CreateShortcut' -and $piText -match 'CommonDesktopDirectory') '08-postinstall.ps1 initializes WScript.Shell and creates Desktop shortcut'
    $guiTxt = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\GulOS-Toolkit\GulOS-Toolkit-GUI.ps1') -Raw -Encoding ASCII
    $dlgTxt = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\GulOS-Toolkit\Toolkit-Dialogs.ps1') -Raw -Encoding ASCII
    Assert-True ($guiTxt -match 'BtnElevate') 'GulOS-Toolkit-GUI.ps1 includes BtnElevate button'
    Assert-True ($dlgTxt -match 'Confirm-ModalAction' -and $dlgTxt -match 'TargetType="ComboBox"') 'Toolkit-Dialogs.ps1 includes Confirm-ModalAction and dark ComboBox template'

    # Multi-resolution wallpapers & auto-selection checks
    Add-Type -AssemblyName System.Drawing
    $wpDir = Join-Path $repoRoot 'assets\brand\wallpapers'
    foreach ($sz in @('1920x1080', '2560x1440', '3840x2160', '3440x1440', '5120x1440')) {
        $ew, $eh = $sz -split 'x'
        foreach ($kd in @('wallpaper', 'lockscreen')) {
            $fp = Join-Path $wpDir ("{0}-{1}.png" -f $kd, $sz)
            $okDim = $false
            if (Test-Path -LiteralPath $fp) {
                $im = [System.Drawing.Image]::FromFile($fp)
                $okDim = ($im.Width -eq [int]$ew -and $im.Height -eq [int]$eh)
                $im.Dispose()
            }
            Assert-True $okDim ("{0}-{1}.png exists with exact dimensions" -f $kd, $sz)
        }
    }
    $brandPath = Join-Path $repoRoot 'src\Executables\scripts\07-apply-branding.ps1'
    . (Join-Path $repoRoot 'src\Executables\GulOS-Toolkit\Visual-Assets.ps1')
    & {
        $assetsReal = Join-Path $repoRoot 'src\Executables\GulOS-Assets'
        $resCases = @(
            @{ W = 1920; H = 1080; Exp = 'FHD' },
            @{ W = 2560; H = 1440; Exp = '2K' },
            @{ W = 3840; H = 2160; Exp = '4K' },
            @{ W = 3440; H = 1440; Exp = 'Wide' },
            @{ W = 5120; H = 1440; Exp = 'UltraWide' }
        )
        foreach ($rc in $resCases) {
            $got = Resolve-GulOSVisualAsset -AssetsDir $assetsReal -Kind 'wallpaper' -Preset 'Auto' -ScreenWidth $rc.W -ScreenHeight $rc.H
            Assert-True ($got.Preset -eq $rc.Exp) ("Auto resolution {0}x{1} -> {2} (got {3})" -f $rc.W, $rc.H, $rc.Exp, $got.Preset)
        }
    }
    & {
        $assetsReal = Join-Path $repoRoot 'src\Executables\GulOS-Assets'
        $wpOut = Join-Path $tmpRoot 'wp-adapt'
        $exactRes = Ensure-AdaptedVisualAsset -AssetsDir $assetsReal -Kind 'wallpaper' -Preset 'Auto' -ScreenWidth 3440 -ScreenHeight 1440 -OutputDir $wpOut
        Assert-True ($exactRes.FileName -eq 'wallpaper-3440x1440.jpg' -and -not (Test-Path -LiteralPath (Join-Path $wpOut 'wallpaper-adapted-3440x1440.jpg'))) 'Ensure-AdaptedVisualAsset reuses exact 3440x1440 asset without re-encoding'
        foreach ($ac in @(@{ W = 2560; H = 1600 }, @{ W = 1440; H = 2560 })) {
            $aRes = Ensure-AdaptedVisualAsset -AssetsDir $assetsReal -Kind 'wallpaper' -Preset 'Auto' -ScreenWidth $ac.W -ScreenHeight $ac.H -OutputDir $wpOut
            $dimOk = $false
            if (Test-Path -LiteralPath $aRes.Path) {
                $aim = [System.Drawing.Image]::FromFile($aRes.Path)
                $dimOk = ($aim.Width -eq $ac.W -and $aim.Height -eq $ac.H)
                $aim.Dispose()
            }
            Assert-True ($aRes.FileName -eq ("wallpaper-adapted-{0}x{1}.jpg" -f $ac.W, $ac.H) -and $dimOk) ("Ensure-AdaptedVisualAsset generated exact {0}x{1}" -f $ac.W, $ac.H)
        }
        $lsExact = Ensure-AdaptedVisualAsset -AssetsDir $assetsReal -Kind 'lockscreen' -Preset 'Auto' -ScreenWidth 2560 -ScreenHeight 1440 -OutputDir $wpOut
        Assert-True ($lsExact.FileName -eq 'lockscreen-2560x1440.jpg' -and -not (Test-Path -LiteralPath (Join-Path $wpOut 'lockscreen-adapted-2560x1440.jpg'))) 'Ensure-AdaptedVisualAsset reuses exact lockscreen-2560x1440.jpg without re-encoding'
        $lsAdapt = Ensure-AdaptedVisualAsset -AssetsDir $assetsReal -Kind 'lockscreen' -Preset 'Auto' -ScreenWidth 2560 -ScreenHeight 1600 -OutputDir $wpOut
        $lsDimOk = $false
        if (Test-Path -LiteralPath $lsAdapt.Path) {
            $lim = [System.Drawing.Image]::FromFile($lsAdapt.Path)
            $lsDimOk = ($lim.Width -eq 2560 -and $lim.Height -eq 1600)
            $lim.Dispose()
        }
        Assert-True ($lsAdapt.FileName -eq 'lockscreen-adapted-2560x1600.jpg' -and $lsDimOk) 'Ensure-AdaptedVisualAsset generated exact lockscreen-adapted-2560x1600.jpg'
    }
    $brandApplyTxt = Get-Content -LiteralPath $brandPath -Raw -Encoding ASCII
    $brandToggleTxt = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\GulOS-Toolkit\Toggle-Branding.ps1') -Raw -Encoding ASCII
    Assert-True ($brandApplyTxt -match "\`$monKind\s*=\s*if\s*\(\`$isPrimary\)\s*\{\s*'wallpaper'\s*\}\s*else\s*\{\s*'lockscreen'\s*\}") '07-apply-branding.ps1 sets wallpaper on primary and lockscreen on secondaries'
    Assert-True ($brandToggleTxt -match "\`$monKind\s*=\s*if\s*\(\`$isPrimary\)\s*\{\s*'wallpaper'\s*\}\s*else\s*\{\s*'lockscreen'\s*\}") 'Toggle-Branding.ps1 sets wallpaper on primary and lockscreen on secondaries'
    $compatTasksTxt = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\scripts\01-telemetry-compat-tasks.ps1') -Raw -Encoding ASCII
    $widgetsTxt = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\scripts\04-disable-widgets.ps1') -Raw -Encoding ASCII
    $driftTxt = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\GulOS-Toolkit\Check-Drift.ps1') -Raw -Encoding ASCII
    Assert-True ($compatTasksTxt -match 'Microsoft Compatibility Appraiser' -and $compatTasksTxt -match 'ProgramDataUpdater') '01-telemetry-compat-tasks.ps1 handles legacy 26H2 AppCompat tasks'
    Assert-True ($widgetsTxt -match 'TaskbarDa' -and $widgetsTxt -notmatch 'Set-Service[^\r\n]*UCPD') '04-disable-widgets.ps1 sets TaskbarDa without touching UCPD'
    Assert-True ($driftTxt -match 'TaskbarDa' -and $driftTxt -notmatch 'AllowNewsAndInterests') 'Check-Drift.ps1 tracks TaskbarDa instead of AllowNewsAndInterests'
    Assert-True ($uiYml -match '-Mode Wallpaper[\s\S]{0,120}runas:\s*currentUserElevated') '07-ui-explorer runs -Mode Wallpaper with currentUserElevated'

    # v0.2.0 bloatware order & Manage-Apps checks
    Assert-True ($bloatText.IndexOf('Remove-AppxProvisionedPackage') -lt $bloatText.IndexOf('Remove-AppxPackage -Package')) '04-remove-bloatware removes provisioned packages before user packages'
    foreach ($newPkg in @('MicrosoftWindows.CrossDevice', 'Microsoft.PowerAutomateDesktop', 'Microsoft.Windows.DevHome', 'MicrosoftCorporationII.QuickAssist')) {
        Assert-True ($bloatText -match [regex]::Escape($newPkg)) ("04-remove-bloatware includes '{0}'" -f $newPkg)
    }
    & (Join-Path $repoRoot 'src\Executables\GulOS-Toolkit\Manage-Apps.ps1') -ListOnly | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'Manage-Apps.ps1 -ListOnly exits with code 0'
    $appsTxt = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\scripts\04-install-apps.ps1') -Raw -Encoding ASCII
    foreach ($tok in @('GuloLab/CROW', 'SHA256SUMS.txt', 'Get-FileHash', '/VERYSILENT', '--source', 'winget')) {
        Assert-True ($appsTxt -match [regex]::Escape($tok)) ("04-install-apps.ps1 includes '{0}'" -f $tok)
    }
    foreach ($ymlRel in @('src\Configuration\tweaks\04-ai-bloatware\browsers.yml', 'src\Configuration\tweaks\04-ai-bloatware\essentials.yml', 'src\Configuration\tweaks\07-ui-explorer\main.yml')) {
        $yt = Get-Content -LiteralPath (Join-Path $repoRoot $ymlRel) -Raw -Encoding UTF8
        Assert-True ($yt -match 'runas:\s*currentUserElevated') ("{0} runs software installers with currentUserElevated" -f $ymlRel)
    }

    # Live-VM regression checks: user env repair, DoH DNS verification/rollback, spinner stripping
    Assert-True ($commonText -match 'function Repair-CurrentUserEnvironment' -and $commonText -match 'function Format-WingetSnippet') 'common.ps1 defines Repair-CurrentUserEnvironment and Format-WingetSnippet'
    foreach ($instRel in @('src\Executables\scripts\04-install-browsers.ps1', 'src\Executables\scripts\04-install-apps.ps1', 'src\Executables\scripts\07-install-everything-toolbar.ps1')) {
        $it = Get-Content -LiteralPath (Join-Path $repoRoot $instRel) -Raw -Encoding ASCII
        Assert-True ($it -match 'Repair-CurrentUserEnvironment') ("{0} calls Repair-CurrentUserEnvironment" -f $instRel)
    }
    $dohText = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\scripts\02-configure-doh.ps1') -Raw -Encoding ASCII
    Assert-True ($dohText -match 'Resolve-DnsName' -and $dohText -match '-ResetServerAddresses') '02-configure-doh.ps1 verifies DNS and rolls back with -ResetServerAddresses'
    $ct2 = $null; $cp2 = $null
    $cAst = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'src\Executables\scripts\common.ps1'), [ref]$ct2, [ref]$cp2)
    $fmtFn = $cAst.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Format-WingetSnippet' }, $true)
    Assert-True ($null -ne $fmtFn) 'Format-WingetSnippet found in common.ps1'
    if ($null -ne $fmtFn) {
        Invoke-Expression $fmtFn.Extent.Text
        $snippet = Format-WingetSnippet -Lines @('-', '\', '|', '/', 'Failed when opening source(s)')
        Assert-True ($snippet -eq 'Failed when opening source(s)') ("Format-WingetSnippet strips spinner noise (got '{0}')" -f $snippet)
    }

    # ------------------------------------------------------------
    # Group 7: Backup, restore & honest success reporting
    # ------------------------------------------------------------
    Write-Host "`n[7/7] Backup, restore & honest success reporting"
    . (Join-Path $testsDir 'Restore-Tests.ps1')
} finally {
    if (Test-Path -LiteralPath $tmpRoot) {
        Remove-Item -LiteralPath $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Write-Host ''
Write-Host '============================================================' -ForegroundColor Cyan
if ($failures.Count -gt 0) {
    Write-Host ("TESTS FAILED: {0} failure(s)." -f $failures.Count) -ForegroundColor Red
    exit 1
} else {
    Write-Host 'ALL TESTS PASSED: 0 failures.' -ForegroundColor Green
    exit 0
}
