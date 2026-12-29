# GulOS Lite - Repository Validator
# Checks locales/XML, AME Wizard 0.8.4 pixel widths & layout quotas, YAML task graph,
# script refs, options coherence, registry conflicts, PS 5.1 syntax and brand assets.

param(
    [string]$RepoRoot = ''
)

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($RepoRoot)) {
    $RepoRoot = Split-Path -Path (Split-Path -Path $MyInvocation.MyCommand.Path -Parent) -Parent
}

$errors = New-Object System.Collections.Generic.List[string]
$warnings = New-Object System.Collections.Generic.List[string]

function Add-CheckError([string]$Msg) {
    $errors.Add($Msg) | Out-Null
    Write-Host ("  [FAIL] {0}" -f $Msg) -ForegroundColor Red
}
function Add-CheckPass([string]$Msg) { Write-Host ("  [PASS] {0}" -f $Msg) -ForegroundColor Green }
function Add-CheckWarn([string]$Msg) {
    $warnings.Add($Msg) | Out-Null
    Write-Host ("  [WARN] {0}" -f $Msg) -ForegroundColor Yellow
}

Write-Host '============================================================' -ForegroundColor Cyan
Write-Host '  GulOS Lite Playbook Validator' -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor Cyan

$srcDir = Join-Path $RepoRoot 'src'
$confDir = Join-Path $srcDir 'Configuration'
$execDir = Join-Path $srcDir 'Executables'
$localesDir = Join-Path $RepoRoot 'locales'
$templatePath = Join-Path $srcDir 'playbook.conf.template'

# 1. Locales & XML template validation
Write-Host "`n[1/7] Locales & playbook.conf XML"
$enPath = Join-Path $localesDir 'en.json'
$frPath = Join-Path $localesDir 'fr.json'
$templateText = Get-Content -LiteralPath $templatePath -Raw -Encoding UTF8

