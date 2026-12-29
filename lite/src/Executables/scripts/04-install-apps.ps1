# GulOS Lite - 04 Install Optional Lightweight Essentials
# Installs selected lightweight utilities via winget or SHA-256 verified GitHub release (CROW).

param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('7Zip', 'SumatraPDF', 'NotepadPP', 'WizTree', 'VLC', 'mpv', 'CROW')]
    [string]$App
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Path $MyInvocation.MyCommand.Path -Parent
. (Join-Path $scriptDir 'common.ps1')

Repair-CurrentUserEnvironment

if ($App -eq 'CROW') {
    Write-GulOSLog -Component 'apps' -Message 'Installing CROW from GuloLab/CROW with SHA-256 verification...'
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $apiUrl = 'https://api.github.com/repos/GuloLab/CROW/releases/latest'
        $headers = @{ 'User-Agent' = 'GulOS-Lite-Installer' }
        $release = Invoke-RestMethod -Uri $apiUrl -Headers $headers -TimeoutSec 20 -ErrorAction Stop
        $setupAsset = $release.assets | Where-Object { $_.name -match '(?i)setup.*\.exe$' -or $_.name -match '(?i)\.exe$' } | Select-Object -First 1
        $sumsAsset = $release.assets | Where-Object { $_.name -eq 'SHA256SUMS.txt' } | Select-Object -First 1
        if ($null -eq $setupAsset -or $null -eq $sumsAsset) {
            Write-GulOSLog -Level WARN -Component 'apps' -Message 'CROW release missing installer or SHA256SUMS.txt; skipping for safety.'
            exit 0
        }

        $tmpDir = Join-Path ([IO.Path]::GetTempPath()) ("GulOS-Lite-CROW-{0}" -f [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null
        try {
            $exePath = Join-Path $tmpDir $setupAsset.name
            $sumsPath = Join-Path $tmpDir 'SHA256SUMS.txt'
            Invoke-WebRequest -Uri $sumsAsset.browser_download_url -Headers $headers -OutFile $sumsPath -UseBasicParsing -TimeoutSec 30 -ErrorAction Stop
            Invoke-WebRequest -Uri $setupAsset.browser_download_url -Headers $headers -OutFile $exePath -UseBasicParsing -TimeoutSec 120 -ErrorAction Stop

            $expectedHash = ''
            foreach ($line in (Get-Content -LiteralPath $sumsPath)) {
                if ($line -match '^\s*([0-9a-fA-F]{64})\s+\*?(.+?)\s*$') {
                    if ($Matches[2] -eq $setupAsset.name) {
                        $expectedHash = $Matches[1].ToLowerInvariant()
                        break
                    }
                }
            }
            if ([string]::IsNullOrWhiteSpace($expectedHash)) {
                Write-GulOSLog -Level WARN -Component 'apps' -Message 'SHA256SUMS.txt did not contain matching hash for CROW installer; aborting install.'
                exit 0
            }
            $actualHash = (Get-FileHash -LiteralPath $exePath -Algorithm SHA256).Hash.ToLowerInvariant()
            if ($actualHash -ne $expectedHash) {
                Write-GulOSLog -Level WARN -Component 'apps' -Message ("CROW SHA-256 mismatch (expected {0}, got {1}); aborting." -f $expectedHash, $actualHash)
                exit 0
            }
            Start-Process -FilePath $exePath -ArgumentList '/VERYSILENT', '/NORESTART' -Wait -WindowStyle Hidden
            Write-GulOSLog -Level OK -Component 'apps' -Message ("CROW installed after SHA-256 check ({0})." -f $setupAsset.name)
        } finally {
            if (Test-Path -LiteralPath $tmpDir) {
                Remove-Item -LiteralPath $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
            }
        }
    } catch {
        Write-GulOSLog -Level WARN -Component 'apps' -Message ("CROW install failed: {0}" -f $_.Exception.Message)
    }
    exit 0
}

$catalog = @{
    '7Zip'       = @{ Id = '7zip.7zip';                 Name = '7-Zip' }
    'SumatraPDF' = @{ Id = 'SumatraPDF.SumatraPDF';     Name = 'SumatraPDF' }
    'NotepadPP'  = @{ Id = 'Notepad++.Notepad++';       Name = 'Notepad++' }
    'WizTree'    = @{ Id = 'AntibodySoftware.WizTree';  Name = 'WizTree' }
    'VLC'        = @{ Id = 'VideoLAN.VLC';              Name = 'VLC Media Player' }
    'mpv'        = @{ Id = 'shinchiro.mpv';             Name = 'mpv' }
}

$wingetExe = Find-WingetExe
if ([string]::IsNullOrWhiteSpace($wingetExe)) {
    Write-GulOSLog -Level WARN -Component 'apps' -Message ("winget.exe not available (common on fresh Win10 22H2); skipping {0}." -f $App)
    exit 0
}

$item = $catalog[$App]
$null = Invoke-WingetInstallPackage -WingetPath $wingetExe -PackageId $item.Id -DisplayName $item.Name -Component 'apps'
exit 0
