# GulOS Playbook - Repository Validator
# Checks locales/XML, YAML task graph, script refs, options coherence,
# registry conflict detection, PowerShell 5.1 syntax and PNG icon signature.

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

function Add-CheckPass([string]$Msg) {
    Write-Host ("  [PASS] {0}" -f $Msg) -ForegroundColor Green
}

function Add-CheckWarn([string]$Msg) {
    $warnings.Add($Msg) | Out-Null
    Write-Host ("  [WARN] {0}" -f $Msg) -ForegroundColor Yellow
}

Write-Host '============================================================' -ForegroundColor Cyan
Write-Host '  GulOS Playbook Validator' -ForegroundColor Cyan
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
$templateText = ''
$enObj = $null
$frObj = $null

if (-not (Test-Path -LiteralPath $templatePath)) {
    Add-CheckError 'Missing src\playbook.conf.template'
} else {
    $templateText = Get-Content -LiteralPath $templatePath -Raw -Encoding UTF8
}

try {
    $enObj = Get-Content -LiteralPath $enPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $frObj = Get-Content -LiteralPath $frPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $enKeys = @($enObj.PSObject.Properties.Name | Sort-Object)
    $frKeys = @($frObj.PSObject.Properties.Name | Sort-Object)

    $missingInFr = @($enKeys | Where-Object { $frKeys -notcontains $_ })
    $missingInEn = @($frKeys | Where-Object { $enKeys -notcontains $_ })

    if ($missingInFr.Count -gt 0) { Add-CheckError ("Keys missing in fr.json: {0}" -f ($missingInFr -join ', ')) }
    if ($missingInEn.Count -gt 0) { Add-CheckError ("Keys missing in en.json: {0}" -f ($missingInEn -join ', ')) }

    $placeholderMatches = [regex]::Matches($templateText, '\{\{([a-zA-Z0-9_]+)\}\}')
    $placeholders = @($placeholderMatches | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)

    $unresolvedEn = @($placeholders | Where-Object { $enKeys -notcontains $_ })
    $unresolvedFr = @($placeholders | Where-Object { $frKeys -notcontains $_ })
    if ($unresolvedEn.Count -gt 0) { Add-CheckError ("Unresolved placeholders in en.json: {0}" -f ($unresolvedEn -join ', ')) }
    if ($unresolvedFr.Count -gt 0) { Add-CheckError ("Unresolved placeholders in fr.json: {0}" -f ($unresolvedFr -join ', ')) }

    # AME Wizard 0.8.4 UI anti-truncation limits: Description <= 78, Top/BottomLine <= 64, Option Text <= 46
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

    # Render both languages and parse XML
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
    # Check every RadioPage DefaultOption exists inside that same RadioPage
    $xmlTemplateCheck = New-Object System.Xml.XmlDocument
    $xmlTemplateCheck.LoadXml($rendered)
    $radioPages = $xmlTemplateCheck.SelectNodes('//RadioPage')
    $radioErrors = 0
    foreach ($rp in $radioPages) {
        $defOpt = $rp.GetAttribute('DefaultOption')
        $optNames = @($rp.SelectNodes('Options/RadioOption/Name') | ForEach-Object { $_.InnerText })
        if ([string]::IsNullOrWhiteSpace($defOpt) -or ($optNames -notcontains $defOpt)) {
            Add-CheckError ("RadioPage DefaultOption '{0}' not found in page options: {1}" -f $defOpt, ($optNames -join ', '))
            $radioErrors++
        }
    }
    if ($radioErrors -eq 0) {
        Add-CheckPass ("All RadioPage DefaultOption attributes match valid options ({0} pages)" -f $radioPages.Count)
    }

    # AME Wizard 0.8.4 FeaturePages layout & naming rules
    $ameErrors = 0
    $pbName = [string]$xmlTemplateCheck.Playbook.Name
    if ($pbName -match '[\\/:*?"<>|]') {
        Add-CheckError ("Playbook Name contains invalid filename character: '{0}'" -f $pbName)
        $ameErrors++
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
        Add-CheckError ("AME 0.8.4 rule: Playbook Name '{0}' width {1:F2}px exceeds 97.0px at Segoe UI 14.5" -f $pbName, $pbNameFt.Width)
        $ameErrors++
    }
    $pbUser = [string]$xmlTemplateCheck.Playbook.Username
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
        Add-CheckError ("AME 0.8.4 rule: Playbook Username '{0}' width {1:F2}px exceeds 100.0px at Segoe UI 13.0" -f $pbUser, $pbUserFt.Width)
        $ameErrors++
    }
    $fpNodes = $xmlTemplateCheck.SelectNodes('//FeaturePages/*')
    $pageIdx = 0
    foreach ($fp in $fpNodes) {
        $pageIdx++
        if ($fp.LocalName -notin @('RadioPage', 'CheckboxPage', 'RadioImagePage')) {
            Add-CheckError ("FeaturePage #{0} uses unsupported tag <{1}>" -f $pageIdx, $fp.LocalName)
            $ameErrors++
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
            Add-CheckError ("AME 0.8.4 rule: Page #{0} ({1}, top={2}, bot={3}) has {4} options (max {5})" -f $pageIdx, $fp.LocalName, $hasTop, $hasBot, $optNodes.Count, $maxOpts)
            $ameErrors++
        }
        $dups = @($optNames | Group-Object | Where-Object { $_.Count -gt 1 } | ForEach-Object { $_.Name })
        if ($dups.Count -gt 0) {
            Add-CheckError ("AME 0.8.4 rule: Page #{0} ({1}) has duplicate option(s): {2}" -f $pageIdx, $fp.LocalName, ($dups -join ', '))
            $ameErrors++
        }
    }
    if ($ameErrors -eq 0) {
        Add-CheckPass ("AME Wizard 0.8.4 FeaturePages layout rules verified ({0} pages)" -f $fpNodes.Count)
    }

    # Verify Toolkit bilingual string parity
    $tkEnPath = Join-Path $execDir 'GulOS-Toolkit\strings-en.json'
    $tkFrPath = Join-Path $execDir 'GulOS-Toolkit\strings-fr.json'
    if ((Test-Path -LiteralPath $tkEnPath) -and (Test-Path -LiteralPath $tkFrPath)) {
        $tkEn = Get-Content -LiteralPath $tkEnPath -Raw -Encoding UTF8 | ConvertFrom-Json
        $tkFr = Get-Content -LiteralPath $tkFrPath -Raw -Encoding UTF8 | ConvertFrom-Json
        $tkEnKeys = @($tkEn.PSObject.Properties.Name | Sort-Object)
        $tkFrKeys = @($tkFr.PSObject.Properties.Name | Sort-Object)
        $tkMissingFr = @($tkEnKeys | Where-Object { $tkFrKeys -notcontains $_ })
        $tkMissingEn = @($tkFrKeys | Where-Object { $tkEnKeys -notcontains $_ })
        if ($tkMissingFr.Count -gt 0 -or $tkMissingEn.Count -gt 0) {
            Add-CheckError ("Toolkit locale parity mismatch (missing FR: {0}; missing EN: {1})" -f ($tkMissingFr -join ', '), ($tkMissingEn -join ', '))
        } else {
            Add-CheckPass ("Toolkit EN/FR string parity verified ({0} keys)" -f $tkEnKeys.Count)
        }
    } else {
        Add-CheckError 'Missing Toolkit strings-en.json or strings-fr.json'
    }
} catch {
    Add-CheckError ("Failed to parse locale JSON: {0}" -f $_.Exception.Message)
}

