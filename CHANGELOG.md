# Changelog

## [0.1.0] - 2026-12-21

### Fixed
- **WFP-correct VPN Kill-Switch** (`Toggle-KillSwitch.ps1` & `Restore-Baseline.ps1`): switched from conflicting `-Action Block` rule to `DefaultOutboundAction=Block` + explicit `Allow` rules and `killswitch-state.json` backup/restore.
- Safe ephemeral browser profile cleanup in `New-OsintBrowserProfile.ps1` (guards against stub/child processes returning in `< 3s`).

### Added
- Opt-in hardened Gecko `user.js` (WebRTC/geo/battery/telemetry off + `resistFingerprinting`) in `New-OsintBrowserProfile.ps1`.
- Offline `ListeningPorts` (+ sensitive port warnings), `BitLocker`, `VirtualMachine` detection, and `MacStatus` (`SPOOFED`/`ORIGINAL`) + opt-in IPv6 leak check in `Check-OpsecLeaks.ps1`.
- Encrypted `.7z` AES-256 (`-mhe=on`, encrypted filenames) case archiving in `Manage-CaseWorkspace.ps1`.
- Post-Windows Update **`Check-Drift.ps1`** (read-only `-CheckOnly` + interactive re-apply) integrated into GUI & CLI.
- Windows 11 Home notice for `PersonalizationCSP` lockscreen policy.

### Changed
- Batched CIM/ScheduledTask queries in `00-preflight-backup.ps1` and explicit `winget` install scopes (`machine` / `user` / `auto`) in `04-install-tools.ps1`.
- Deferred `Get-QuickStatus` to `Add_Shown` in `GulOS-OSINT-GUI.ps1` with a **Refresh** button.

### Added
- Standalone **GulOS OSINT** Windows 11 24H2/25H2/26H2 AME Wizard playbook (`EN` / `FR`).
- Official **GulOS OSINT** art direction (*Cobalt-Petrol & Cyan-Glacier*, Proposition 5 *Optique Polaire*), opt-in wallpaper/lockscreen/`#18E8F5` accent, `Toggle-Branding.ps1` and `appearance.json` backup/restore.
- Full immutable baseline backup (`services`, `tasks`, `DNS`, original hardware `MAC`, `timezone`, `network profiles`, `registry manifest`, offline `before.json`).
- **GulOS OSINT Toolkit** (3-column bilingual GUI + CLI): `Toggle-MacSpoof`, `Toggle-KillSwitch`, `Check-OpsecLeaks` (offline by default + online opt-in), `Toggle-NetworkHardening`, `Manage-CaseWorkspace` (UTC + SHA-256 chain), `Inspect-Metadata` (`_clean` copy), `Clean-OpsecTraces`, `Toggle-TimezoneLocale`, `New-OsintBrowserProfile` (isolated & ephemeral), `Manage-OsintPythonEnv` (isolated venv), `Restore-Baseline`.
- Opt-in OSINT browser & tool suite via `winget` (`Mullvad Browser`, `Tor Browser`, `LibreWolf`, `Firefox`, `WireGuard`, `Mullvad VPN`, `Wireshark`, `Nmap`, `KeePassXC`, `ExifTool`, `Obsidian`, `7-Zip`, `Greenshot`, `Python 3.12 + Git`, `yt-dlp + FFmpeg`).
- Automated non-destructive test suite (`tests/Run-Tests.ps1`) and GitHub Actions CI/Release workflows.
