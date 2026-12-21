# Changelog

## [0.1.0] - 2026-12-21

### Added
- Standalone **GulOS OSINT** Windows 11 24H2/25H2/26H2 AME Wizard playbook (`EN` / `FR`).
- Official **GulOS OSINT** art direction (*Cobalt-Petrol & Cyan-Glacier*, Proposition 5 *Optique Polaire*), opt-in wallpaper/lockscreen/`#18E8F5` accent, `Toggle-Branding.ps1` and `appearance.json` backup/restore.
- Full immutable baseline backup (`services`, `tasks`, `DNS`, original hardware `MAC`, `timezone`, `network profiles`, `registry manifest`, offline `before.json`).
- **GulOS OSINT Toolkit** (3-column bilingual GUI + CLI): `Toggle-MacSpoof`, `Toggle-KillSwitch`, `Check-OpsecLeaks` (offline by default + online opt-in), `Toggle-NetworkHardening`, `Manage-CaseWorkspace` (UTC + SHA-256 chain), `Inspect-Metadata` (`_clean` copy), `Clean-OpsecTraces`, `Toggle-TimezoneLocale`, `New-OsintBrowserProfile` (isolated & ephemeral), `Manage-OsintPythonEnv` (isolated venv), `Restore-Baseline`.
- Opt-in OSINT browser & tool suite via `winget` (`Mullvad Browser`, `Tor Browser`, `LibreWolf`, `Firefox`, `WireGuard`, `Mullvad VPN`, `Wireshark`, `Nmap`, `KeePassXC`, `ExifTool`, `Obsidian`, `7-Zip`, `Greenshot`, `Python 3.12 + Git`, `yt-dlp + FFmpeg`).
- Automated non-destructive test suite (`tests/Run-Tests.ps1`) and GitHub Actions CI/Release workflows.