# 2. YAML task graph traversal (modern main.yml + legacy custom.yml wrapper)
Write-Host "`n[2/7] YAML task references"
$mainYml = Join-Path $confDir 'main.yml'
$customYml = Join-Path $confDir 'custom.yml'
$visitedYaml = New-Object System.Collections.Generic.HashSet[string]
$taskQueue = New-Object System.Collections.Generic.Queue[string]
$missingTasks = 0

if (-not (Test-Path -LiteralPath $mainYml)) {
    Add-CheckError 'Missing src\Configuration\main.yml'
} else {
    $taskQueue.Enqueue($mainYml)
    while ($taskQueue.Count -gt 0) {
        $current = $taskQueue.Dequeue()
        if ($visitedYaml.Contains($current)) { continue }
        $visitedYaml.Add($current) | Out-Null

        $content = Get-Content -LiteralPath $current -Raw -Encoding UTF8
        $taskMatches = [regex]::Matches($content, "!task:\s*\{[^}]*path:\s*'([^']+)'")
        foreach ($m in $taskMatches) {
            $rel = $m.Groups[1].Value
            $target = Join-Path $confDir $rel
            if (-not (Test-Path -LiteralPath $target)) {
                Add-CheckError ("Missing YAML task '{0}' referenced in {1}" -f $rel, $current)
                $missingTasks++
            } else {
                $taskQueue.Enqueue($target)
            }
        }
    }
    if ($missingTasks -eq 0) {
        Add-CheckPass ("All YAML task references resolved from main.yml ({0} files traversed)" -f $visitedYaml.Count)
    }
}

