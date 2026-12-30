# GulOS OSINT - Automated Non-Destructive Test Suite (PowerShell 5.1)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Path (Split-Path -Path $MyInvocation.MyCommand.Path -Parent) -Parent
$failures = New-Object System.Collections.Generic.List[string]
function Assert-True([bool]$Cond, [string]$Msg) {
    if ($Cond) { Write-Host ("  [PASS] {0}" -f $Msg) -ForegroundColor Green }
    else { Write-Host ("  [FAIL] {0}" -f $Msg) -ForegroundColor Red; $failures.Add($Msg) | Out-Null }
}

Write-Host '============================================================' -ForegroundColor Cyan
Write-Host '  GulOS OSINT - Automated Test Suite' -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor Cyan

$tmpRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("GulOS-OSINT-Tests-{0}" -f [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmpRoot -Force | Out-Null

try {
    # 1. Repository validation
    Write-Host "`n[1/7] Repository validation"
    & (Join-Path $repoRoot 'scripts\validate-playbook.ps1') -RepoRoot $repoRoot
    Assert-True ($LASTEXITCODE -eq 0) 'validate-playbook.ps1 exits 0'

    # 2. MAC generator math (Unicast=0, LAA=1)
    Write-Host "`n[2/7] LAA MAC generator verification (50 samples)"
    $macScript = Join-Path $repoRoot 'src\Executables\GulOS-OSINT-Toolkit\Toggle-MacSpoof.ps1'
    $tok = $null; $pe = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($macScript, [ref]$tok, [ref]$pe)
    $fnAst = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'New-ValidLaaMacAddress' }, $true)
    Assert-True ($null -ne $fnAst) 'Found New-ValidLaaMacAddress function'
    if ($null -ne $fnAst) {
        Invoke-Expression $fnAst.Extent.Text
        $bad = 0
        for ($i = 0; $i -lt 50; $i++) {
            $m = New-ValidLaaMacAddress
            if ($m -notmatch '^[0-9A-F][26AE][0-9A-F]{10}$') { $bad++ }
        }
        Assert-True ($bad -eq 0) 'All 50 random MACs are valid unicast LAA addresses'
        $ouiMac = New-ValidLaaMacAddress -OuiPrefix '001B21'
        Assert-True ($ouiMac -match '^021B21[0-9A-F]{6}$') ("OUI prefix forced to LAA unicast ({0})" -f $ouiMac)
    }

    # 3. Bloatware safety & VPN regex
    Write-Host "`n[3/7] Bloatware safety invariants & VPN exclusion regex"
    $bloatTxt = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\scripts\06-cleanup-bloatware.ps1') -Raw -Encoding ASCII
    Assert-True ($bloatTxt -notmatch 'Remove-Appx(?:Provisioned)?Package[^\r\n]*\*') 'Zero wildcards in Appx removal'
    $tMatch = [regex]::Match($bloatTxt, '(?s)\$targets\s*=\s*@\((.*?)\)')
    Assert-True $tMatch.Success 'Located $targets list in 06-cleanup-bloatware.ps1'
    $tBlock = if ($tMatch.Success) { $tMatch.Groups[1].Value } else { '' }
    foreach ($prot in @('Microsoft.WindowsStore', 'Microsoft.DesktopAppInstaller', 'Microsoft.WindowsTerminal', 'WebView', 'NVIDIA', 'Realtek', 'Intel')) {
        Assert-True ($tBlock -notmatch [regex]::Escape($prot)) ("Protected package '{0}' absent from removal list" -f $prot)
    }
    $commonTxt = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\scripts\common.ps1') -Raw -Encoding ASCII
    $rxM = [regex]::Match($commonTxt, "\`$excludePattern\s*=\s*'([^']+)'")
    Assert-True $rxM.Success 'Loaded VPN/virtual exclusion regex'
    if ($rxM.Success) {
        $pat = $rxM.Groups[1].Value
        Assert-True ('Mullvad' -match $pat -and 'WireGuard Tunnel' -match $pat -and 'vEthernet (WSL)' -match $pat) 'Excludes Mullvad/WireGuard/WSL'
        Assert-True ('Ethernet' -notmatch $pat -and 'Wi-Fi' -notmatch $pat) 'Keeps physical Ethernet/Wi-Fi'
    }

    # 4. Case workspace self-test (UTC + SHA-256 + tamper detection)
    Write-Host "`n[4/7] Case workspace & SHA-256 integrity self-test"
    $caseTmp = Join-Path $tmpRoot 'cases'
    New-Item -ItemType Directory -Path $caseTmp -Force | Out-Null
    & (Join-Path $repoRoot 'src\Executables\GulOS-OSINT-Toolkit\Manage-CaseWorkspace.ps1') -SelfTestDir $caseTmp
    Assert-True ($LASTEXITCODE -eq 0) 'Manage-CaseWorkspace.ps1 -SelfTestDir exits 0'

    # 5. OSINT GUI Toolkit SelfTest & Cyan-Glacier color math
    Write-Host "`n[5/7] OSINT GUI Toolkit SelfTest & color math"
    & (Join-Path $repoRoot 'src\Executables\GulOS-OSINT-Toolkit\GulOS-OSINT-GUI.ps1') -SelfTest
    Assert-True ($LASTEXITCODE -eq 0) 'GulOS-OSINT-GUI.ps1 -SelfTest exits 0'

    $abgrInt = [BitConverter]::ToInt32([byte[]](0x18, 0xE8, 0xF5, 0xFF), 0)
    $abgrHex = ('0x{0:X8}' -f [BitConverter]::ToUInt32([BitConverter]::GetBytes($abgrInt), 0))
    Assert-True ($abgrHex -eq '0xFFF5E818') ("Cyan-Glacier ABGR equals 0xFFF5E818 (got {0})" -f $abgrHex)
    $argbInt = [BitConverter]::ToInt32([byte[]](0xF5, 0xE8, 0x18, 0xC4), 0)
    $argbHex = ('0x{0:X8}' -f [BitConverter]::ToUInt32([BitConverter]::GetBytes($argbInt), 0))
    Assert-True ($argbHex -eq '0xC418E8F5') ("Cyan-Glacier ARGB equals 0xC418E8F5 (got {0})" -f $argbHex)
    foreach ($bf in @((Join-Path $repoRoot 'src\Executables\scripts\07-apply-branding.ps1'), (Join-Path $repoRoot 'src\Executables\GulOS-OSINT-Toolkit\Toggle-Branding.ps1'))) {
        $bTxt = Get-Content -LiteralPath $bf -Raw -Encoding ASCII
        $bm = [regex]::Match($bTxt, '\[byte\[\]\]\$paletteBytes\s*=\s*@\(([^)]+)\)')
        $cnt = if ($bm.Success) { @([regex]::Matches($bm.Groups[1].Value, '0x[0-9A-Fa-f]{2}')).Count } else { 0 }
        Assert-True ($cnt -eq 32) ("{0} defines 32-byte AccentPalette (got {1})" -f (Split-Path $bf -Leaf), $cnt)
    }
    $rbTxt = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\GulOS-OSINT-Toolkit\Restore-Baseline.ps1') -Raw -Encoding ASCII
    Assert-True ($rbTxt -match 'function ConvertTo-RegDWordInt32') 'Restore-Baseline.ps1 defines ConvertTo-RegDWordInt32'
    $ksTxt = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\GulOS-OSINT-Toolkit\Toggle-KillSwitch.ps1') -Raw -Encoding ASCII
    Assert-True ($ksTxt -match 'DefaultOutboundAction\s+Block') 'Toggle-KillSwitch uses WFP-correct DefaultOutboundAction Block'
    Assert-True ($ksTxt -match 'killswitch-state\.json') 'Toggle-KillSwitch saves/restores killswitch-state.json'
    Assert-True ($ksTxt -notmatch '-Action\s+Block') 'Toggle-KillSwitch contains no catch-all -Action Block rule'

    # 6. Build EN & FR .apbx archives & verify integrity
    Write-Host "`n[6/7] End-to-end APBX build & archive checks"
    & (Join-Path $repoRoot 'scripts\build-apbx.ps1') -SkipValidation
    Assert-True ($LASTEXITCODE -eq 0) 'build-apbx.ps1 exits 0'
    $sz = (Get-Command -Name '7z.exe' -ErrorAction Stop).Source
    foreach ($lang in @('EN', 'FR')) {
        $apbx = Join-Path $repoRoot ("dist\GulOS-OSINT-0.2.0-{0}.apbx" -f $lang)
        & $sz t -pmalte $apbx | Out-Null
        Assert-True ($LASTEXITCODE -eq 0) ("7z integrity OK for {0}" -f $lang)
        $list = (& $sz l -pmalte $apbx) -join "`n"
        foreach ($mh in @('playbook.conf', 'playbook.png', 'Configuration\main.yml', 'Configuration\custom.yml', 'Executables\GulOS-OSINT-Assets\icon.ico', 'Executables\GulOS-OSINT-Assets\wallpaper.png', 'Executables\GulOS-OSINT-Assets\wallpaper-2560x1440.jpg', 'Executables\GulOS-OSINT-Assets\wallpaper-3840x2160.jpg', 'Executables\GulOS-OSINT-Assets\wallpaper-3440x1440.jpg', 'Executables\GulOS-OSINT-Assets\wallpaper-5120x1440.jpg', 'Executables\GulOS-OSINT-Assets\lockscreen.png', 'Executables\GulOS-OSINT-Assets\lockscreen-2560x1440.jpg', 'Executables\GulOS-OSINT-Assets\lockscreen-3840x2160.jpg', 'Executables\GulOS-OSINT-Assets\lockscreen-3440x1440.jpg', 'Executables\GulOS-OSINT-Assets\lockscreen-5120x1440.jpg', 'Executables\GulOS-OSINT-Assets\theme.json', 'Executables\GulOS-OSINT-Assets\lang.txt', 'Executables\scripts\07-apply-branding.ps1', 'Executables\GulOS-OSINT-Toolkit\Check-Drift.ps1', 'Executables\GulOS-OSINT-Toolkit\Manage-Apps.ps1',             'Executables\GulOS-OSINT-Toolkit\GulOS-OSINT-GUI.ps1',
            'Executables\GulOS-OSINT-Toolkit\Toolkit-Dialogs.ps1',
            'Executables\GulOS-OSINT-Toolkit\Launch-OSINT-Toolkit.vbs',
            'Executables\GulOS-OSINT-Toolkit\docs\help-fr.html',
            'Executables\GulOS-OSINT-Toolkit\docs\help-en.html',
            'Executables\GulOS-OSINT-Toolkit\Toggle-Branding.ps1', 'Executables\GulOS-OSINT-Toolkit\Toggle-MacSpoof.ps1', 'Executables\GulOS-OSINT-Toolkit\Toggle-KillSwitch.ps1')) {
            Assert-True ($list -match [regex]::Escape($mh)) ("{0} contains {1}" -f $lang, $mh)
        }
        Assert-True ($list -notmatch 'playbook\.conf\.template') ("{0} excludes template" -f $lang)
        Assert-True ($list -notmatch '\\raw\\') ("{0} excludes \raw\" -f $lang)
        Assert-True ($list -notmatch '\\proposals\\') ("{0} excludes \proposals\" -f $lang)

        $ext = Join-Path $tmpRoot ("ext-{0}" -f $lang)
        New-Item -ItemType Directory -Path $ext -Force | Out-Null
        & $sz e -y -pmalte "-o$ext" $apbx 'playbook.conf' 'Executables\GulOS-OSINT-Assets\lang.txt' | Out-Null
        Assert-True (((Get-Content -LiteralPath (Join-Path $ext 'lang.txt') -Raw).Trim()) -eq $lang.ToLowerInvariant()) ("{0} lang.txt matches" -f $lang)
        $cb = [System.IO.File]::ReadAllBytes((Join-Path $ext 'playbook.conf'))
        Assert-True (-not ($cb.Length -ge 3 -and $cb[0] -eq 0xEF -and $cb[1] -eq 0xBB -and $cb[2] -eq 0xBF)) ("{0} playbook.conf UTF-8 no-BOM" -f $lang)
        $ct = [System.Text.Encoding]::UTF8.GetString($cb)
        $xd = New-Object System.Xml.XmlDocument; $xd.LoadXml($ct)
        $builds = @($xd.Playbook.SupportedBuilds.string)
        $reqs = @($xd.Playbook.Requirements.Requirement)
        Assert-True (($builds -contains '26100') -and ($builds -contains '26200') -and ($builds -contains '26300')) ("{0} supports 26100/26200/26300" -f $lang)
        Assert-True (($reqs -contains 'DefenderToggled') -and ($reqs -contains 'NoPendingUpdates')) ("{0} requires DefenderToggled & NoPendingUpdates" -f $lang)
    }

    # 7. Offline OPSEC audit JSON contract
    Write-Host "`n[7/7] Offline OPSEC audit JSON contract"
    $opJson = Join-Path $tmpRoot 'opsec.json'
    & (Join-Path $repoRoot 'scripts\audit-opsec.ps1') -OutputPath $opJson -Quiet -NoPrompt
    Assert-True ($LASTEXITCODE -eq 0) 'audit-opsec.ps1 exits 0'
    $obj = Get-Content -LiteralPath $opJson -Raw | ConvertFrom-Json
    foreach ($p in @('Timestamp', 'OS', 'VirtualMachine', 'BitLocker', 'Security', 'Opsec', 'ListeningPorts', 'Performance')) {
        Assert-True (@($obj.PSObject.Properties.Name) -contains $p) ("opsec.json contains '{0}'" -f $p)
    }
    Assert-True ($null -eq $obj.Opsec.OnlineCheck) 'Offline audit performed zero online check'
    & (Join-Path $repoRoot 'src\Executables\GulOS-OSINT-Toolkit\Check-Drift.ps1') -CheckOnly -Quiet
    Assert-True ($LASTEXITCODE -eq 0) 'Check-Drift.ps1 -CheckOnly exits 0'

    # Taskbar "End task" invariants
    $svcYml = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Configuration\tweaks\06-bloatware-services\main.yml') -Raw -Encoding UTF8
    Assert-True ($svcYml -match "TaskbarEndTask.*option:\s*'ui-taskbar-end-task'") '06-bloatware-services defines TaskbarEndTask under ui-taskbar-end-task'
    $pfTxt = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\scripts\00-preflight-backup.ps1') -Raw -Encoding ASCII
    Assert-True ($pfTxt -match 'TaskbarEndTask') '00-preflight-backup.ps1 backs up TaskbarEndTask'
    Assert-True ($rbTxt -match 'TaskbarEndTask') 'Restore-Baseline.ps1 restores TaskbarEndTask'
    Assert-True ($pfTxt -match 'ConvertTo-Json -InputObject @\(\$dnsBackup\)') '00-preflight-backup.ps1 uses ConvertTo-Json -InputObject for dns.json'
    Assert-True ($pfTxt -match 'ConvertTo-Json -InputObject @\(\$macBackup\)') '00-preflight-backup.ps1 uses ConvertTo-Json -InputObject for mac.json'
    Assert-True ($pfTxt -match 'ConvertTo-Json -InputObject @\(\$np\)') '00-preflight-backup.ps1 uses ConvertTo-Json -InputObject for netprofiles.json'
    $piTxt = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\scripts\07-postinstall.ps1') -Raw -Encoding ASCII
    Assert-True ($piTxt -match 'UTF8Encoding') '07-postinstall.ps1 writes install-report.txt as UTF-8'
    Assert-True ($piTxt -match 'wscript\.exe' -and $piTxt -match 'Launch-OSINT-Toolkit\.vbs') '07-postinstall.ps1 creates silent NoConsole VBS shortcut'
    Assert-True ($piTxt -match 'WScript\.Shell' -and $piTxt -match 'CreateShortcut' -and $piTxt -match 'CommonDesktopDirectory') '07-postinstall.ps1 creates Desktop shortcut'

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
    $bt = $null; $bp = $null
    $bAst = [System.Management.Automation.Language.Parser]::ParseFile($brandPath, [ref]$bt, [ref]$bp)
    $resFn = $bAst.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Resolve-OsintVisualAsset' }, $true)
    Assert-True ($null -ne $resFn) 'Resolve-OsintVisualAsset found in 07-apply-branding.ps1'
    if ($null -ne $resFn) {
        Invoke-Expression $resFn.Extent.Text
        $assetsReal = Join-Path $repoRoot 'src\Executables\GulOS-OSINT-Assets'
        foreach ($rc in @(
            @{ W = 1920; H = 1080; Exp = 'FHD' },
            @{ W = 2560; H = 1440; Exp = '2K' },
            @{ W = 3840; H = 2160; Exp = '4K' },
            @{ W = 3440; H = 1440; Exp = 'Wide' },
            @{ W = 5120; H = 1440; Exp = 'UltraWide' }
        )) {
            $got = Resolve-OsintVisualAsset -AssetsDir $assetsReal -Kind 'wallpaper' -Preset 'Auto' -ScreenWidth $rc.W -ScreenHeight $rc.H
            Assert-True ($got.Preset -eq $rc.Exp) ("Auto resolution {0}x{1} -> {2} (got {3})" -f $rc.W, $rc.H, $rc.Exp, $got.Preset)
        }
    }
    $adaptFn = $bAst.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Ensure-AdaptedVisualAsset' }, $true)
    Assert-True ($null -ne $adaptFn) 'Ensure-AdaptedVisualAsset found in 07-apply-branding.ps1'
    if ($null -ne $resFn -and $null -ne $adaptFn) {
        Invoke-Expression $adaptFn.Extent.Text
        $assetsReal = Join-Path $repoRoot 'src\Executables\GulOS-OSINT-Assets'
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
    $brandToggleTxt = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\GulOS-OSINT-Toolkit\Toggle-Branding.ps1') -Raw -Encoding ASCII
    Assert-True ($brandApplyTxt -match "\`$monKind\s*=\s*if\s*\(\`$isPrimary\)\s*\{\s*'wallpaper'\s*\}\s*else\s*\{\s*'lockscreen'\s*\}") '07-apply-branding.ps1 sets wallpaper on primary and lockscreen on secondaries'
    Assert-True ($brandToggleTxt -match "\`$monKind\s*=\s*if\s*\(\`$isPrimary\)\s*\{\s*'wallpaper'\s*\}\s*else\s*\{\s*'lockscreen'\s*\}") 'Toggle-Branding.ps1 sets wallpaper on primary and lockscreen on secondaries'
    $compatTasksTxt = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\scripts\01-telemetry-compat-tasks.ps1') -Raw -Encoding ASCII
    $widgetsTxt = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\scripts\01-disable-widgets.ps1') -Raw -Encoding ASCII
    $driftTxt = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\GulOS-OSINT-Toolkit\Check-Drift.ps1') -Raw -Encoding ASCII
    $postYmlTxt = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Configuration\tweaks\07-postinstall\main.yml') -Raw -Encoding UTF8
    Assert-True ($compatTasksTxt -match 'Microsoft Compatibility Appraiser' -and $compatTasksTxt -match 'ProgramDataUpdater') '01-telemetry-compat-tasks.ps1 handles legacy 26H2 AppCompat tasks'
    Assert-True ($widgetsTxt -match 'TaskbarDa' -and $widgetsTxt -notmatch 'Set-Service[^\r\n]*UCPD') '01-disable-widgets.ps1 sets TaskbarDa without touching UCPD'
    Assert-True ($driftTxt -match 'TaskbarDa' -and $driftTxt -notmatch 'AllowNewsAndInterests') 'Check-Drift.ps1 tracks TaskbarDa instead of AllowNewsAndInterests'
    Assert-True ($postYmlTxt -match '-Mode Wallpaper[\s\S]{0,120}runas:\s*currentUserElevated') '07-postinstall runs -Mode Wallpaper with currentUserElevated'

    # v0.2.0 OSINT suite, bloatware order & Manage-Apps checks
    Assert-True ($bloatTxt.IndexOf('Remove-AppxProvisionedPackage') -lt $bloatTxt.IndexOf('Remove-AppxPackage -Package')) '06-cleanup-bloatware removes provisioned packages before user packages'
    $toolsTxt = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\scripts\04-install-tools.ps1') -Raw -Encoding ASCII
    foreach ($tid in @('IDRIX.VeraCrypt', 'GnuPG.Gpg4win', 'jqlang.jq', 'BurntSushi.ripgrep.MSVC', 'MHNexus.HxD', 'WinMerge.WinMerge', 'Proton.ProtonVPN')) {
        Assert-True ($toolsTxt -match [regex]::Escape($tid)) ("04-install-tools.ps1 includes '{0}'" -f $tid)
    }
    & (Join-Path $repoRoot 'src\Executables\GulOS-OSINT-Toolkit\Manage-Apps.ps1') -ListOnly | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'Manage-Apps.ps1 -ListOnly exits 0'
    foreach ($tok in @('GuloLab/CROW', 'SHA256SUMS.txt', 'Get-FileHash', '/VERYSILENT')) {
        Assert-True ($toolsTxt -match [regex]::Escape($tok)) ("04-install-tools.ps1 includes '{0}'" -f $tok)
    }
    $commonSrc = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\scripts\common.ps1') -Raw -Encoding ASCII
    Assert-True ($commonSrc -match "'--source', 'winget'") 'common.ps1 pins winget installs to --source winget'
    foreach ($ymlRel in @('src\Configuration\tweaks\04-browsers-compartment\browsers.yml', 'src\Configuration\tweaks\05-osint-suite\main.yml')) {
        $yt = Get-Content -LiteralPath (Join-Path $repoRoot $ymlRel) -Raw -Encoding UTF8
        Assert-True ($yt -match 'runas:\s*currentUserElevated') ("{0} runs software installers with currentUserElevated" -f $ymlRel)
    }

    # Live-VM regression checks: user env repair, DoH DNS verification/rollback, spinner stripping, execution order
    Assert-True ($commonSrc -match 'function Repair-CurrentUserEnvironment') 'common.ps1 defines Repair-CurrentUserEnvironment'
    Assert-True ($toolsTxt -match 'Repair-CurrentUserEnvironment') '04-install-tools.ps1 calls Repair-CurrentUserEnvironment'
    $netSrc = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\scripts\03-network-opsec.ps1') -Raw -Encoding ASCII
    Assert-True ($netSrc -match 'Resolve-DnsName' -and $netSrc -match '-ResetServerAddresses') '03-network-opsec.ps1 verifies DNS and rolls back with -ResetServerAddresses'
    $ct2 = $null; $cp2 = $null
    $cAst = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'src\Executables\scripts\common.ps1'), [ref]$ct2, [ref]$cp2)
    $fmtFn = $cAst.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Format-WingetSnippet' }, $true)
    Assert-True ($null -ne $fmtFn) 'Format-WingetSnippet found in common.ps1'
    if ($null -ne $fmtFn) {
        Invoke-Expression $fmtFn.Extent.Text
        $snippet = Format-WingetSnippet -Lines @('-', '\', '|', '/', 'Failed when opening source(s)')
        Assert-True ($snippet -eq 'Failed when opening source(s)') ("Format-WingetSnippet strips spinner noise (got '{0}')" -f $snippet)
    }
    $mainYml = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Configuration\main.yml') -Raw -Encoding UTF8
    $idxBrowsers = $mainYml.IndexOf('tweaks\04-browsers-compartment\main.yml')
    $idxTools = $mainYml.IndexOf('tweaks\05-osint-suite\main.yml')
    $idxNet = $mainYml.IndexOf('tweaks\03-network-opsec\main.yml')
    Assert-True ($idxBrowsers -ge 0 -and $idxTools -gt $idxBrowsers -and $idxNet -gt $idxTools) 'main.yml runs browsers and OSINT suite before network hardening'

    # PowerShell 5.1 ConvertFrom-Json array unwrapping regression checks
    $dt3 = $null; $dp3 = $null
    $dAst = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'src\Executables\GulOS-OSINT-Toolkit\Toolkit-Dialogs.ps1'), [ref]$dt3, [ref]$dp3)
    $arrFn = $dAst.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'ConvertFrom-JsonArray' }, $true)
    Assert-True ($null -ne $arrFn) 'ConvertFrom-JsonArray found in Toolkit-Dialogs.ps1'
    if ($null -ne $arrFn) {
        Invoke-Expression $arrFn.Extent.Text
        $rEmpty = @(ConvertFrom-JsonArray -Json '[]')
        $rOne = @(ConvertFrom-JsonArray -Json '["Mullvad"]')
        $rTwo = @(ConvertFrom-JsonArray -Json '["Mullvad","Tor"]')
        $rObj = @(ConvertFrom-JsonArray -Json '{"Name":"Eth0"}')
        Assert-True ($rEmpty.Count -eq 0) ("ConvertFrom-JsonArray handles '[]' (count={0})" -f $rEmpty.Count)
        Assert-True ($rOne.Count -eq 1 -and $rOne[0] -eq 'Mullvad') ("ConvertFrom-JsonArray handles single-item array (count={0})" -f $rOne.Count)
        Assert-True ($rTwo.Count -eq 2 -and $rTwo[0] -eq 'Mullvad' -and $rTwo[1] -eq 'Tor') ("ConvertFrom-JsonArray handles multi-item array (count={0})" -f $rTwo.Count)
        Assert-True ($rObj.Count -eq 1 -and $rObj[0].Name -eq 'Eth0') ("ConvertFrom-JsonArray handles single object (count={0})" -f $rObj.Count)
    }
    $wrappedHits = @(Get-ChildItem -Path (Join-Path $repoRoot 'src') -Filter '*.ps1' -Recurse | Where-Object {
        [IO.File]::ReadAllText($_.FullName) -match '@\([^\r\n]*ConvertFrom-Json\b'
    } | ForEach-Object { $_.Name })
    Assert-True ($wrappedHits.Count -eq 0) ("No @(... ConvertFrom-Json) double-wrap in osint/src (offenders: {0})" -f ($wrappedHits -join ', '))
} finally {
    if (Test-Path -LiteralPath $tmpRoot) { Remove-Item -LiteralPath $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue }
}

Write-Host ''
if ($failures.Count -gt 0) {
    Write-Host ("TESTS FAILED: {0} failure(s)." -f $failures.Count) -ForegroundColor Red
    exit 1
}
Write-Host 'ALL TESTS PASSED: 0 failures.' -ForegroundColor Green
exit 0
