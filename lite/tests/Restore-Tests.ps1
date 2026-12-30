# GulOS Lite - Backup, Restore Coverage & Security Hygiene Tests
# Dot-sourced by Run-Tests.ps1. Never modifies the host Windows registry.

$execDir = Join-Path $repoRoot 'src\Executables'
$toolkitDir = Join-Path $execDir 'GulOS-Lite-Toolkit'

function Get-ScriptFunctionText {
    param([string]$Path, [string[]]$Name = @())
    $tk = $null; $pe = $null
    $scriptAst = [System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$tk, [ref]$pe)
    $found = $scriptAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false)
    return (@($found | Where-Object { $Name.Count -eq 0 -or $Name -contains $_.Name } | ForEach-Object { $_.Extent.Text }) -join "`n")
}

. (Join-Path $toolkitDir 'Registry-State.ps1')

# 1. Coverage: every YAML !registryValue: must exist in Registry-State.ps1
$uncovered = @()
$yamlValues = 0
foreach ($yf in (Get-ChildItem -Path (Join-Path $repoRoot 'src\Configuration') -Filter '*.yml' -Recurse)) {
    foreach ($line in (Get-Content -LiteralPath $yf.FullName -Encoding UTF8)) {
        if ($line -notmatch '!registryValue:') { continue }
        $yamlValues++
        $yPath = [regex]::Match($line, "path:\s*'([^']*)'").Groups[1].Value
        $yName = [regex]::Match($line, "value:\s*'([^']*)'").Groups[1].Value
        $known = $false
        foreach ($grp in $script:GulOSRegistryTargets.Values) {
            if ($grp.ContainsKey($yPath) -and $grp[$yPath] -contains $yName) { $known = $true }
        }
        if (-not $known) { $uncovered += "$yPath [$yName]" }
    }
}
Assert-True ($yamlValues -ge 55 -and $uncovered.Count -eq 0) ("All {0} YAML registry values are backed up (missing: {1})" -f $yamlValues, ($uncovered -join '; '))

# 2. Coverage: every New/Set/Remove-ItemProperty -Name '...' in scripts must exist in Registry-State.ps1
$allNames = @($script:GulOSRegistryTargets.Values | ForEach-Object { $_.Values } | ForEach-Object { $_ })
$uncoveredScr = @()
foreach ($sf in (Get-ChildItem -Path $execDir -Filter '*.ps1' -Recurse)) {
    foreach ($m in [regex]::Matches((Get-Content -LiteralPath $sf.FullName -Raw), "(?:New|Set|Remove)-ItemProperty[^\r\n]*?-Name '([^']+)'")) {
        $nm = $m.Groups[1].Value
        if ($nm -eq '(Default)') { $nm = '' }
        if ($allNames -notcontains $nm) { $uncoveredScr += ("{0}: {1}" -f $sf.Name, $nm) }
    }
}
Assert-True ($uncoveredScr.Count -eq 0) ("All registry values written by scripts are backed up (missing: {0})" -f ($uncoveredScr -join '; '))