try {
    $enObj = Get-Content -LiteralPath $enPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $frObj = Get-Content -LiteralPath $frPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $enKeys = @($enObj.PSObject.Properties.Name | Sort-Object)
    $frKeys = @($frObj.PSObject.Properties.Name | Sort-Object)

    $missingInFr = @($enKeys | Where-Object { $frKeys -notcontains $_ })
    $missingInEn = @($frKeys | Where-Object { $enKeys -notcontains $_ })
    if ($missingInFr.Count -gt 0) { Add-CheckError ("Keys missing in fr.json: {0}" -f ($missingInFr -join ', ')) }
    if ($missingInEn.Count -gt 0) { Add-CheckError ("Keys missing in en.json: {0}" -f ($missingInEn -join ', ')) }

    $placeholders = @([regex]::Matches($templateText, '\{\{([a-zA-Z0-9_]+)\}\}') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
    $unresolvedEn = @($placeholders | Where-Object { $enKeys -notcontains $_ })
    $unresolvedFr = @($placeholders | Where-Object { $frKeys -notcontains $_ })
    if ($unresolvedEn.Count -gt 0) { Add-CheckError ("Unresolved placeholders in en.json: {0}" -f ($unresolvedEn -join ', ')) }
    if ($unresolvedFr.Count -gt 0) { Add-CheckError ("Unresolved placeholders in fr.json: {0}" -f ($unresolvedFr -join ', ')) }

    foreach ($pair in @(@{ Lang = 'en'; Obj = $enObj }, @{ Lang = 'fr'; Obj = $frObj })) {
        $tooLong = @()
        foreach ($prop in $pair.Obj.PSObject.Properties) {
            $valLen = ([string]$prop.Value).Length
            if ($prop.Name -like 'page_*_description' -and $valLen -gt 78) {
                $tooLong += ("{0} ({1}>78)" -f $prop.Name, $valLen)
            } elseif (($prop.Name -like 'page_*_topline' -or $prop.Name -like 'page_*_bottomline') -and $valLen -gt 64) {
                $tooLong += ("{0} ({1}>64)" -f $prop.Name, $valLen)
            } elseif ($prop.Name -like 'opt_*' -and $valLen -gt 46) {
                $tooLong += ("{0} ({1}>46)" -f $prop.Name, $valLen)
            }
        }
        if ($tooLong.Count -gt 0) {
            Add-CheckError ("UI text length exceeded in {0}.json: {1}" -f $pair.Lang, ($tooLong -join ', '))
        } else {
            Add-CheckPass ("UI text limits OK (desc<=78, line<=64, opt<=46) in '{0}'" -f $pair.Lang)
        }
    }

    $rendered = ''
    foreach ($pair in @(@{ Lang = 'en'; Obj = $enObj }, @{ Lang = 'fr'; Obj = $frObj })) {
        $rendered = $templateText
        foreach ($prop in $pair.Obj.PSObject.Properties) {
            $escaped = [System.Security.SecurityElement]::Escape([string]$prop.Value)
            $rendered = $rendered.Replace(("{{{{{0}}}}}" -f $prop.Name), $escaped)
        }
        try {
            $xmlDoc = New-Object System.Xml.XmlDocument
            $xmlDoc.LoadXml($rendered)
            Add-CheckPass ("XML valid for locale '{0}' ({1} keys, {2} placeholders)" -f $pair.Lang, $enKeys.Count, $placeholders.Count)
        } catch {
            Add-CheckError ("Invalid rendered XML for locale '{0}': {1}" -f $pair.Lang, $_.Exception.Message)
        }
    }

    $xmlCheck = New-Object System.Xml.XmlDocument
    $xmlCheck.LoadXml($rendered)
    $radioPages = $xmlCheck.SelectNodes('//RadioPage')
    $radioErrors = 0
    foreach ($rp in $radioPages) {
        $defOpt = $rp.GetAttribute('DefaultOption')
        $optNames = @($rp.SelectNodes('Options/RadioOption/Name') | ForEach-Object { $_.InnerText })
        if ([string]::IsNullOrWhiteSpace($defOpt) -or ($optNames -notcontains $defOpt)) {
            Add-CheckError ("RadioPage DefaultOption '{0}' not found in options: {1}" -f $defOpt, ($optNames -join ', '))
            $radioErrors++
        }
    }
    if ($radioErrors -eq 0) { Add-CheckPass ("All RadioPage DefaultOption attributes valid ({0} pages)" -f $radioPages.Count) }

    # AME Wizard 0.8.4 pixel width & FeaturePages rules
    $ameErrors = 0
    $pbName = [string]$xmlCheck.Playbook.Name
    if ($pbName -match '[\\/:*?"<>|]') { Add-CheckError ("Invalid char in Playbook Name: '{0}'" -f $pbName); $ameErrors++ }
    Add-Type -AssemblyName PresentationCore
    $tf = New-Object System.Windows.Media.Typeface('Segoe UI')
    $ftName = New-Object System.Windows.Media.FormattedText($pbName, [Globalization.CultureInfo]::CurrentCulture, [Windows.FlowDirection]::LeftToRight, $tf, 14.5, [Windows.Media.Brushes]::Black, 1.0)
    if ($ftName.Width -gt 97.0) { Add-CheckError ("AME 0.8.4: Name '{0}' width {1:F2}px > 97.0px" -f $pbName, $ftName.Width); $ameErrors++ }
    $pbUser = [string]$xmlCheck.Playbook.Username
    $ftUser = New-Object System.Windows.Media.FormattedText($pbUser, [Globalization.CultureInfo]::CurrentCulture, [Windows.FlowDirection]::LeftToRight, $tf, 13.0, [Windows.Media.Brushes]::Black, 1.0)
    if ($ftUser.Width -gt 100.0) { Add-CheckError ("AME 0.8.4: Username '{0}' width {1:F2}px > 100.0px" -f $pbUser, $ftUser.Width); $ameErrors++ }

    $fpNodes = $xmlCheck.SelectNodes('//FeaturePages/*')
    $idx = 0
    foreach ($fp in $fpNodes) {
        $idx++
        if ($fp.LocalName -notin @('RadioPage', 'CheckboxPage', 'RadioImagePage')) {
            Add-CheckError ("Page #{0} unsupported tag <{1}>" -f $idx, $fp.LocalName); $ameErrors++; continue
        }
        $hasTop = ($null -ne $fp.SelectSingleNode('TopLine'))
        $hasBot = ($null -ne $fp.SelectSingleNode('BottomLine'))
        $optNodes = @($fp.SelectNodes('Options/*'))
        $optNames = @($fp.SelectNodes('Options/*/Name') | ForEach-Object { $_.InnerText })
        $maxOpts = if ($fp.LocalName -eq 'RadioImagePage') { 4 } elseif ($hasTop -and $hasBot) { 2 } elseif ($hasTop -or $hasBot) { 3 } else { 4 }
        if ($optNodes.Count -gt $maxOpts) {
            Add-CheckError ("AME 0.8.4: Page #{0} ({1}, top={2}, bot={3}) has {4} options (max {5})" -f $idx, $fp.LocalName, $hasTop, $hasBot, $optNodes.Count, $maxOpts)
            $ameErrors++
        }
        $dups = @($optNames | Group-Object | Where-Object { $_.Count -gt 1 } | ForEach-Object { $_.Name })
        if ($dups.Count -gt 0) { Add-CheckError ("AME 0.8.4: Page #{0} duplicate option(s): {1}" -f $idx, ($dups -join ', ')); $ameErrors++ }
    }
    if ($ameErrors -eq 0) {
        Add-CheckPass ("AME 0.8.4 rules OK (Name={0:F2}px, User={1:F2}px, {2} FeaturePages)" -f $ftName.Width, $ftUser.Width, $fpNodes.Count)
    }

    # Toolkit string parity
    $tkEn = Get-Content -LiteralPath (Join-Path $execDir 'GulOS-Lite-Toolkit\strings-en.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    $tkFr = Get-Content -LiteralPath (Join-Path $execDir 'GulOS-Lite-Toolkit\strings-fr.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    $tkEnK = @($tkEn.PSObject.Properties.Name | Sort-Object)
    $tkFrK = @($tkFr.PSObject.Properties.Name | Sort-Object)
    $tMissFr = @($tkEnK | Where-Object { $tkFrK -notcontains $_ })
    $tMissEn = @($tkFrK | Where-Object { $tkEnK -notcontains $_ })
    if ($tMissFr.Count -gt 0 -or $tMissEn.Count -gt 0) {
        Add-CheckError ("Toolkit string mismatch (missing FR: {0}; missing EN: {1})" -f ($tMissFr -join ', '), ($tMissEn -join ', '))
    } else {
        Add-CheckPass ("Toolkit EN/FR string parity verified ({0} keys)" -f $tkEnK.Count)
    }
} catch {
    Add-CheckError ("Locale/XML error: {0}" -f $_.Exception.Message)
}

# 2. YAML task references
Write-Host "`n[2/7] YAML task references"
$mainYml = Join-Path $confDir 'main.yml'
$customYml = Join-Path $confDir 'custom.yml'
$visited = New-Object System.Collections.Generic.HashSet[string]
$queue = New-Object System.Collections.Generic.Queue[string]
$missingTasks = 0
$queue.Enqueue($mainYml)
while ($queue.Count -gt 0) {
    $cur = $queue.Dequeue()
    if ($visited.Contains($cur)) { continue }
    $visited.Add($cur) | Out-Null
    $content = Get-Content -LiteralPath $cur -Raw -Encoding UTF8
    foreach ($m in [regex]::Matches($content, "!task:\s*\{[^}]*path:\s*'([^']+)'")) {
        $target = Join-Path $confDir $m.Groups[1].Value
        if (-not (Test-Path -LiteralPath $target)) {
            Add-CheckError ("Missing YAML task '{0}' in {1}" -f $m.Groups[1].Value, $cur); $missingTasks++
        } else { $queue.Enqueue($target) }
    }
}
if ($missingTasks -eq 0) { Add-CheckPass ("All YAML task references resolved ({0} files)" -f $visited.Count) }
if ((Get-Content -LiteralPath $customYml -Raw -Encoding UTF8) -match "!task:\s*\{[^}]*path:\s*'main\.yml'") {
    Add-CheckPass 'Legacy custom.yml delegates to main.yml'
} else {
    Add-CheckError 'custom.yml does not delegate to main.yml'
}
$aiText = Get-Content -LiteralPath (Join-Path $confDir 'tweaks\04-ai-bloatware\main.yml') -Raw -Encoding UTF8
if ($aiText.IndexOf('browsers.yml') -ge 0 -and $aiText.IndexOf('edge-debloat.yml') -gt $aiText.IndexOf('browsers.yml')) {
    Add-CheckPass 'Order verified: browsers.yml runs before edge-debloat.yml'
} else {
    Add-CheckError 'browsers.yml must run before edge-debloat.yml'
}

# 3. Script references
Write-Host "`n[3/7] Script references in Executables\"
$allYaml = Get-ChildItem -Path $confDir -Filter '*.yml' -Recurse
$refCount = 0; $missScripts = 0
foreach ($yf in $allYaml) {
    $c = Get-Content -LiteralPath $yf.FullName -Raw -Encoding UTF8
    foreach ($m in [regex]::Matches($c, '\.\\(scripts\\[^"''\s]+)')) {
        $refCount++
        if (-not (Test-Path -LiteralPath (Join-Path $execDir $m.Groups[1].Value))) {
            Add-CheckError ("Missing script '{0}' referenced in {1}" -f $m.Groups[1].Value, $yf.FullName); $missScripts++
        }
    }
}
if ($missScripts -eq 0) { Add-CheckPass ("All script references exist ({0} refs)" -f $refCount) }

# 4. Options coherence
Write-Host "`n[4/7] Options coherence"
$declared = @([regex]::Matches($templateText, '<Name>([a-z0-9\-]+)</Name>') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
$used = New-Object System.Collections.Generic.HashSet[string]
foreach ($yf in $allYaml) {
    foreach ($m in [regex]::Matches((Get-Content -LiteralPath $yf.FullName -Raw -Encoding UTF8), "option:\s*'([^']+)'")) {
        $used.Add($m.Groups[1].Value) | Out-Null
    }
}
$expectedNoop = @('dns-keep', 'onedrive-keep', 'visuals-keep', 'power-keep')
$orphans = @($used | Where-Object { $declared -notcontains $_ })
if ($orphans.Count -gt 0) { Add-CheckError ("Undeclared YAML options: {0}" -f ($orphans -join ', ')) }
else { Add-CheckPass ("Every YAML option declared ({0} declared, {1} referenced)" -f $declared.Count, $used.Count) }
$unused = @($declared | Where-Object { -not $used.Contains($_) -and $expectedNoop -notcontains $_ })
if ($unused.Count -gt 0) { Add-CheckWarn ("Unexpected unused options: {0}" -f ($unused -join ', ')) }
else { Add-CheckPass ("Expected no-op options verified: {0}" -f ($expectedNoop -join ', ')) }

# 5. Base registry conflict check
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
                if ($regMap.ContainsKey($id) -and $regMap[$id].Data -ne $dm.Groups[1].Value) {
                    Add-CheckError ("Conflict for {0}" -f $id); $conflicts++
                } else { $regMap[$id] = @{ Data = $dm.Groups[1].Value; File = $yf.Name } }
            }
        }
    }
}
if ($conflicts -eq 0) { Add-CheckPass ("No base registry conflicts ({0} unique values)" -f $regMap.Count) }

