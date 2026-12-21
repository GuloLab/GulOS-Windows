# GulOS OSINT Toolkit - Case Workspace & SHA-256 Chain of Custody
# Supports -SelfTestDir for automated non-destructive verification.

param(
    [string]$SelfTestDir = ''
)

$ErrorActionPreference = 'Continue'
$casesRoot = 'C:\OSINT-Cases'

function New-OsintCase {
    param(
        [Parameter(Mandatory = $true)][string]$Root,
        [Parameter(Mandatory = $true)][string]$CaseName
    )
    $safeName = ($CaseName -replace '[^a-zA-Z0-9_\-]', '-').Trim('-')
    if ([string]::IsNullOrWhiteSpace($safeName)) { $safeName = 'case' }
    $stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMdd-HHmmZ')
    $casePath = Join-Path $Root ("{0}_{1}" -f $stamp, $safeName)

    foreach ($sub in @('01-evidence', '02-screenshots', '03-metadata', '04-notes', '05-exports')) {
        New-Item -ItemType Directory -Path (Join-Path $casePath $sub) -Force | Out-Null
    }
    $logText = @(
        "# Case Log: $safeName",
        "",
        ("- Created (UTC): {0}" -f (Get-Date).ToUniversalTime().ToString('yyyy-MM-dd HH:mm:ssZ')),
        ("- Workspace: $casePath"),
        "",
        "## Timeline / Notes",
        "- "
    ) -join "`r`n"
    Set-Content -LiteralPath (Join-Path $casePath 'case-log.md') -Value $logText -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $casePath 'hashes-sha256.txt') -Value '' -Encoding ASCII
    return $casePath
}