if (-not (Test-Path -LiteralPath $customYml)) {
    Add-CheckError 'Missing legacy wrapper src\Configuration\custom.yml'
} else {
    $customText = Get-Content -LiteralPath $customYml -Raw -Encoding UTF8
    if ($customText -match "!task:\s*\{[^}]*path:\s*'main\.yml'") {
        Add-CheckPass 'Legacy wrapper custom.yml delegates to main.yml'
    } else {
        Add-CheckError 'src\Configuration\custom.yml does not delegate to main.yml'
    }
}

# Verify browsers.yml runs BEFORE edge-debloat.yml in 04-ai-bloatware\main.yml
$aiMain = Join-Path $confDir 'tweaks\04-ai-bloatware\main.yml'
if (Test-Path -LiteralPath $aiMain) {
    $aiText = Get-Content -LiteralPath $aiMain -Raw -Encoding UTF8
    $idxBrowsers = $aiText.IndexOf('browsers.yml')
    $idxEdge = $aiText.IndexOf('edge-debloat.yml')
    if ($idxBrowsers -ge 0 -and $idxEdge -ge 0 -and $idxBrowsers -lt $idxEdge) {
        Add-CheckPass 'Order verified: browsers.yml runs before edge-debloat.yml'
    } else {
        Add-CheckError '04-ai-bloatware\main.yml must run browsers.yml before edge-debloat.yml'
    }
}

# 3. Script references inside Executables\
Write-Host "`n[3/7] Script references in Executables\"
$allYamlFiles = Get-ChildItem -Path $confDir -Filter '*.yml' -Recurse -ErrorAction SilentlyContinue
$scriptRefCount = 0
$missingScripts = 0
foreach ($yf in $allYamlFiles) {
    $content = Get-Content -LiteralPath $yf.FullName -Raw -Encoding UTF8
    $refMatches = [regex]::Matches($content, '\.\\(scripts\\[^"''\s]+)')
    foreach ($m in $refMatches) {
        $scriptRefCount++
        $rel = $m.Groups[1].Value
        $full = Join-Path $execDir $rel
        if (-not (Test-Path -LiteralPath $full)) {
            Add-CheckError ("Missing script '{0}' referenced in {1}" -f $rel, $yf.FullName)
            $missingScripts++
        }
    }
}
if ($missingScripts -eq 0) {
    Add-CheckPass ("All script references exist ({0} reference(s))" -f $scriptRefCount)
}