# 6. PowerShell 5.1 syntax check
Write-Host "`n[6/7] PowerShell syntax check"
$psFiles = Get-ChildItem -Path $RepoRoot -Filter '*.ps1' -Recurse
$psErrs = 0
foreach ($psf in $psFiles) {
    $tk = $null; $pe = $null
    [System.Management.Automation.Language.Parser]::ParseFile($psf.FullName, [ref]$tk, [ref]$pe) | Out-Null
    if ($null -ne $pe -and $pe.Count -gt 0) {
        foreach ($e in $pe) { Add-CheckError ("PS syntax error in {0}:{1}: {2}" -f $psf.FullName, $e.Extent.StartLineNumber, $e.Message); $psErrs++ }
    }
}
if ($psErrs -eq 0) { Add-CheckPass ("All PowerShell scripts parsed cleanly ({0} files)" -f $psFiles.Count) }

# 7. Brand assets check
Write-Host "`n[7/7] Playbook icon & bundled brand assets"
$iconPath = Join-Path $srcDir 'playbook.png'
$b = [IO.File]::ReadAllBytes($iconPath)
if ($b.Length -ge 8 -and $b[0] -eq 0x89 -and $b[1] -eq 0x50 -and $b[2] -eq 0x4E -and $b[3] -eq 0x47) {
    Add-CheckPass ("Valid playbook.png ({0} bytes)" -f $b.Length)
} else { Add-CheckError 'Invalid src\playbook.png signature' }

