# GulOS FOR WINDOWS - Behaviour tests for backup, restore and honest success reporting
# Dot-sourced by Run-Tests.ps1 (uses its Assert-True, $repoRoot and $tmpRoot).
# The registry part runs in a private hive file under %TEMP% (RegLoadAppKey): the Windows registry,
# services, tasks and network settings are never written. System cmdlets are replaced by stubs.

$execDir = Join-Path $repoRoot 'src\Executables'
$toolkitDir = Join-Path $execDir 'GulOS-Toolkit'

function Get-ScriptFunctionText {
    # Source text of the functions defined in a script, without running the script itself
    param([string]$Path, [string[]]$Name = @())
    $tk = $null; $pe = $null
    $scriptAst = [System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$tk, [ref]$pe)
    $found = $scriptAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false)
    return (@($found | Where-Object { $Name.Count -eq 0 -or $Name -contains $_.Name } | ForEach-Object { $_.Extent.Text }) -join "`n")
}

. (Join-Path $toolkitDir 'Registry-State.ps1')

# ---- Coverage: every value written by the playbook must be in the backup list ----
$uncovered = @()
$yamlValues = 0
foreach ($yf in (Get-ChildItem -Path (Join-Path $repoRoot 'src\Configuration') -Filter '*.yml' -Recurse)) {
    foreach ($line in (Get-Content -LiteralPath $yf.FullName -Encoding UTF8)) {
        if ($line -notmatch '!registryValue:') { continue }
        $yamlValues++
        $yPath = [regex]::Match($line, "path:\s*'([^']*)'").Groups[1].Value
        $yName = [regex]::Match($line, "value:\s*'([^']*)'").Groups[1].Value
        $known = $false
        foreach ($grp in $script:GulOSRegistryTargets.Values) { if ($grp.ContainsKey($yPath) -and $grp[$yPath] -contains $yName) { $known = $true } }
        if (-not $known) { $uncovered += "$yPath [$yName]" }
    }
}
Assert-True ($yamlValues -gt 90 -and $uncovered.Count -eq 0) ("All {0} YAML registry values are backed up (missing: {1})" -f $yamlValues, ($uncovered -join '; '))

$allNames = @($script:GulOSRegistryTargets.Values | ForEach-Object { $_.Values } | ForEach-Object { $_ })
$uncovered = @()
foreach ($sf in (Get-ChildItem -Path $execDir -Filter '*.ps1' -Recurse)) {
    foreach ($m in [regex]::Matches((Get-Content -LiteralPath $sf.FullName -Raw), "(?:New|Set|Remove)-ItemProperty[^\r\n]*?-Name '([^']+)'")) {
        if ($allNames -notcontains $m.Groups[1].Value) { $uncovered += ("{0}: {1}" -f $sf.Name, $m.Groups[1].Value) }
    }
}
Assert-True ($uncovered.Count -eq 0) ("All registry values written by scripts are backed up (missing: {0})" -f ($uncovered -join '; '))

$placebos = @(Get-ChildItem -Path (Join-Path $repoRoot 'src\Configuration') -Filter '*.yml' -Recurse | Select-String -Pattern "value: '(GPU Priority|SFIO Priority|Priority|WpadOverride|NoAutoRebootWithLoggedOnUsers)'")
Assert-True ($placebos.Count -eq 0) ("No setting that Microsoft documents as unused or inapplicable (found: {0})" -f $placebos.Count)

# ---- No copy-pasted function: shared code goes to common.ps1 or a dot-sourced Toolkit file ----
$copies = @(Get-ChildItem -Path $execDir -Filter '*.ps1' -Recurse | ForEach-Object {
        $fAst = [System.Management.Automation.Language.Parser]::ParseFile($_.FullName, [ref]$null, [ref]$null)
        $fAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false)
    } | Group-Object -Property { $_.Extent.Text -replace '\s+', ' ' } | Where-Object { $_.Count -gt 1 } | ForEach-Object { $_.Group[0].Name })
Assert-True ($copies.Count -eq 0) ("No function is copied between scripts (found: {0})" -f ($copies -join ', '))

