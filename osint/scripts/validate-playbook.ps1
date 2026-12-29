# GulOS OSINT - Repository Validator (PowerShell 5.1, pure ASCII)

param([string]$RepoRoot = '')

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($RepoRoot)) {
    $RepoRoot = Split-Path -Path (Split-Path -Path $MyInvocation.MyCommand.Path -Parent) -Parent
}

$errors = New-Object System.Collections.Generic.List[string]
$warnings = New-Object System.Collections.Generic.List[string]
function Add-Err([string]$m) { $errors.Add($m) | Out-Null; Write-Host ("  [FAIL] {0}" -f $m) -ForegroundColor Red }
function Add-Ok([string]$m)  { Write-Host ("  [PASS] {0}" -f $m) -ForegroundColor Green }
function Add-Wrn([string]$m) { $warnings.Add($m) | Out-Null; Write-Host ("  [WARN] {0}" -f $m) -ForegroundColor Yellow }

$srcDir = Join-Path $RepoRoot 'src'
$confDir = Join-Path $srcDir 'Configuration'
$execDir = Join-Path $srcDir 'Executables'
$localesDir = Join-Path $RepoRoot 'locales'
$templatePath = Join-Path $srcDir 'playbook.conf.template'

Write-Host '============================================================' -ForegroundColor Cyan
Write-Host '  GulOS OSINT Validator' -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor Cyan