# 4. Options coherence between playbook.conf.template and YAML
Write-Host "`n[4/7] Options coherence"
$declaredOptions = @([regex]::Matches($templateText, '<Name>([a-z0-9\-]+)</Name>') |
    ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
$usedOptions = New-Object System.Collections.Generic.HashSet[string]
foreach ($yf in $allYamlFiles) {
    $content = Get-Content -LiteralPath $yf.FullName -Raw -Encoding UTF8
    $optMatches = [regex]::Matches($content, "option:\s*'([^']+)'")
    foreach ($m in $optMatches) {
        $usedOptions.Add($m.Groups[1].Value) | Out-Null
    }
}

$expectedNoop = @('dns-keep', 'onedrive-keep', 'xbox-keep', 'power-keep')
$orphanInYaml = @($usedOptions | Where-Object { $declaredOptions -notcontains $_ })
if ($orphanInYaml.Count -gt 0) {
    Add-CheckError ("Options used in YAML but NOT declared in playbook.conf.template: {0}" -f ($orphanInYaml -join ', '))
} else {
    Add-CheckPass ("Every YAML option is declared ({0} declared, {1} referenced)" -f $declaredOptions.Count, $usedOptions.Count)
}

$unusedOptions = @($declaredOptions | Where-Object { -not $usedOptions.Contains($_) -and $expectedNoop -notcontains $_ })
if ($unusedOptions.Count -gt 0) {
    Add-CheckWarn ("Declared options not referenced in YAML (unexpected): {0}" -f ($unusedOptions -join ', '))
} else {
    Add-CheckPass ("Expected no-op default options verified: {0}" -f ($expectedNoop -join ', '))
}

# 5. Registry conflict check (base layer without option:)
Write-Host "`n[5/7] Base registry conflict check"
$regMap = @{}
$conflicts = 0
foreach ($yf in $allYamlFiles) {
    $lines = Get-Content -LiteralPath $yf.FullName -Encoding UTF8
    foreach ($line in $lines) {
        if ($line -match '!registryValue:' -and $line -notmatch "option:\s*'") {
            $pMatch = [regex]::Match($line, "path:\s*'([^']*)'")
            $vMatch = [regex]::Match($line, "value:\s*'([^']*)'")
            $dMatch = [regex]::Match($line, "data:\s*'([^']*)'")
            if ($pMatch.Success -and $vMatch.Success -and $dMatch.Success) {
                $keyId = ("{0}||{1}" -f $pMatch.Groups[1].Value, $vMatch.Groups[1].Value).ToLowerInvariant()
                $valData = $dMatch.Groups[1].Value
                if ($regMap.ContainsKey($keyId) -and $regMap[$keyId].Data -ne $valData) {
                    Add-CheckError ("Registry conflict for {0}: '{1}' ({2}) vs '{3}' ({4})" -f $keyId, $regMap[$keyId].Data, $regMap[$keyId].File, $valData, $yf.Name)
                    $conflicts++
                } else {
                    $regMap[$keyId] = @{ Data = $valData; File = $yf.Name }
                }
            }
        }
    }
}
if ($conflicts -eq 0) {
    Add-CheckPass ("No base registry conflicts detected ({0} unique base value(s))" -f $regMap.Count)
}

# 6. PowerShell 5.1 syntax check across entire repo
Write-Host "`n[6/7] PowerShell syntax check"
$psFiles = Get-ChildItem -Path $RepoRoot -Filter '*.ps1' -Recurse -ErrorAction SilentlyContinue
$psErrors = 0
foreach ($psf in $psFiles) {
    $tokens = $null
    $parseErrors = $null
    [System.Management.Automation.Language.Parser]::ParseFile($psf.FullName, [ref]$tokens, [ref]$parseErrors) | Out-Null
    if ($null -ne $parseErrors -and $parseErrors.Count -gt 0) {
        foreach ($pe in $parseErrors) {
            Add-CheckError ("PS syntax error in {0}:{1}: {2}" -f $psf.FullName, $pe.Extent.StartLineNumber, $pe.Message)
            $psErrors++
        }
    }
}
if ($psErrors -eq 0) {
    Add-CheckPass ("All PowerShell scripts parsed cleanly ({0} file(s))" -f $psFiles.Count)
}

# 7. PNG icon & bundled brand assets check
Write-Host "`n[7/7] Playbook icon & bundled brand assets"
$iconPath = Join-Path $srcDir 'playbook.png'
if (-not (Test-Path -LiteralPath $iconPath)) {
    Add-CheckError 'Missing src\playbook.png'
} else {
    $bytes = [System.IO.File]::ReadAllBytes($iconPath)
    if ($bytes.Length -ge 8 -and $bytes[0] -eq 0x89 -and $bytes[1] -eq 0x50 -and $bytes[2] -eq 0x4E -and $bytes[3] -eq 0x47) {
        Add-CheckPass ("Valid PNG icon ({0} bytes)" -f $bytes.Length)
    } else {
        Add-CheckError 'src\playbook.png does not have a valid PNG signature'
    }
}

$assetsDir = Join-Path $execDir 'GulOS-Assets'
$expectedAssets = @(
    @{ Name = 'icon.ico';       Kind = 'ICO' },
    @{ Name = 'wallpaper.png';  Kind = 'PNG' },
    @{ Name = 'lockscreen.png'; Kind = 'PNG' }
)
$assetErrors = 0
foreach ($a in $expectedAssets) {
    $ap = Join-Path $assetsDir $a.Name
    if (-not (Test-Path -LiteralPath $ap)) {
        Add-CheckError ("Missing bundled asset: src\Executables\GulOS-Assets\{0}" -f $a.Name)
        $assetErrors++
        continue
    }
    $ab = [System.IO.File]::ReadAllBytes($ap)
    if ($a.Kind -eq 'PNG') {
        $ok = ($ab.Length -ge 8 -and $ab[0] -eq 0x89 -and $ab[1] -eq 0x50 -and $ab[2] -eq 0x4E -and $ab[3] -eq 0x47)
    } else {
        $ok = ($ab.Length -ge 4 -and $ab[0] -eq 0x00 -and $ab[1] -eq 0x00 -and $ab[2] -eq 0x01 -and $ab[3] -eq 0x00)
    }
    if (-not $ok) {
        Add-CheckError ("Invalid {0} signature for bundled asset: {1}" -f $a.Kind, $a.Name)
        $assetErrors++
    }
}
if ($assetErrors -eq 0) {
    Add-CheckPass ("All bundled brand assets verified ({0} files)" -f $expectedAssets.Count)
}

Write-Host ''
Write-Host '============================================================' -ForegroundColor Cyan
if ($errors.Count -gt 0) {
    Write-Host ("VALIDATION FAILED: {0} error(s), {1} warning(s)." -f $errors.Count, $warnings.Count) -ForegroundColor Red
    exit 1
} else {
    Write-Host ("VALIDATION PASSED: 0 errors, {0} warning(s)." -f $warnings.Count) -ForegroundColor Green
    exit 0
}