# ---- Drift check: driver updates allowed by the user are not a drift ----
& {
    function Test-Path { $true }
    function Get-CimInstance { }
    foreach ($case in @(@{ Exclude = 0; Drift = $false }, @{ Exclude = 1; Drift = $true })) {
        function Get-ItemProperty { param($LiteralPath, $Name) [PSCustomObject]@{ $Name = $(if ($Name -eq 'ExcludeWUDriversInQualityUpdate') { $case.Exclude } else { 1 }) } }
        $driftOut = (& (Join-Path $toolkitDir 'Check-Drift.ps1') -CheckOnly 6>&1) -join "`n"
        Assert-True ($driftOut -match 'AllowTelemetry' -and ($driftOut -match 'SearchOrderConfig') -eq $case.Drift) ("Check-Drift with ExcludeWUDrivers={0}: driver search reported as drift = {1}" -f $case.Exclude, $case.Drift)
    }
}

# ---- Registry round trip in a private hive ----
Add-Type -Namespace GulOSTests -Name AppHive -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("advapi32.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)]
public static extern int RegLoadAppKey(string file, out Microsoft.Win32.SafeHandles.SafeRegistryHandle key, int access, int options, int reserved);
'@
$hiveHandle = $null
$rc = [GulOSTests.AppHive]::RegLoadAppKey((Join-Path $tmpRoot 'private.hiv'), [ref]$hiveHandle, 0xF003F, 0, 0)
Assert-True ($rc -eq 0) ("Private registry hive loaded (code {0})" -f $rc)
if ($rc -ne 0) { throw 'Private hive unavailable: registry tests cannot run safely' }
$appHive = [Microsoft.Win32.RegistryKey]::FromHandle($hiveHandle)

# From here on, every Registry-State.ps1 function works inside the private hive
function Get-GulOSRegistryRoot { param([string]$Hive) return $appHive.CreateSubKey($Hive) }

function Get-HiveDump {
    param($Key, [string]$Prefix = '')
    foreach ($n in ($Key.GetValueNames() | Sort-Object)) { "{0}[{1}]={2}:{3}" -f $Prefix, $n, $Key.GetValueKind($n), (@($Key.GetValue($n, $null, 'DoNotExpandEnvironmentNames')) -join ',') }
    foreach ($s in ($Key.GetSubKeyNames() | Sort-Object)) {
        "$Prefix\$s"
        $child = $Key.OpenSubKey($s)
        Get-HiveDump -Key $child -Prefix "$Prefix\$s"
        $child.Close()
    }
}

function Set-HiveValue {
    param([string]$Path, [string]$Name, $Data, [string]$Kind)
    $k = Open-GulOSRegistryKey -Path $Path -Create
    $k.SetValue($Name, $Data, [Microsoft.Win32.RegistryValueKind]$Kind)
    $k.Close()
}

function Set-AllTargets {
    # Worst case: every managed value is written, whatever the options
    foreach ($grp in $script:GulOSRegistryTargets.Values) {
        foreach ($t in $grp.Keys) {
            foreach ($path in @(Resolve-GulOSRegistryPath -Path $t)) { foreach ($n in $grp[$t]) {
                # Windows (UCPD driver) refuses these two from PowerShell, even in a private hive
                try { Set-HiveValue $path $n 99 'DWord' } catch { if ($n -notin @('TaskbarDa', 'AllowNewsAndInterests')) { throw } }
            } }
        }
    }
}

$sidA = 'S-1-5-21-1-2-3-1001'
$sidB = 'S-1-12-1-4-5-6-7'
$adv = "HKU\$sidA\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
$policy = 'HKLM\SOFTWARE\Policies\Microsoft\Windows'
Set-HiveValue "HKU\$sidB\Control Panel\Desktop" 'WallPaper' 'C:\b.jpg' 'String'
Set-HiveValue $adv 'Hidden' 2 'DWord'
Set-HiveValue $adv 'UserOwnSetting' 7 'DWord'
Set-HiveValue "HKU\$sidA\Software\Microsoft\Windows\DWM" 'AccentColor' -13665537 'DWord'
Set-HiveValue "HKU\$sidA\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent" 'AccentPalette' ([byte[]](1, 2, 255)) 'Binary'
Set-HiveValue "HKU\$sidA\Software\Microsoft\Windows\CurrentVersion\Run" 'OneDrive' '"%LOCALAPPDATA%\OneDrive.exe" /background' 'ExpandString'
(Open-GulOSRegistryKey -Path "$policy\WindowsUpdate" -Create).Close()
(Open-GulOSRegistryKey -Path "$policy\DataCollection" -Create).Close()
# Keys that UCPD forbids PowerShell to delete once created
(Open-GulOSRegistryKey -Path 'HKLM\SOFTWARE\Policies\Microsoft\Dsh' -Create).Close()
(Open-GulOSRegistryKey -Path "HKU\$sidB\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" -Create).Close()
(Open-GulOSRegistryKey -Path 'HKLM\SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}\0001' -Create).Close()
$dumpBefore = @(Get-HiveDump $appHive) -join "`n"

# Same path as production: capture -> JSON file -> restore through Restore-Baseline.ps1 functions
Invoke-Expression (Get-ScriptFunctionText -Path (Join-Path $toolkitDir 'Restore-Baseline.ps1'))
$problems = New-Object System.Collections.Generic.List[string]
$baselineDir = Join-Path $tmpRoot 'baseline-new'
New-Item -ItemType Directory -Path $baselineDir | Out-Null
ConvertTo-Json -InputObject @(Get-GulOSRegistryState) -Depth 4 | Set-Content -LiteralPath (Join-Path $baselineDir 'registry-values.json') -Encoding UTF8
Set-AllTargets
Assert-True ((@(Get-HiveDump $appHive) -join "`n") -ne $dumpBefore) 'Simulated playbook changed the private hive'
Restore-Registry 6>$null
Restore-Appearance 6>$null
$dumpAfter = @(Get-HiveDump $appHive) -join "`n"
Assert-True ($dumpAfter -eq $dumpBefore) 'Restore brings back the exact original registry (values, types, absent values, absent keys)'
Assert-True ($problems.Count -eq 0) ("Full registry restore reports no problem (got {0})" -f ($problems -join '; '))

# A tampered backup file must not write anything outside the managed list
$evil = [PSCustomObject]@{ Path = 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'; Name = 'Evil'; Existed = $true; Kind = 'String'; Data = 'evil.exe'; MissingRoot = '' }
$refused = $false
try { Restore-GulOSRegistryValue -State $evil | Out-Null } catch { $refused = $true }
Assert-True ($refused -and (@(Get-HiveDump $appHive) -join "`n") -eq $dumpBefore) 'Restore refuses a value that GulOS does not manage'

# A signed-out user profile must be reported, not silently skipped
$offline = [PSCustomObject]@{ Path = 'HKU\S-1-5-21-9-9-9-1009\Control Panel\Desktop'; Name = 'MenuShowDelay'; Existed = $false; Kind = ''; Data = $null; MissingRoot = '' }
$reported = $false
try { Restore-GulOSRegistryValue -State $offline | Out-Null } catch { $reported = $true }
Assert-True $reported 'Restore reports a user profile that is not loaded'

# ---- Baselines made by v0.2.0: .reg exports, then honest report of what they do not contain ----
$baselineDir = Join-Path $tmpRoot 'baseline-old'
New-Item -ItemType Directory -Path (Join-Path $baselineDir 'registry') -Force | Out-Null
@(
    [PSCustomObject]@{ Name = 'hklm_datacollection'; Path = "$policy\DataCollection"; Existed = $true; Exported = $true; IsPolicyKey = $true },
    [PSCustomObject]@{ Name = 'hklm_windowsai'; Path = "$policy\WindowsAI"; Existed = $false; Exported = $false; IsPolicyKey = $true }
) | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $baselineDir 'registry-manifest.json') -Encoding UTF8
[PSCustomObject]@{ UserSid = $sidA; WallPaper = 'C:\old.jpg'; AccentColor = 4281301759; TaskbarEndTask = $null } |
    ConvertTo-Json | Set-Content -LiteralPath (Join-Path $baselineDir 'appearance.json') -Encoding UTF8
"Windows Registry Editor Version 5.00`r`n`r`n[HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\DataCollection]`r`n" |
    Set-Content -LiteralPath (Join-Path $baselineDir 'registry\hklm_datacollection.reg') -Encoding Unicode
"Windows Registry Editor Version 5.00`r`n`r`n[HKEY_USERS\$sidA\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced]`r`n`"Hidden`"=dword:00000002`r`n" |
    Set-Content -LiteralPath (Join-Path $baselineDir 'registry\hku_explorer.reg') -Encoding Unicode
Set-AllTargets
$problems.Clear()
Restore-Registry 6>$null
Restore-Appearance 6>$null
Assert-True (-not (Get-GulOSRegistryValueState -Path "$policy\DataCollection" -Name 'AllowTelemetry').Existed) 'v0.2.0 baseline: AllowTelemetry added by GulOS is removed'
Assert-True ($null -eq (Open-GulOSRegistryKey -Path "$policy\WindowsAI")) 'v0.2.0 baseline: policy key created by GulOS is removed'
Assert-True ((Get-GulOSRegistryValueState -Path $adv -Name 'Hidden').Data -eq 2 -and -not (Get-GulOSRegistryValueState -Path $adv -Name 'HideFileExt').Existed) 'v0.2.0 baseline: exported user values restored, added ones removed'
Assert-True ((Get-GulOSRegistryValueState -Path "HKU\$sidA\Software\Microsoft\Windows\DWM" -Name 'AccentColor').Data -eq -13665537) 'v0.2.0 baseline: unsigned accent color restored'
Assert-True (@($problems | Where-Object { $_ -match 'CloudContent.*original state unknown' }).Count -gt 0) 'v0.2.0 baseline: values it never saved are reported as not restored'

$regSample = Join-Path $tmpRoot 'sample.reg'
@('Windows Registry Editor Version 5.00', '', '[HKEY_LOCAL_MACHINE\A]', '@="C:\\x \"y\""', '"b"=hex:01,02,\', '  ff', '"e"=hex(2):25,00,41,00,25,00,00,00', '"m"=hex(7):61,00,00,00,62,00,00,00,00,00', '"n"=dword:ffffffff') |
    Set-Content -LiteralPath $regSample -Encoding Unicode
$parsed = (ConvertFrom-RegExport -File $regSample)['HKLM\A']
Assert-True ($parsed[''].Data -eq 'C:\x "y"' -and ($parsed['b'].Data -join ',') -eq '1,2,255' -and $parsed['e'].Data -eq '%A%' -and ($parsed['m'].Data -join ',') -eq 'a,b' -and $parsed['n'].Data -eq -1) '.reg parser handles default, escaped, binary, expandable, multi-string and dword values'

$appHive.Close()
[GC]::Collect(); [GC]::WaitForPendingFinalizers()

# ---- Restore of services and DNS: stubs in a child scope, nothing reaches the system ----
$baselineDir = Join-Path $tmpRoot 'baseline-new'
'[{"Name":"FakeSvc","StartMode":"Auto","State":"Stopped"}]' | Set-Content -LiteralPath (Join-Path $baselineDir 'services.json') -Encoding UTF8
'[{"Name":"Lan","InterfaceIndex":5,"InterfaceGuid":"{G1}","StaticNameServerV4":"","StaticNameServerV6":"fd00::1"}]' | Set-Content -LiteralPath (Join-Path $baselineDir 'dns.json') -Encoding UTF8
& {
    function Get-Service { 'present' }
    function Set-Service { }
    function Get-CimInstance { [PSCustomObject]@{ StartMode = 'Disabled' } }
    $problems.Clear()
    Restore-Services 6>$null
    Assert-True ($problems.Count -eq 1) 'Restore-Services reports a service that stays Disabled instead of claiming success'

    $dnsCalls = New-Object System.Collections.Generic.List[string]
    $fakeDns = @{ Servers = @('9.9.9.9') }
    function Get-NetAdapter { [PSCustomObject]@{ Name = 'Other'; ifIndex = 5; InterfaceGuid = '{G2}' }; [PSCustomObject]@{ Name = 'Lan'; ifIndex = 8; InterfaceGuid = '{G1}' } }
    function Get-StaticDnsServers { $fakeDns.Servers }
    function Set-DnsClientServerAddress {
        param($InterfaceIndex, [switch]$ResetServerAddresses, $ServerAddresses)
        $dnsCalls.Add([string]$InterfaceIndex)
        $fakeDns.Servers = if ($ResetServerAddresses) { @() } else { $ServerAddresses }
    }
    $problems.Clear()
    Restore-Dns 6>$null
    Assert-True ((@($dnsCalls | Sort-Object -Unique) -join ',') -eq '8' -and (@($fakeDns.Servers) -join ',') -eq 'fd00::1' -and $problems.Count -eq 0) 'Restore-Dns follows the adapter GUID (not its index) and restores IPv6-only static DNS'
}

# ---- common.ps1: log lines, Modern Standby detection, folder protection ----
. (Join-Path $execDir 'scripts\common.ps1')
$script:GulOSRoot = Join-Path $tmpRoot 'GulOS'
$script:GulOSLogsDir = Join-Path $script:GulOSRoot 'Logs'
$script:GulOSBackupsDir = Join-Path $script:GulOSRoot 'Backups'
$script:GulOSSnapshotsDir = Join-Path $script:GulOSBackupsDir 'snapshots'
$script:GulOSToolkitDir = Join-Path $script:GulOSRoot 'Toolkit'
$script:GulOSInstallLog = Join-Path $script:GulOSLogsDir 'install.log'
& {
    function Get-NetAdapter { [PSCustomObject]@{ Name = 'WireGuard'; InterfaceDescription = 'WireGuard Tunnel'; Status = 'Up'; ifIndex = 3 } }
    Assert-True (@(Get-ActivePhysicalDhcpAdapters 6>$null).Count -eq 0) 'Log lines do not leak into function results (skipped VPN adapter gives 0 adapter)'
}
Assert-True (Test-Path -LiteralPath $script:GulOSInstallLog) 'Write-GulOSLog still writes the log file'

# Real backup function, writing to %TEMP% only (it only reads services, tasks, power plan and adapters)
& {
    Invoke-Expression (Get-ScriptFunctionText -Path (Join-Path $execDir 'scripts\00-preflight-backup.ps1') -Name 'Save-GulOSBackup')
    function Get-GulOSUserSids { 'S-1-5-21-1-2-3-1001' }
    function Get-GulOSRegistryState { [PSCustomObject]@{ Path = 'HKLM\X'; Name = 'Y'; Existed = $false; Kind = ''; Data = $null; MissingRoot = '' } }
    $goodDir = Join-Path $tmpRoot 'backup-ok'
    $summary = Save-GulOSBackup -BackupDir $goodDir
    $parsedOk = $true
    foreach ($f in @('services.json', 'tasks.json', 'power.json', 'dns.json', 'registry-values.json')) {
        try { $null = Get-Content -LiteralPath (Join-Path $goodDir $f) -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json } catch { $parsedOk = $false }
    }
    Assert-True ($parsedOk -and $summary -is [string] -and -not (Test-Path -LiteralPath "$goodDir.partial")) 'Backup writes its 5 JSON files, then drops the .partial suffix'

    function Get-NetAdapter { throw 'adapter query failed' }
    $badDir = Join-Path $tmpRoot 'backup-bad'
    $stopped = $false
    try { $null = Save-GulOSBackup -BackupDir $badDir } catch { $stopped = $true }
    Assert-True ($stopped -and -not (Test-Path -LiteralPath $badDir)) 'A failed backup throws and never leaves a folder that looks like a valid baseline'
}

$standbyDesktop = @('Les etats de veille suivants sont disponibles :', '    Veille (S3)', '', 'Les etats de veille suivants ne sont pas disponibles :', '    Veille (mode faible consommation S0)')
$standbyLaptop = @('The following sleep states are available on this system:', '    Standby (S0 Low Power Idle) Network Connected', '', 'The following sleep states are not available on this system:', '    Standby (S3)')
Assert-True (-not (Test-ModernStandbyAvailable $standbyDesktop)) 'Modern Standby not detected when S0 is listed as unavailable'
Assert-True (Test-ModernStandbyAvailable $standbyLaptop) 'Modern Standby detected when S0 is available'

$me = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$trusted = @('S-1-5-18', 'S-1-5-32-544', $me)
$outside = Join-Path $tmpRoot 'outside'
New-Item -ItemType Directory -Path $outside | Out-Null
'keep' | Set-Content -LiteralPath (Join-Path $outside 'file.txt')
$junction = Join-Path $script:GulOSToolkitDir 'planted'
New-Item -ItemType Junction -Path $junction -Value $outside | Out-Null
try {
    $movedItems = @(Protect-GulOSRoot -Root $script:GulOSRoot -TrustedSids $trusted)
    $sidRef = [Security.Principal.SecurityIdentifier]
    foreach ($dir in @($script:GulOSRoot, $script:GulOSToolkitDir)) {
        $rules = @((Get-Item -LiteralPath $dir).GetAccessControl('Access').GetAccessRules($true, $true, $sidRef))
        $writers = @($rules | Where-Object { $_.FileSystemRights -band [Security.AccessControl.FileSystemRights]'WriteData, AppendData, Delete, ChangePermissions' } | ForEach-Object { $_.IdentityReference.Value } | Sort-Object -Unique)
        Assert-True (($writers -join ',') -eq (@($trusted | Sort-Object -Unique) -join ',')) ("Only trusted accounts can write to {0}" -f (Split-Path $dir -Leaf))
    }
    Assert-True ($movedItems.Count -eq 1 -and -not (Test-Path -LiteralPath $junction) -and (Test-Path -LiteralPath (Join-Path $outside 'file.txt'))) 'A planted junction is moved aside and its target is untouched'

    $foreignRoot = Join-Path $tmpRoot 'GulOS-foreign'
    New-Item -ItemType Directory -Path $foreignRoot | Out-Null
    'x' | Set-Content -LiteralPath (Join-Path $foreignRoot 'planted.txt')
    $movedRoot = @(Protect-GulOSRoot -Root $foreignRoot -TrustedSids @('S-1-5-18'))
    Assert-True ($movedRoot[0] -like '*untrusted*' -and -not (Test-Path -LiteralPath (Join-Path $foreignRoot 'planted.txt'))) 'A root folder created by someone else is replaced by a clean one'
} finally {
    # Unlock the last folder and remove links before Run-Tests.ps1 deletes the folder tree
    if (Test-Path -LiteralPath (Join-Path $tmpRoot 'GulOS-foreign')) { & icacls.exe (Join-Path $tmpRoot 'GulOS-foreign') /reset | Out-Null }
    foreach ($link in @(@($junction) + @($movedItems))) {
        if ($link -and (Test-Path -LiteralPath $link)) { [IO.Directory]::Delete($link) }
    }
}

# ---- Toolkit: success only when it is one ----
& {
    Invoke-Expression (Get-ScriptFunctionText -Path (Join-Path $toolkitDir 'Manage-Apps.ps1') -Name 'Invoke-WingetClean')
    $wingetExe = Join-Path $env:SystemRoot 'System32\cmd.exe'
    $rcOk = Invoke-WingetClean -Arguments @('/c', 'echo Successfully installed') 6>$null
    $rcKo = Invoke-WingetClean -Arguments @('/c', 'echo Failed& exit 5') 6>$null
    Assert-True ($rcOk -is [int] -and $rcOk -eq 0 -and $rcKo -eq 5) 'Invoke-WingetClean returns only the exit code'

    Invoke-Expression (Get-ScriptFunctionText -Path (Join-Path $toolkitDir 'Toggle-Peripherals.ps1') -Name 'Switch-ServiceState')
    function Get-Service { 'present' }
    function Get-CimInstance { [PSCustomObject]@{ StartMode = 'Disabled'; State = 'Stopped' } }
    function Set-Service { throw 'access denied' }
    function Start-Service { }
    Assert-True ((Switch-ServiceState -ServiceName 'FakeSvc' 6>$null) -eq $false) 'Toggle-Peripherals reports a failed toggle'
}

$pfYml = Get-Content -LiteralPath (Join-Path $repoRoot 'src\Configuration\tweaks\00-preflight-backup\main.yml') -Raw
Assert-True ($pfYml -match "handleExitCodes:\s*\{'!0':\s*halt\}") 'Preflight failure halts the playbook'
$edgeText = Get-Content -LiteralPath (Join-Path $execDir 'scripts\04-manage-edge.ps1') -Raw
Assert-True ($edgeText.LastIndexOf('Test-Path -LiteralPath $edgeExe') -gt $edgeText.IndexOf('Start-Process') -and $edgeText.IndexOf('-Level OK') -gt $edgeText.LastIndexOf('Test-Path -LiteralPath $edgeExe')) 'Edge removal logs OK only after checking that msedge.exe is gone'

$nonAscii = @(Get-ChildItem -Path $repoRoot -Filter '*.ps1' -Recurse | Where-Object { [IO.File]::ReadAllText($_.FullName) -match '[^\x00-\x7F]' } | ForEach-Object { $_.Name })
Assert-True ($nonAscii.Count -eq 0) ("All .ps1 files are pure ASCII (offenders: {0})" -f ($nonAscii -join ', '))
