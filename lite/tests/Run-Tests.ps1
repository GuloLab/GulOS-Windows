# GulOS Lite - Automated Non-Destructive Test Suite (PowerShell 5.1)
# Makes zero persistent changes to the host OS. Includes direct AME Wizard 0.8.4 deserialization.

$ErrorActionPreference = 'Stop'
$testsDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
$repoRoot = Split-Path -Path $testsDir -Parent
$failures = New-Object System.Collections.Generic.List[string]

function Assert-True {
    param([bool]$Condition, [string]$Message)
    if ($Condition) {
        Write-Host ("  [PASS] {0}" -f $Message) -ForegroundColor Green
    } else {
        Write-Host ("  [FAIL] {0}" -f $Message) -ForegroundColor Red
        $failures.Add($Message) | Out-Null
    }
}

Write-Host '============================================================' -ForegroundColor Cyan
Write-Host '  GulOS Lite - Automated Test Suite' -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor Cyan

$tmpRoot = Join-Path ([IO.Path]::GetTempPath()) ("GulOS-Lite-Tests-{0}" -f [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmpRoot -Force | Out-Null

try {
    # Group 1: Repository validation
    Write-Host "`n[1/7] Repository validation (validate-playbook.ps1)"
    & (Join-Path $repoRoot 'scripts\validate-playbook.ps1') -RepoRoot $repoRoot
    Assert-True ($LASTEXITCODE -eq 0) 'validate-playbook.ps1 exits with code 0'

    # Group 2: Mint/Emerald color & DWord conversion math
    Write-Host "`n[2/7] Mint/Emerald color & REG_DWORD conversion math"
    $abgrInt = [BitConverter]::ToInt32([byte[]](0x34, 0xD3, 0x99, 0xFF), 0)
    $abgrHex = ('0x{0:X8}' -f [BitConverter]::ToUInt32([BitConverter]::GetBytes($abgrInt), 0))
    Assert-True ($abgrHex -eq '0xFF99D334') ("Mint/Emerald #34D399 ABGR equals 0xFF99D334 (got {0})" -f $abgrHex)

    $argbInt = [BitConverter]::ToInt32([byte[]](0x99, 0xD3, 0x34, 0xC4), 0)
    $argbHex = ('0x{0:X8}' -f [BitConverter]::ToUInt32([BitConverter]::GetBytes($argbInt), 0))
    Assert-True ($argbHex -eq '0xC434D399') ("Mint/Emerald Colorization ARGB equals 0xC434D399 (got {0})" -f $argbHex)

    foreach ($brandFile in @(
        (Join-Path $repoRoot 'src\Executables\scripts\07-apply-branding.ps1'),
        (Join-Path $repoRoot 'src\Executables\GulOS-Lite-Toolkit\Toggle-Branding.ps1')
    )) {
        $text = Get-Content -LiteralPath $brandFile -Raw -Encoding ASCII
        $m = [regex]::Match($text, '\[byte\[\]\]\$paletteBytes\s*=\s*@\(([^)]+)\)')
        $hexBytes = if ($m.Success) { @([regex]::Matches($m.Groups[1].Value, '0x[0-9A-Fa-f]{2}')) } else { @() }
        Assert-True ($hexBytes.Count -eq 32) ("{0} defines 32-byte AccentPalette (got {1})" -f (Split-Path $brandFile -Leaf), $hexBytes.Count)
    }

    $restorePath = Join-Path $repoRoot 'src\Executables\GulOS-Lite-Toolkit\Restore-Baseline.ps1'
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($restorePath, [ref]$null, [ref]$null)
    $funcAst = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'ConvertTo-RegDWordInt32' }, $true)
    Assert-True ($null -ne $funcAst) 'ConvertTo-RegDWordInt32 found in Restore-Baseline.ps1'
    if ($null -ne $funcAst) {
        Invoke-Expression $funcAst.Extent.Text
        foreach ($tc in @(
            @{ In = 0; ExpectedU32 = [uint32]0 },
            @{ In = 4288271156L; ExpectedU32 = [uint32]4288271156 },
            @{ In = -6696140; ExpectedU32 = [uint32]4288271156 }
        )) {
            $res = ConvertTo-RegDWordInt32 -Value $tc.In
            $u32 = [BitConverter]::ToUInt32([BitConverter]::GetBytes($res), 0)
            Assert-True ($res -is [int] -and $u32 -eq $tc.ExpectedU32) ("ConvertTo-RegDWordInt32({0}) -> u32={1}" -f $tc.In, $u32)
        }
    }

    # Group 3: Zero-compromise security & bloatware invariants
    Write-Host "`n[3/7] Zero-compromise security & bloatware invariants"
    $allConfAndScripts = @(Get-ChildItem -Path (Join-Path $repoRoot 'src') -Recurse -File -Include '*.yml', '*.ps1')
    $secViolations = @()
    foreach ($f in $allConfAndScripts) {
        $raw = [IO.File]::ReadAllText($f.FullName)
        if ($raw -match 'DisableAntiSpyware|DisableRealtimeMonitoring[^\r\n]*\$true|Set-NetFirewallProfile[^\r\n]*-Enabled\s+False|EnableLUA[''"]?\s*,?\s*data:\s*[''"]?0|EnableVirtualizationBasedSecurity[^\r\n]*data:\s*[''"]?0|HypervisorEnforcedCodeIntegrity[^\r\n]*data:\s*[''"]?0|Set-Service[^\r\n]*UCPD|Disable-Service[^\r\n]*(WinDefend|mpssvc)') {
            $secViolations += $f.Name
        }
    }
    Assert-True ($secViolations.Count -eq 0) ("Zero security weakening across all YAML/PS1 files (violations: {0})" -f ($secViolations -join ', '))

    $bloatText = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\scripts\04-remove-bloatware.ps1') -Raw -Encoding ASCII
    Assert-True ($bloatText -notmatch 'Remove-Appx(?:Provisioned)?Package[^\r\n]*\*') 'No wildcards in Appx removal'
    Assert-True ($bloatText.IndexOf('Remove-AppxProvisionedPackage') -lt $bloatText.IndexOf('Remove-AppxPackage -Package')) 'Provisioned packages removed before user packages'
    $listBlock = [regex]::Match($bloatText, '(?s)\$packageLists\s*=\s*@\{(.*?)\n\}').Groups[1].Value
    foreach ($prot in @('Microsoft.WindowsStore', 'Microsoft.DesktopAppInstaller', 'Microsoft.WindowsTerminal', 'Microsoft.WindowsCalculator', 'Microsoft.Windows.Photos', 'Microsoft.Paint', 'Microsoft.ScreenSketch', 'WebView', 'NVIDIA', 'Realtek', 'Intel', 'AMD')) {
        Assert-True ($listBlock -notmatch [regex]::Escape($prot)) ("Protected package '{0}' absent from removal list" -f $prot)
    }
    foreach ($dual in @('Microsoft.549981C3F5F10', 'Microsoft.Microsoft3DViewer', 'MicrosoftWindows.CrossDevice', 'Microsoft.PowerAutomateDesktop')) {
        Assert-True ($bloatText -match [regex]::Escape($dual)) ("Win10/Win11 bloat target included: '{0}'" -f $dual)
    }

    # Group 4: Network / VPN regex & winget helpers
    Write-Host "`n[4/7] VPN exclusion regex, DoH rollback & winget helpers"
    $commonText = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\scripts\common.ps1') -Raw -Encoding ASCII
    $pat = [regex]::Match($commonText, "\`$excludePattern\s*=\s*'([^']+)'").Groups[1].Value
    Assert-True (-not [string]::IsNullOrEmpty($pat)) 'Loaded $excludePattern from common.ps1'
    foreach ($ex in @('WireGuard Tunnel', 'Tailscale', 'vEthernet (WSL)', 'OpenVPN TAP', 'NordLynx', 'ProtonVPN', 'VMware Network Adapter VMnet8')) {
        Assert-True ($ex -match $pat) ("Excluded VPN/virtual adapter: '{0}'" -f $ex)
    }
    foreach ($kp in @('Ethernet', 'Wi-Fi', 'Intel(R) Ethernet Controller I225-V')) {
        Assert-True ($kp -notmatch $pat) ("Kept physical adapter: '{0}'" -f $kp)
    }
    $dohText = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\scripts\02-configure-doh.ps1') -Raw -Encoding ASCII
    Assert-True ($dohText -match 'Resolve-DnsName' -and $dohText -match '-ResetServerAddresses' -and $dohText -match '22000') '02-configure-doh.ps1 handles Win10/11, DNS probe and DHCP rollback'

    $cAst = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $repoRoot 'src\Executables\scripts\common.ps1'), [ref]$null, [ref]$null)
    $fmtFn = $cAst.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Format-WingetSnippet' }, $true)
    Invoke-Expression $fmtFn.Extent.Text
    Assert-True ((Format-WingetSnippet -Lines @('-', '\', '|', 'Download ok')) -eq 'Download ok') 'Format-WingetSnippet strips spinner noise'

    # Group 5: End-to-end APBX build, integrity & AME Wizard 0.8.4 direct deserialization
    Write-Host "`n[5/7] APBX build, integrity & AME Wizard 0.8.4 deserialization"
    & (Join-Path $repoRoot 'scripts\build-apbx.ps1') -SkipValidation
    Assert-True ($LASTEXITCODE -eq 0) 'build-apbx.ps1 exits with code 0'

    $sevenZip = (Get-Command -Name '7z.exe' -ErrorAction Stop).Source
    $version = ([xml](Get-Content -LiteralPath (Join-Path $repoRoot 'src\playbook.conf.template') -Raw -Encoding UTF8)).Playbook.Version
    & (Join-Path $repoRoot 'scripts\check-release.ps1') -Tag 'v0.0.0' 6>$null
    Assert-True ($LASTEXITCODE -eq 1) 'check-release.ps1 rejects mismatched tag'
    & (Join-Path $repoRoot 'scripts\check-release.ps1') -Tag ("v{0}" -f $version) 6>$null
    Assert-True ($LASTEXITCODE -eq 0) ("check-release.ps1 accepts v{0}" -f $version)

    $ameExe = Join-Path (Split-Path -Path $repoRoot -Parent) 'tools\AME-Wizard\AME-Beta-v0.8.4.exe'
    $ameExt = Join-Path $tmpRoot 'ame-bin'
    $hasAmeExe = Test-Path -LiteralPath $ameExe
    if ($hasAmeExe) {
        New-Item -ItemType Directory -Path $ameExt -Force | Out-Null
        $exeAsm = [Reflection.Assembly]::LoadFile($ameExe)
        $prefix = 'TrustedUninstaller.GUI.resources.WizardFiles.'
        foreach ($rn in $exeAsm.GetManifestResourceNames()) {
            if ($rn.StartsWith($prefix) -and $rn.EndsWith('.dll')) {
                $dllName = $rn.Substring($prefix.Length)
                $outDll = Join-Path $ameExt $dllName
                $stream = $exeAsm.GetManifestResourceStream($rn)
                if ($null -ne $stream) {
                    $fs = [IO.File]::Create($outDll)
                    try { $stream.CopyTo($fs) } finally { $fs.Close(); $stream.Dispose() }
                }
            }
        }
    }

    foreach ($lang in @('EN', 'FR')) {
        $apbx = Join-Path $repoRoot ("dist\GulOS-Lite-{0}-{1}.apbx" -f $version, $lang)
        Assert-True (Test-Path -LiteralPath $apbx) ("Archive exists: {0}" -f (Split-Path $apbx -Leaf))
        & $sevenZip t -pmalte $apbx | Out-Null
        Assert-True ($LASTEXITCODE -eq 0) ("7z integrity test passed for {0}" -f $lang)

        $extDir = Join-Path $tmpRoot ("pb-{0}" -f $lang)
        New-Item -ItemType Directory -Path $extDir -Force | Out-Null
        & $sevenZip x -y -pmalte "-o$extDir" $apbx | Out-Null
        Assert-True ((Get-Content -LiteralPath (Join-Path $extDir 'Executables\GulOS-Lite-Toolkit\version.txt') -Raw).Trim() -eq $version) ("{0} version.txt equals {1}" -f $lang, $version)
        Assert-True ((Get-Content -LiteralPath (Join-Path $extDir 'Executables\GulOS-Lite-Assets\lang.txt') -Raw).Trim() -eq $lang.ToLowerInvariant()) ("{0} lang.txt matches locale" -f $lang)

        $confBytes = [IO.File]::ReadAllBytes((Join-Path $extDir 'playbook.conf'))
        Assert-True (-not ($confBytes.Length -ge 3 -and $confBytes[0] -eq 0xEF -and $confBytes[1] -eq 0xBB -and $confBytes[2] -eq 0xBF)) ("{0} playbook.conf is UTF-8 without BOM" -f $lang)
        $confXml = [xml][Text.Encoding]::UTF8.GetString($confBytes)
        $builds = @($confXml.Playbook.SupportedBuilds.string)
        foreach ($b in @('19045', '22621', '22631', '26100', '26200', '26300')) {
            Assert-True ($builds -contains $b) ("{0} playbook.conf supports build {1}" -f $lang, $b)
        }

        if ($hasAmeExe -and (Test-Path -LiteralPath (Join-Path $ameExt 'TrustedUninstaller.Shared.dll'))) {
            $ameCheckScript = Join-Path $tmpRoot 'ame-check.ps1'
            @"
param([string]`$BinDir, [string]`$PbDir)
`$ErrorActionPreference = 'Stop'
`$script:AmeInResolve = `$false
[AppDomain]::CurrentDomain.add_AssemblyResolve({
    param(`$s, `$a)
    if (`$script:AmeInResolve) { return `$null }
    `$shortName = (`$a.Name -split ',')[0]
    if (`$shortName.EndsWith('.resources')) { return `$null }
    `$cand = Join-Path `$BinDir (`$shortName + '.dll')
    if (-not (Test-Path -LiteralPath `$cand)) { return `$null }
    `$script:AmeInResolve = `$true
    try { return [Reflection.Assembly]::LoadFrom(`$cand) } finally { `$script:AmeInResolve = `$false }
})
`$null = [Reflection.Assembly]::LoadFrom((Join-Path `$BinDir 'TrustedUninstaller.Shared.dll'))
`$pb = [TrustedUninstaller.Shared.AmeliorationUtil]::DeserializePlaybook(`$PbDir)
if (`$null -eq `$pb -or `$pb.Name -ne 'GulOS Lite') { exit 2 }
exit 0
"@ | Set-Content -LiteralPath $ameCheckScript -Encoding ASCII
            & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $ameCheckScript -BinDir $ameExt -PbDir $extDir
            Assert-True ($LASTEXITCODE -eq 0) ("AME Wizard 0.8.4 DeserializePlaybook succeeded for {0}" -f $lang)
        } else {
            Write-Host ("  [SKIP] AME 0.8.4 DLL deserialization skipped for {0} (binary unavailable)" -f $lang) -ForegroundColor DarkGray
        }
    }

    # Group 6: GUI SelfTest, read-only scripts & multi-resolution branding
    Write-Host "`n[6/7] GUI SelfTest, read-only Toolkit checks & branding assets"
    & powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repoRoot 'src\Executables\GulOS-Lite-Toolkit\GulOS-Lite-GUI.ps1') -SelfTest
    Assert-True ($LASTEXITCODE -eq 0) 'GulOS-Lite-GUI.ps1 -SelfTest exits with code 0'

    $auditJson = Join-Path $tmpRoot 'audit.json'
    & (Join-Path $repoRoot 'scripts\audit-system.ps1') -OutputPath $auditJson -Quiet -NoPrompt
    Assert-True ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $auditJson)) 'audit-system.ps1 created audit.json'
    $auditObj = Get-Content -LiteralPath $auditJson -Raw | ConvertFrom-Json
    foreach ($p in @('Timestamp', 'OS', 'Security', 'Privacy', 'WindowsUpdate', 'Storage', 'Performance', 'Services', 'Tasks')) {
        Assert-True (@($auditObj.PSObject.Properties.Name) -contains $p) ("audit.json has property '{0}'" -f $p)
    }

    & (Join-Path $repoRoot 'src\Executables\GulOS-Lite-Toolkit\Check-Drift.ps1') -CheckOnly -Quiet
    Assert-True ($LASTEXITCODE -eq 0) 'Check-Drift.ps1 -CheckOnly exits with code 0'
    & (Join-Path $repoRoot 'src\Executables\GulOS-Lite-Toolkit\Manage-Apps.ps1') -ListOnly | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'Manage-Apps.ps1 -ListOnly exits with code 0'
    & (Join-Path $repoRoot 'src\Executables\GulOS-Lite-Toolkit\Manage-Storage.ps1') -StatusOnly | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'Manage-Storage.ps1 -StatusOnly exits with code 0'
    & (Join-Path $repoRoot 'src\Executables\GulOS-Lite-Toolkit\Toggle-Services.ps1') -StatusOnly | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'Toggle-Services.ps1 -StatusOnly exits with code 0'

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
            Assert-True $okDim ("{0}-{1}.png exact dimensions" -f $kd, $sz)
        }
    }

    . (Join-Path $repoRoot 'src\Executables\GulOS-Lite-Toolkit\Visual-Assets.ps1')
    $assetsReal = Join-Path $repoRoot 'src\Executables\GulOS-Lite-Assets'
    $wpOut = Join-Path $tmpRoot 'wp-adapt'
    $exactRes = Ensure-AdaptedVisualAsset -AssetsDir $assetsReal -Kind 'wallpaper' -Preset 'Auto' -ScreenWidth 3440 -ScreenHeight 1440 -OutputDir $wpOut
    Assert-True ($exactRes.FileName -eq 'wallpaper-3440x1440.jpg' -and -not (Test-Path -LiteralPath (Join-Path $wpOut 'wallpaper-adapted-3440x1440.jpg'))) 'Ensure-AdaptedVisualAsset reuses exact 3440x1440 asset'
    $adaptRes = Ensure-AdaptedVisualAsset -AssetsDir $assetsReal -Kind 'lockscreen' -Preset 'Auto' -ScreenWidth 2560 -ScreenHeight 1600 -OutputDir $wpOut
    $dimOk = $false
    if (Test-Path -LiteralPath $adaptRes.Path) {
        $aim = [System.Drawing.Image]::FromFile($adaptRes.Path)
        $dimOk = ($aim.Width -eq 2560 -and $aim.Height -eq 1600)
        $aim.Dispose()
    }
    Assert-True ($adaptRes.FileName -eq 'lockscreen-adapted-2560x1600.jpg' -and $dimOk) 'Ensure-AdaptedVisualAsset adapts 2560x1600 lockscreen cleanly'

    $bApply = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\scripts\07-apply-branding.ps1') -Raw -Encoding ASCII
    $bToggle = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\GulOS-Lite-Toolkit\Toggle-Branding.ps1') -Raw -Encoding ASCII
    Assert-True ($bApply -match "\`$monKind\s*=\s*if\s*\(\`$isPrimary\)\s*\{\s*'wallpaper'\s*\}\s*else\s*\{\s*'lockscreen'\s*\}") '07-apply-branding.ps1 sets primary=wallpaper / secondary=lockscreen'
    Assert-True ($bToggle -match "\`$monKind\s*=\s*if\s*\(\`$isPrimary\)\s*\{\s*'wallpaper'\s*\}\s*else\s*\{\s*'lockscreen'\s*\}") 'Toggle-Branding.ps1 sets primary=wallpaper / secondary=lockscreen'

    $piText = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\scripts\08-postinstall.ps1') -Raw -Encoding ASCII
    Assert-True ($piText -match 'WScript\.Shell' -and $piText -match 'CommonDesktopDirectory' -and $piText -match 'Launch-Lite-Toolkit\.vbs') '08-postinstall.ps1 creates silent Desktop & Start Menu shortcuts'

    $guiTxt = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\GulOS-Lite-Toolkit\GulOS-Lite-GUI.ps1') -Raw -Encoding ASCII
    $dlgTxt = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Executables\GulOS-Lite-Toolkit\Toolkit-Dialogs.ps1') -Raw -Encoding ASCII
    Assert-True ($guiTxt -match 'BtnElevate' -and $dlgTxt -match 'Confirm-ModalAction' -and $dlgTxt -match 'TargetType="ComboBox"') 'GUI/Dialogs include BtnElevate, Confirm-ModalAction and dark ComboBox'

    # Group 7: Restore & coverage tests
    Write-Host "`n[7/7] Backup, restore coverage & ASCII invariants"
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
}
Write-Host 'ALL TESTS PASSED: 0 failures.' -ForegroundColor Green
exit 0