function Update-CaseHashes {
    param([Parameter(Mandatory = $true)][string]$CasePath)
    $evDir = Join-Path $CasePath '01-evidence'
    $outFile = Join-Path $CasePath 'hashes-sha256.txt'
    $lines = New-Object System.Collections.Generic.List[string]
    if (Test-Path -LiteralPath $evDir) {
        $files = Get-ChildItem -LiteralPath $evDir -File -Recurse | Sort-Object FullName
        foreach ($f in $files) {
            $rel = $f.FullName.Substring($evDir.Length).TrimStart('\')
            $h = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
            $lines.Add(("{0}  {1}" -f $h, $rel)) | Out-Null
        }
    }
    $lines -join "`r`n" | Set-Content -LiteralPath $outFile -Encoding ASCII
    return $lines.Count
}

function Test-CaseHashes {
    param([Parameter(Mandatory = $true)][string]$CasePath)
    $evDir = Join-Path $CasePath '01-evidence'
    $hashFile = Join-Path $CasePath 'hashes-sha256.txt'
    if (-not (Test-Path -LiteralPath $hashFile)) { return @{ Ok = $false; Checked = 0; Mismatches = @('Missing hashes-sha256.txt') } }
    $entries = Get-Content -LiteralPath $hashFile | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    $mismatches = @()
    $checked = 0
    foreach ($line in $entries) {
        if ($line -match '^([0-9a-fA-F]{64})\s{2}(.+)$') {
            $expected = $matches[1].ToLowerInvariant()
            $rel = $matches[2]
            $full = Join-Path $evDir $rel
            $checked++
            if (-not (Test-Path -LiteralPath $full)) {
                $mismatches += ("MISSING: {0}" -f $rel)
            } else {
                $actual = (Get-FileHash -LiteralPath $full -Algorithm SHA256).Hash.ToLowerInvariant()
                if ($actual -ne $expected) {
                    $mismatches += ("MODIFIED: {0}" -f $rel)
                }
            }
        }
    }
    return @{ Ok = ($mismatches.Count -eq 0); Checked = $checked; Mismatches = $mismatches }
}

if (-not [string]::IsNullOrWhiteSpace($SelfTestDir)) {
    $caseDir = New-OsintCase -Root $SelfTestDir -CaseName 'selftest-case'
    $sample = Join-Path $caseDir '01-evidence\sample.txt'
    Set-Content -LiteralPath $sample -Value 'original-evidence-data' -Encoding ASCII
    $count = Update-CaseHashes -CasePath $caseDir
    $okRes = Test-CaseHashes -CasePath $caseDir
    Set-Content -LiteralPath $sample -Value 'tampered-evidence-data' -Encoding ASCII
    $tamperRes = Test-CaseHashes -CasePath $caseDir

    if ($count -eq 1 -and $okRes.Ok -and (-not $tamperRes.Ok)) {
        Write-Output 'CaseWorkspace SelfTest OK (hash generation, integrity PASS, tamper detection PASS).'
        exit 0
    } else {
        Write-Error ("CaseWorkspace SelfTest FAILED (count={0}, ok={1}, tamperOk={2})" -f $count, $okRes.Ok, $tamperRes.Ok)
        exit 1
    }
}

if (-not (Test-Path -LiteralPath $casesRoot)) {
    New-Item -ItemType Directory -Path $casesRoot -Force | Out-Null
}

while ($true) {
    Write-Host ''
    Write-Host '--- OSINT Case Workspace Manager ---' -ForegroundColor Cyan
    Write-Host ("Cases root: {0}" -f $casesRoot)
    Write-Host '  1. Create new UTC-timestamped case workspace'
    Write-Host '  2. Generate / update SHA-256 hashes for a case (01-evidence)'
    Write-Host '  3. Verify SHA-256 integrity of a case'
    Write-Host '  4. Archive a case workspace to ZIP (unencrypted)'
    Write-Host '  5. Archive a case workspace to ENCRYPTED .7z (AES-256 + encrypted filenames)'
    Write-Host '  6. Open C:\OSINT-Cases in Explorer'
    Write-Host '  0. Back'
    $c = Read-Host 'Select'

    switch ($c) {
        '1' {
            $name = Read-Host 'Enter short case identifier (e.g. domain-audit)'
            $path = New-OsintCase -Root $casesRoot -CaseName $name
            Write-Host ("Created case workspace: {0}" -f $path) -ForegroundColor Green
        }
        '2' {
            $dirs = @(Get-ChildItem -LiteralPath $casesRoot -Directory | Sort-Object Name -Descending)
            if ($dirs.Count -eq 0) { Write-Host 'No cases found.' -ForegroundColor Yellow; continue }
            for ($i = 0; $i -lt $dirs.Count; $i++) { Write-Host ("  [{0}] {1}" -f ($i + 1), $dirs[$i].Name) }
            $sel = Read-Host 'Select case'
            if ($sel -match '^\d+$' -and [int]$sel -ge 1 -and [int]$sel -le $dirs.Count) {
                $n = Update-CaseHashes -CasePath $dirs[[int]$sel - 1].FullName
                Write-Host ("Hashed {0} evidence file(s)." -f $n) -ForegroundColor Green
            }
        }
        '3' {
            $dirs = @(Get-ChildItem -LiteralPath $casesRoot -Directory | Sort-Object Name -Descending)
            if ($dirs.Count -eq 0) { Write-Host 'No cases found.' -ForegroundColor Yellow; continue }
            for ($i = 0; $i -lt $dirs.Count; $i++) { Write-Host ("  [{0}] {1}" -f ($i + 1), $dirs[$i].Name) }
            $sel = Read-Host 'Select case'
            if ($sel -match '^\d+$' -and [int]$sel -ge 1 -and [int]$sel -le $dirs.Count) {
                $res = Test-CaseHashes -CasePath $dirs[[int]$sel - 1].FullName
                if ($res.Ok) {
                    Write-Host ("INTEGRITY OK ({0} file(s) verified)." -f $res.Checked) -ForegroundColor Green
                } else {
                    Write-Host ("INTEGRITY FAILURE ({0} issue(s)):" -f $res.Mismatches.Count) -ForegroundColor Red
                    foreach ($m in $res.Mismatches) { Write-Host ("  - {0}" -f $m) -ForegroundColor Red }
                }
            }
        }
        '4' {
            $dirs = @(Get-ChildItem -LiteralPath $casesRoot -Directory | Sort-Object Name -Descending)
            if ($dirs.Count -eq 0) { Write-Host 'No cases found.' -ForegroundColor Yellow; continue }
            for ($i = 0; $i -lt $dirs.Count; $i++) { Write-Host ("  [{0}] {1}" -f ($i + 1), $dirs[$i].Name) }
            $sel = Read-Host 'Select case to archive'
            if ($sel -match '^\d+$' -and [int]$sel -ge 1 -and [int]$sel -le $dirs.Count) {
                $target = $dirs[[int]$sel - 1]
                $zipOut = Join-Path $casesRoot ("{0}.zip" -f $target.Name)
                Compress-Archive -Path $target.FullName -DestinationPath $zipOut -Force
                Write-Host ("Archive created: {0}" -f $zipOut) -ForegroundColor Green
            }
        }
        '5' {
            $sz = Get-Command -Name '7z.exe' -ErrorAction SilentlyContinue
            if ($null -eq $sz) {
                Write-Host '7z.exe not found. Install 7-Zip via winget (7zip.7zip) for AES-256 encrypted archives.' -ForegroundColor Yellow
                continue
            }
            $dirs = @(Get-ChildItem -LiteralPath $casesRoot -Directory | Sort-Object Name -Descending)
            if ($dirs.Count -eq 0) { Write-Host 'No cases found.' -ForegroundColor Yellow; continue }
            for ($i = 0; $i -lt $dirs.Count; $i++) { Write-Host ("  [{0}] {1}" -f ($i + 1), $dirs[$i].Name) }
            $sel = Read-Host 'Select case to encrypt'
            if ($sel -match '^\d+$' -and [int]$sel -ge 1 -and [int]$sel -le $dirs.Count) {
                $sec = Read-Host 'Enter archive passphrase' -AsSecureString
                $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec)
                try {
                    $plain = [Runtime.InteropServices.Marshal]::PtrToStringAuto($bstr)
                    if ([string]::IsNullOrWhiteSpace($plain)) {
                        Write-Host 'Empty passphrase rejected.' -ForegroundColor Yellow
                    } else {
                        $target = $dirs[[int]$sel - 1]
                        $out7z = Join-Path $casesRoot ("{0}.7z" -f $target.Name)
                        & $sz.Source a -t7z -mhe=on "-p$plain" -mx=7 $out7z $target.FullName | Out-Null
                        if ($LASTEXITCODE -eq 0) {
                            Write-Host ("Encrypted AES-256 archive created: {0}" -f $out7z) -ForegroundColor Green
                        } else {
                            Write-Host ("7z failed with exit code {0}" -f $LASTEXITCODE) -ForegroundColor Red
                        }
                    }
                } finally {
                    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
                }
            }
        }
        '6' { Start-Process explorer.exe -ArgumentList $casesRoot }
        '0' { return }
        default { Write-Host 'Invalid choice.' -ForegroundColor Yellow }
    }
}