$assetsDir = Join-Path $execDir 'GulOS-Lite-Assets'
$expected = @(
    @{ Name = 'icon.ico'; Kind = 'ICO' },
    @{ Name = 'wallpaper.png'; Kind = 'PNG' },
    @{ Name = 'lockscreen.png'; Kind = 'PNG' },
    @{ Name = 'wallpaper-2560x1440.jpg'; Kind = 'JPG' },
    @{ Name = 'wallpaper-3840x2160.jpg'; Kind = 'JPG' },
    @{ Name = 'wallpaper-3440x1440.jpg'; Kind = 'JPG' },
    @{ Name = 'wallpaper-5120x1440.jpg'; Kind = 'JPG' },
    @{ Name = 'lockscreen-2560x1440.jpg'; Kind = 'JPG' },
    @{ Name = 'lockscreen-3840x2160.jpg'; Kind = 'JPG' },
    @{ Name = 'lockscreen-3440x1440.jpg'; Kind = 'JPG' },
    @{ Name = 'lockscreen-5120x1440.jpg'; Kind = 'JPG' }
)
$aErr = 0
foreach ($a in $expected) {
    $ap = Join-Path $assetsDir $a.Name
    if (-not (Test-Path -LiteralPath $ap)) { Add-CheckError ("Missing asset: {0}" -f $a.Name); $aErr++; continue }
    $ab = [IO.File]::ReadAllBytes($ap)
    $ok = switch ($a.Kind) {
        'PNG' { $ab.Length -ge 8 -and $ab[0] -eq 0x89 -and $ab[1] -eq 0x50 -and $ab[2] -eq 0x4E -and $ab[3] -eq 0x47 }
        'ICO' { $ab.Length -ge 4 -and $ab[0] -eq 0x00 -and $ab[1] -eq 0x00 -and $ab[2] -eq 0x01 -and $ab[3] -eq 0x00 }
        'JPG' { $ab.Length -ge 3 -and $ab[0] -eq 0xFF -and $ab[1] -eq 0xD8 -and $ab[2] -eq 0xFF }
    }
    if (-not $ok) { Add-CheckError ("Invalid {0} signature: {1}" -f $a.Kind, $a.Name); $aErr++ }
}
if ($aErr -eq 0) { Add-CheckPass ("All bundled brand assets verified ({0} files)" -f $expected.Count) }

Write-Host ''
Write-Host '============================================================' -ForegroundColor Cyan
if ($errors.Count -gt 0) {
    Write-Host ("VALIDATION FAILED: {0} error(s), {1} warning(s)." -f $errors.Count, $warnings.Count) -ForegroundColor Red
    exit 1
}
Write-Host ("VALIDATION PASSED: 0 errors, {0} warning(s)." -f $warnings.Count) -ForegroundColor Green
exit 0