# 1. Locales, XML, <= 85 chars, RadioPage DefaultOption, Toolkit parity
Write-Host "`n[1/7] Locales, playbook.conf XML & Toolkit parity"
$templateText = Get-Content -LiteralPath $templatePath -Raw -Encoding UTF8
$enObj = Get-Content -LiteralPath (Join-Path $localesDir 'en.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$frObj = Get-Content -LiteralPath (Join-Path $localesDir 'fr.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$enKeys = @($enObj.PSObject.Properties.Name | Sort-Object)
$frKeys = @($frObj.PSObject.Properties.Name | Sort-Object)

$missFr = @($enKeys | Where-Object { $frKeys -notcontains $_ })
$missEn = @($frKeys | Where-Object { $enKeys -notcontains $_ })
if ($missFr.Count -gt 0) { Add-Err ("Missing in fr.json: {0}" -f ($missFr -join ', ')) }
if ($missEn.Count -gt 0) { Add-Err ("Missing in en.json: {0}" -f ($missEn -join ', ')) }

$placeholders = @([regex]::Matches($templateText, '\{\{([a-zA-Z0-9_]+)\}\}') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
$unresEn = @($placeholders | Where-Object { $enKeys -notcontains $_ })
$unresFr = @($placeholders | Where-Object { $frKeys -notcontains $_ })
if ($unresEn.Count -gt 0) { Add-Err ("Unresolved EN placeholders: {0}" -f ($unresEn -join ', ')) }
if ($unresFr.Count -gt 0) { Add-Err ("Unresolved FR placeholders: {0}" -f ($unresFr -join ', ')) }

$lastXml = $null
foreach ($pair in @(@{ L = 'en'; O = $enObj }, @{ L = 'fr'; O = $frObj })) {
    $tooLong = @()
    $rendered = $templateText
    foreach ($prop in $pair.O.PSObject.Properties) {
        $valLen = ([string]$prop.Value).Length
        if ($prop.Name -like 'page_*_description' -and $valLen -gt 78) {
            $tooLong += ("{0}({1}>78)" -f $prop.Name, $valLen)
        } elseif (($prop.Name -like 'page_*_topline' -or $prop.Name -like 'page_*_bottomline') -and $valLen -gt 64) {
            $tooLong += ("{0}({1}>64)" -f $prop.Name, $valLen)
        } elseif ($prop.Name -like 'opt_*' -and $valLen -gt 46) {
            $tooLong += ("{0}({1}>46)" -f $prop.Name, $valLen)
        }
        $rendered = $rendered.Replace(("{{{{{0}}}}}" -f $prop.Name), [System.Security.SecurityElement]::Escape([string]$prop.Value))
    }
    if ($tooLong.Count -gt 0) { Add-Err ("UI text length exceeded in {0}.json: {1}" -f $pair.L, ($tooLong -join ', ')) }
    else { Add-Ok ("UI text limits OK (desc<=78, line<=64, opt<=46) in '{0}'" -f $pair.L) }
    try {
        $xd = New-Object System.Xml.XmlDocument
        $xd.LoadXml($rendered)
        $lastXml = $xd
        Add-Ok ("XML valid for '{0}' ({1} keys)" -f $pair.L, $enKeys.Count)
    } catch { Add-Err ("Invalid XML for '{0}': {1}" -f $pair.L, $_.Exception.Message) }
}

if ($null -ne $lastXml) {
    $rPages = $lastXml.SelectNodes('//RadioPage')
    $rErr = 0
    foreach ($rp in $rPages) {
        $def = $rp.GetAttribute('DefaultOption')
        $names = @($rp.SelectNodes('Options/RadioOption/Name') | ForEach-Object { $_.InnerText })
        if ([string]::IsNullOrWhiteSpace($def) -or ($names -notcontains $def)) {
            Add-Err ("RadioPage DefaultOption '{0}' not in {1}" -f $def, ($names -join ', '))
            $rErr++
        }
    }
    if ($rErr -eq 0) { Add-Ok ("All RadioPage DefaultOption valid ({0} pages)" -f $rPages.Count) }

    # AME Wizard 0.8.4 FeaturePages layout & naming rules
    $ameErr = 0
    $pbName = [string]$lastXml.Playbook.Name
    if ($pbName -match '[\\/:*?"<>|]') {
        Add-Err ("Playbook Name contains invalid filename character: '{0}'" -f $pbName)
        $ameErr++
    }
    # AME Wizard 0.8.4 Playbook.Validate pixel-width limits (Segoe UI)
    Add-Type -AssemblyName PresentationCore
    $pbTypeface = New-Object System.Windows.Media.Typeface('Segoe UI')
    $pbNameFt = New-Object System.Windows.Media.FormattedText(
        $pbName,
        [System.Globalization.CultureInfo]::CurrentCulture,
        [System.Windows.FlowDirection]::LeftToRight,
        $pbTypeface,
        14.5,
        [System.Windows.Media.Brushes]::Black,
        1.0
    )
    if ($pbNameFt.Width -gt 97.0) {
        Add-Err ("AME 0.8.4 rule: Playbook Name '{0}' width {1:F2}px exceeds 97.0px at Segoe UI 14.5" -f $pbName, $pbNameFt.Width)
        $ameErr++
    }
    $pbUser = [string]$lastXml.Playbook.Username
    $pbUserFt = New-Object System.Windows.Media.FormattedText(
        $pbUser,
        [System.Globalization.CultureInfo]::CurrentCulture,
        [System.Windows.FlowDirection]::LeftToRight,
        $pbTypeface,
        13.0,
        [System.Windows.Media.Brushes]::Black,
        1.0
    )
    if ($pbUserFt.Width -gt 100.0) {
        Add-Err ("AME 0.8.4 rule: Playbook Username '{0}' width {1:F2}px exceeds 100.0px at Segoe UI 13.0" -f $pbUser, $pbUserFt.Width)
        $ameErr++
    }
    $fpNodes = $lastXml.SelectNodes('//FeaturePages/*')
    $pageIdx = 0
    foreach ($fp in $fpNodes) {
        $pageIdx++
        if ($fp.LocalName -notin @('RadioPage', 'CheckboxPage', 'RadioImagePage')) {
            Add-Err ("FeaturePage #{0} uses unsupported tag <{1}>" -f $pageIdx, $fp.LocalName)
            $ameErr++
            continue
        }
        $hasTop = ($null -ne $fp.SelectSingleNode('TopLine'))
        $hasBot = ($null -ne $fp.SelectSingleNode('BottomLine'))
        $optNodes = @($fp.SelectNodes('Options/*'))
        $optNames = @($fp.SelectNodes('Options/*/Name') | ForEach-Object { $_.InnerText })
        if ($fp.LocalName -eq 'RadioImagePage') {
            $maxOpts = 4
        } elseif ($hasTop -and $hasBot) {
            $maxOpts = 2
        } elseif ($hasTop -or $hasBot) {
            $maxOpts = 3
        } else {
            $maxOpts = 4
        }
        if ($optNodes.Count -gt $maxOpts) {
            Add-Err ("AME 0.8.4 rule: Page #{0} ({1}, top={2}, bot={3}) has {4} options (max {5})" -f $pageIdx, $fp.LocalName, $hasTop, $hasBot, $optNodes.Count, $maxOpts)
            $ameErr++
        }
        $dups = @($optNames | Group-Object | Where-Object { $_.Count -gt 1 } | ForEach-Object { $_.Name })
        if ($dups.Count -gt 0) {
            Add-Err ("AME 0.8.4 rule: Page #{0} ({1}) has duplicate option(s): {2}" -f $pageIdx, $fp.LocalName, ($dups -join ', '))
            $ameErr++
        }
    }
    if ($ameErr -eq 0) { Add-Ok ("AME Wizard 0.8.4 FeaturePages layout rules verified ({0} pages)" -f $fpNodes.Count) }
}

$tkEn = Get-Content -LiteralPath (Join-Path $execDir 'GulOS-OSINT-Toolkit\strings-en.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$tkFr = Get-Content -LiteralPath (Join-Path $execDir 'GulOS-OSINT-Toolkit\strings-fr.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$tkDiff = @(Compare-Object -ReferenceObject @($tkEn.PSObject.Properties.Name | Sort-Object) -DifferenceObject @($tkFr.PSObject.Properties.Name | Sort-Object))
if ($tkDiff.Count -gt 0) { Add-Err 'Toolkit strings-en.json / strings-fr.json mismatch' }
else { Add-Ok ("Toolkit EN/FR string parity verified ({0} keys)" -f @($tkEn.PSObject.Properties.Name).Count) }

# 2. YAML graph & browser->edge order
Write-Host "`n[2/7] YAML task references & execution order"
$mainYml = Join-Path $confDir 'main.yml'
$customYml = Join-Path $confDir 'custom.yml'
$visited = New-Object System.Collections.Generic.HashSet[string]
$queue = New-Object System.Collections.Generic.Queue[string]
$missTasks = 0
$queue.Enqueue($mainYml)
while ($queue.Count -gt 0) {
    $cur = $queue.Dequeue()
    if ($visited.Contains($cur)) { continue }
    $visited.Add($cur) | Out-Null
    $txt = Get-Content -LiteralPath $cur -Raw -Encoding UTF8
    foreach ($m in [regex]::Matches($txt, "!task:\s*\{[^}]*path:\s*'([^']+)'")) {
        $tgt = Join-Path $confDir $m.Groups[1].Value
        if (-not (Test-Path -LiteralPath $tgt)) { Add-Err ("Missing task '{0}'" -f $m.Groups[1].Value); $missTasks++ }
        else { $queue.Enqueue($tgt) }
    }
}
if ($missTasks -eq 0) { Add-Ok ("All YAML task refs resolved from main.yml ({0} files)" -f $visited.Count) }
if ((Get-Content -LiteralPath $customYml -Raw -Encoding UTF8) -match "!task:\s*\{[^}]*path:\s*'main\.yml'") {
    Add-Ok 'Legacy custom.yml delegates to main.yml'
} else { Add-Err 'custom.yml does not delegate to main.yml' }

$brMain = Get-Content -LiteralPath (Join-Path $confDir 'tweaks\04-browsers-compartment\main.yml') -Raw -Encoding UTF8
if ($brMain.IndexOf('browsers.yml') -ge 0 -and $brMain.IndexOf('edge.yml') -gt $brMain.IndexOf('browsers.yml')) {
    Add-Ok 'Order verified: browsers.yml runs before edge.yml'
} else { Add-Err 'browsers.yml must run before edge.yml' }

# 3. Script references
Write-Host "`n[3/7] Script references"
$allYaml = Get-ChildItem -Path $confDir -Filter '*.yml' -Recurse
$refs = 0; $missScr = 0
foreach ($yf in $allYaml) {
    foreach ($m in [regex]::Matches((Get-Content -LiteralPath $yf.FullName -Raw -Encoding UTF8), '\.\\(scripts\\[^"''\s]+)')) {
        $refs++
        if (-not (Test-Path -LiteralPath (Join-Path $execDir $m.Groups[1].Value))) {
            Add-Err ("Missing script '{0}'" -f $m.Groups[1].Value); $missScr++
        }
    }
}
if ($missScr -eq 0) { Add-Ok ("All script references exist ({0})" -f $refs) }

# 4. Options coherence
Write-Host "`n[4/7] Options coherence"
$declared = @([regex]::Matches($templateText, '<Name>([a-z0-9\-]+)</Name>') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
$used = New-Object System.Collections.Generic.HashSet[string]
foreach ($yf in $allYaml) {
    foreach ($m in [regex]::Matches((Get-Content -LiteralPath $yf.FullName -Raw -Encoding UTF8), "option:\s*'([^']+)'")) {
        $used.Add($m.Groups[1].Value) | Out-Null
    }
}
$noop = @('dns-keep', 'onedrive-keep')
$orphan = @($used | Where-Object { $declared -notcontains $_ })
if ($orphan.Count -gt 0) { Add-Err ("Undeclared YAML options: {0}" -f ($orphan -join ', ')) }
else { Add-Ok ("Every YAML option declared ({0} declared, {1} referenced)" -f $declared.Count, $used.Count) }
$unused = @($declared | Where-Object { -not $used.Contains($_) -and $noop -notcontains $_ })
if ($unused.Count -gt 0) { Add-Wrn ("Unused options: {0}" -f ($unused -join ', ')) }
else { Add-Ok ("Expected no-op options verified: {0}" -f ($noop -join ', ')) }

# 5. Registry conflict check
Write-Host "`n[5/7] Base registry conflict check"
$regMap = @{}; $conflicts = 0
foreach ($yf in $allYaml) {
    foreach ($line in (Get-Content -LiteralPath $yf.FullName -Encoding UTF8)) {
        if ($line -match '!registryValue:' -and $line -notmatch "option:\s*'") {
            $pm = [regex]::Match($line, "path:\s*'([^']*)'")
            $vm = [regex]::Match($line, "value:\s*'([^']*)'")
            $dm = [regex]::Match($line, "data:\s*'([^']*)'")
            if ($pm.Success -and $vm.Success -and $dm.Success) {
                $id = ("{0}||{1}" -f $pm.Groups[1].Value, $vm.Groups[1].Value).ToLowerInvariant()
                if ($regMap.ContainsKey($id) -and $regMap[$id] -ne $dm.Groups[1].Value) {
                    Add-Err ("Conflict on {0}" -f $id); $conflicts++
                } else { $regMap[$id] = $dm.Groups[1].Value }
            }
        }
    }
}
if ($conflicts -eq 0) { Add-Ok ("No base registry conflicts ({0} unique values)" -f $regMap.Count) }

# 6. PowerShell 5.1 syntax check
Write-Host "`n[6/7] PowerShell syntax check"
$psFiles = Get-ChildItem -Path $RepoRoot -Filter '*.ps1' -Recurse
$psErr = 0
foreach ($psf in $psFiles) {
    $tok = $null; $pe = $null
    [System.Management.Automation.Language.Parser]::ParseFile($psf.FullName, [ref]$tok, [ref]$pe) | Out-Null
    if ($null -ne $pe -and $pe.Count -gt 0) {
        foreach ($e in $pe) { Add-Err ("PS syntax {0}:{1}: {2}" -f $psf.Name, $e.Extent.StartLineNumber, $e.Message); $psErr++ }
    }
}
if ($psErr -eq 0) { Add-Ok ("All PowerShell scripts parsed cleanly ({0} files)" -f $psFiles.Count) }

# 7. Assets check (playbook.png, icon.ico, wallpaper.png, lockscreen.png, theme.json)
Write-Host "`n[7/7] Icons, brand assets & theme.json"
$png = [System.IO.File]::ReadAllBytes((Join-Path $srcDir 'playbook.png'))
if ($png.Length -ge 8 -and $png[0] -eq 0x89 -and $png[1] -eq 0x50 -and $png[2] -eq 0x4E -and $png[3] -eq 0x47) { Add-Ok ("Valid playbook.png ({0} bytes)" -f $png.Length) }
else { Add-Err 'Invalid playbook.png signature' }

$ico = [System.IO.File]::ReadAllBytes((Join-Path $execDir 'GulOS-OSINT-Assets\icon.ico'))
if ($ico.Length -ge 4 -and $ico[0] -eq 0x00 -and $ico[1] -eq 0x00 -and $ico[2] -eq 0x01 -and $ico[3] -eq 0x00) { Add-Ok ("Valid icon.ico ({0} bytes)" -f $ico.Length) }
else { Add-Err 'Invalid icon.ico signature' }

foreach ($imgName in @('wallpaper.png', 'lockscreen.png')) {
    $ip = Join-Path $execDir ("GulOS-OSINT-Assets\{0}" -f $imgName)
    if (-not (Test-Path -LiteralPath $ip)) {
        Add-Err ("Missing bundled brand asset: {0}" -f $imgName)
    } else {
        $ib = [System.IO.File]::ReadAllBytes($ip)
        if ($ib.Length -ge 8 -and $ib[0] -eq 0x89 -and $ib[1] -eq 0x50 -and $ib[2] -eq 0x4E -and $ib[3] -eq 0x47) {
            Add-Ok ("Valid {0} ({1} bytes)" -f $imgName, $ib.Length)
        } else {
            Add-Err ("Invalid PNG signature: {0}" -f $imgName)
        }
    }
}

$theme = Get-Content -LiteralPath (Join-Path $execDir 'GulOS-OSINT-Assets\theme.json') -Raw -Encoding UTF8 | ConvertFrom-Json
foreach ($k in @('bgNight', 'panelDark', 'btnSlate', 'btnHover', 'accent', 'accentSecondary', 'textPrimary', 'textMuted')) {
    if ($theme.$k -notmatch '^#[0-9A-Fa-f]{6}$') { Add-Err ("Invalid theme hex key: {0}" -f $k) }
}
if ($theme.status -match 'placeholder') { Add-Err 'theme.json is still marked as placeholder' }
else { Add-Ok ("theme.json official DA valid (status={0})" -f $theme.status) }

Write-Host ''
if ($errors.Count -gt 0) {
    Write-Host ("VALIDATION FAILED: {0} error(s), {1} warning(s)." -f $errors.Count, $warnings.Count) -ForegroundColor Red
    exit 1
}
Write-Host ("VALIDATION PASSED: 0 errors, {0} warning(s)." -f $warnings.Count) -ForegroundColor Green
exit 0