# 3. Private registry hive round-trip test
Add-Type -Namespace GulOSLiteTests -Name AppHive -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("advapi32.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)]
public static extern int RegLoadAppKey(string file, out Microsoft.Win32.SafeHandles.SafeRegistryHandle key, int access, int options, int reserved);
'@
$hiveHandle = $null
$rc = [GulOSLiteTests.AppHive]::RegLoadAppKey((Join-Path $tmpRoot 'lite-private.hiv'), [ref]$hiveHandle, 0xF003F, 0, 0)
Assert-True ($rc -eq 0) ("Private registry hive loaded (code {0})" -f $rc)
if ($rc -eq 0) {
    $appHive = [Microsoft.Win32.RegistryKey]::FromHandle($hiveHandle)
    function Get-GulOSRegistryRoot { param([string]$Hive) return $appHive.CreateSubKey($Hive) }
    function Set-LiteHiveValue {
        param([string]$Path, [string]$Name, $Data, [string]$Kind)
        $k = Open-GulOSRegistryKey -Path $Path -Create
        $k.SetValue($Name, $Data, [Microsoft.Win32.RegistryValueKind]$Kind)
        $k.Close()
    }
    $sidA = 'S-1-5-21-1-2-3-1001'
    Set-LiteHiveValue "HKU\$sidA\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize" 'EnableTransparency' 1 'DWord'
    Set-LiteHiveValue "HKU\$sidA\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" 'HideFileExt' 1 'DWord'
    Set-LiteHiveValue "HKU\$sidA\Control Panel\Desktop" 'FontSmoothing' '2' 'String'
    Set-LiteHiveValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection" 'AllowTelemetry' 1 'DWord'

    $snap = @(Get-GulOSRegistryState)
    Set-LiteHiveValue "HKU\$sidA\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize" 'EnableTransparency' 0 'DWord'
    Set-LiteHiveValue "HKU\$sidA\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" 'HideFileExt' 0 'DWord'
    Set-LiteHiveValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection" 'AllowTelemetry' 0 'DWord'

    $restored = 0
    foreach ($st in $snap) {
        if (Restore-GulOSRegistryValue -State $st) { $restored++ }
    }
    Assert-True ($restored -eq 3) ("Private hive round-trip restored 3 modified values (got {0})" -f $restored)
    Assert-True ((Get-GulOSRegistryValueState -Path "HKU\$sidA\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize" -Name 'EnableTransparency').Data -eq 1) 'EnableTransparency restored to 1'
    Assert-True ((Get-GulOSRegistryValueState -Path "HKU\$sidA\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" -Name 'HideFileExt').Data -eq 1) 'HideFileExt restored to 1'

    # Refuse unmanaged key
    $evil = [PSCustomObject]@{ Path = 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'; Name = 'Evil'; Existed = $true; Kind = 'String'; Data = 'evil.exe'; MissingRoot = '' }
    $refused = $false
    try { Restore-GulOSRegistryValue -State $evil | Out-Null } catch { $refused = $true }
    Assert-True $refused 'Restore refuses unmanaged registry value'

    $appHive.Close()
    [GC]::Collect(); [GC]::WaitForPendingFinalizers()
}

# 4. Atomic backup function test in %TEMP%
. (Join-Path $execDir 'scripts\common.ps1')
$script:GulOSRoot = Join-Path $tmpRoot 'GulOS-Lite'
$script:GulOSLogsDir = Join-Path $script:GulOSRoot 'Logs'
$script:GulOSBackupsDir = Join-Path $script:GulOSRoot 'Backups'
$script:GulOSSnapshotsDir = Join-Path $script:GulOSBackupsDir 'snapshots'
$script:GulOSToolkitDir = Join-Path $script:GulOSRoot 'Toolkit'
$script:GulOSAssetsDir = Join-Path $script:GulOSRoot 'Assets'
$script:GulOSInstallLog = Join-Path $script:GulOSLogsDir 'install.log'

& {
    Invoke-Expression (Get-ScriptFunctionText -Path (Join-Path $execDir 'scripts\00-preflight-backup.ps1') -Name 'Write-GulOSJsonList', 'Save-GulOSLiteBackup')
    function Get-GulOSUserSids { 'S-1-5-21-1-2-3-1001' }
    function Get-GulOSRegistryState { [PSCustomObject]@{ Path = 'HKLM\X'; Name = 'Y'; Existed = $false; Kind = ''; Data = $null; MissingRoot = '' } }
    $goodDir = Join-Path $tmpRoot 'backup-ok'
    $sum = Save-GulOSLiteBackup -BackupDir $goodDir
    $ok = $true
    foreach ($f in @('services.json', 'tasks.json', 'power.json', 'dns.json', 'registry-values.json')) {
        try { $null = Get-Content -LiteralPath (Join-Path $goodDir $f) -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json } catch { $ok = $false }
    }
    Assert-True ($ok -and $sum -is [string] -and -not (Test-Path -LiteralPath "$goodDir.partial")) 'Atomic backup writes 5 valid JSON files and removes .partial'
}

# 7. Regression tests for PowerShell 5.1 ConvertFrom-Json array unwrapping
& {
    Invoke-Expression (Get-ScriptFunctionText -Path (Join-Path $toolkitDir 'Restore-Baseline.ps1') -Name 'Read-GulOSJsonArray')
    $jsonCases = @(
        @{ Name = 'empty';  Content = '[]';                                           ExpectedCount = 0; Check = $null },
        @{ Name = 'one';    Content = '[{"Name":"DiagTrack"}]';                       ExpectedCount = 1; Check = 'DiagTrack' },
        @{ Name = 'two';    Content = '[{"Name":"DiagTrack"},{"Name":"WSearch"}]';    ExpectedCount = 2; Check = 'WSearch' },
        @{ Name = 'single'; Content = '{"Name":"Single"}';                            ExpectedCount = 1; Check = 'Single' }
    )
    foreach ($jc in $jsonCases) {
        $jf = Join-Path $tmpRoot ("json-case-{0}.json" -f $jc.Name)
        [IO.File]::WriteAllText($jf, $jc.Content, (New-Object System.Text.UTF8Encoding($false)))
        $res = @(Read-GulOSJsonArray -Path $jf)
        $valOk = ($null -eq $jc.Check) -or ($res.Count -eq $jc.ExpectedCount -and $res[$jc.ExpectedCount - 1].Name -eq $jc.Check)
        Assert-True ($res.Count -eq $jc.ExpectedCount -and $valOk) ("Read-GulOSJsonArray handles '{0}' JSON (count={1})" -f $jc.Name, $res.Count)
    }
}
$wrappedJsonHits = @(Get-ChildItem -Path (Join-Path $repoRoot 'src') -Filter '*.ps1' -Recurse | Where-Object {
    [IO.File]::ReadAllText($_.FullName) -match '@\([^\r\n]*ConvertFrom-Json'
} | ForEach-Object { $_.Name })
Assert-True ($wrappedJsonHits.Count -eq 0) ("No @(... ConvertFrom-Json) double-wrap in lite/src (offenders: {0})" -f ($wrappedJsonHits -join ', '))

# 8. Pure ASCII check across all .ps1 and .vbs files
$nonAscii = @(Get-ChildItem -Path $repoRoot -Include '*.ps1', '*.vbs' -Recurse | Where-Object { [IO.File]::ReadAllText($_.FullName) -match '[^\x00-\x7F]' } | ForEach-Object { $_.Name })
Assert-True ($nonAscii.Count -eq 0) ("All .ps1 and .vbs files are pure ASCII (offenders: {0})" -f ($nonAscii -join ', '))

# 9. Preflight halt check
$pfYml = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Configuration\tweaks\00-preflight-backup\main.yml') -Raw
Assert-True ($pfYml -match "handleExitCodes:\s*\{'!0':\s*halt\}") 'Preflight failure halts the playbook'
