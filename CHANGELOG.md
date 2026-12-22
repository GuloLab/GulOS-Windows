# Changelog

All notable changes to **GulOS FOR WINDOWS Playbook** are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.3.0] - 2026-12-22

### Added
- WPF **GulOS Toolkit** replacing the WinForms window: in-app dialogs with live output, offline EN/FR help, silent launcher (no console) and Desktop shortcut.
- Per-monitor wallpapers adapted to each screen (GulOS wallpaper on the primary display, lockscreen art on the others).
- `scripts\check-release.ps1`: a release stops when tag, playbook version and changelog disagree.

### Security
- `C:\ProgramData\GulOS` is now writable by SYSTEM, Administrators and TrustedInstaller only; links and files planted by a standard user are moved aside before anything is trusted.
- `Restore-Baseline` no longer imports `.reg` files: it only writes values that GulOS manages.

### Fixed
- **Restore Baseline now really reverts GulOS**: every registry value (existing or absent, type, data) is saved in `registry-values.json` and restored one by one, including accent colors, power overlays and keys created by GulOS. Baselines made by v0.2.0 stay supported; values they never saved are listed instead of being ignored.
- DNS is restored by adapter GUID instead of interface index, and IPv6-only static DNS is no longer lost.
- Installation stops before any change when the baseline backup fails; an interrupted backup can no longer pass for a valid one.
- Edge and OneDrive removal are checked on disk; when Windows refuses to remove Edge, the report says so and debloat policies are applied.
- Restore, toggles, drift re-apply and app installs report failures (exit code 1) instead of claiming success; successful winget installs are no longer run twice.
- Modern Standby is no longer detected on PCs where S0 is unavailable.
- Closing a Toolkit window during a change asks for confirmation.
- Widgets and legacy AppCompat tasks are handled without errors on 26H2, where Windows protects or removes them.
- DoH setup checks name resolution afterwards and rolls back to DHCP DNS when it fails.
- Installers run in the signed-in user's context, and feature page texts respect AME Wizard 0.8.4 limits.
- Driver updates allowed in the Toolkit are no longer reported as drift, nor blocked again by re-apply.
- A release publishes only the packages of its own version, all listed in `SHA256SUMS.txt`; `playbook.conf`, Toolkit, logs and reports show the same version.

### Changed
- CROW (GuloLab) replaces ShareX in the optional apps, installed after a SHA-256 check.
- WPAD is turned off with `DisableWpad`, the value documented by Microsoft for WinHTTP; `WpadOverride` is not documented.
- The DNS page says that Windows falls back to plain DNS when DoH fails.
- The version is written only in `src\playbook.conf.template`; `build-apbx.ps1` no longer accepts `-Version`.
- Sharper 1440p, 4K and ultra-wide wallpapers.

### Removed
- MMCSS `GPU Priority`, `SFIO Priority` and `Priority`: Microsoft documents the first two as unused, and the third as ignored when the category is High.
- `NoAutoRebootWithLoggedOnUsers`: Microsoft says legacy restart policies do not apply to Windows 11 and may block update restarts.

## [0.2.0] - 2026-12-21

### Added
- Optional gaming runtimes (VC++ 2015-2022, DirectX) and essential apps through `winget`: NanaZip, PowerToys, EarTrumpet, VLC, KeePassXC, Notepad++ and ShareX.
- **App manager** in GulOS Toolkit (`Manage-Apps.ps1`).
- Opt-in removal of Power Automate Desktop, Dev Home and Quick Assist; the Phone Link option also removes Cross-Device.

### Changed
- Provisioned Appx packages are removed before user packages.

## [0.1.0] - 2026-12-21

### Added
- Initial **Safe In-Place** Windows 11 24H2 (`26100`) / 25H2 (`26200`) / 26H2 (`26300`) AME Wizard playbook (`EN` and `FR` builds from a single source).
- Modern AME Wizard entry point `Configuration\main.yml` plus legacy `custom.yml` delegating wrapper, `NoPendingUpdates` + `DefenderToggled` requirements, and UI descriptions constrained to <= 85 characters.
- Immutable baseline backup (`services.json`, `tasks.json`, `power.json`, `dns.json`, `appearance.json`, `registry-manifest.json`, targeted `.reg` exports) and System Restore point creation.
- Telemetry, CEIP, AppCompat, ads/suggestions, Copilot/Recall/Widgets and LLMNR/WPAD reduction while keeping Defender, Firewall, SmartScreen, UAC, VBS/HVCI and Windows Update security intact.
- Opt-in encrypted DNS (DoH) for active physical DHCP adapters only (VPN/virtual/static DNS skipped) and optional Wi-Fi MAC randomization.
- Strict exact-match Appx bloatware removal, Edge uninstall safeguard (WebView2 preserved), and OneDrive preservation options.
- **GulOS Toolkit** (`Audit-System`, `Toggle-VBS`, `Toggle-WUDrivers`, `Toggle-MPO`, `Toggle-Peripherals`, `Toggle-Branding`, `Restore-Baseline`).
- Official **GulOS FOR WINDOWS** (*Orange Dawn / Dusk*, *Prisme d'Aube*) art direction pack, icons, wallpaper, lockscreen and optional `#FF7A2F` dark theme accent.
- Automated non-destructive test suite (`tests/Run-Tests.ps1`), validator (`scripts/validate-playbook.ps1`), APBX builder (`scripts/build-apbx.ps1`), GitHub Actions CI & Release workflows, and bilingual EN/FR documentation.
- Bilingual EN/FR **GulOS Toolkit** with automatic language detection (`Assets\lang.txt` injected per `.apbx` build) and live `EN / FR` switcher.
- Native WinForms **GulOS Toolkit GUI** (`GulOS-Toolkit-GUI.ps1`) styled with the official **Orange Dawn / Dusk** palette (`#120E1D`, `#1F1830`, `#FF7A2F`, `#FFE2C4`) and headless `-SelfTest` validation (`Launch-Toolkit.cmd --cli` keeps CLI mode accessible).
- Optional privacy browser installer via `winget` (`install-firefox`, `install-brave`, `install-librewolf`) executed **before** Edge removal safeguard checks.
- Optional **`GulOS Laptop Balanced`** power profile (`power-laptop`) preserving battery efficiency on DC while keeping AC responsive.
- Enhanced validator checks for `RadioPage` `DefaultOption` integrity, Toolkit EN/FR string parity, and `browsers.yml -> edge-debloat.yml` ordering.
- Windows 11 **Home** parity for driver update exclusion (`DriverSearching\SearchOrderConfig=0` & `PreventDeviceMetadataFromNetwork=1`) plus explicit Home edition notice on `PersonalizationCSP` lockscreen.
- Windowed gaming Flip Model optimization (`DirectXUserGlobalSettings = SwapEffectUpgradeEnable=1;`) and `GamingHealth` + `-MarkdownOut` export in `Audit-System.ps1`.
- Modern Standby (`S0ix`) Power Mode Overlay support (`ActiveOverlayAcPowerScheme` / `ActiveOverlayDcPowerScheme`) in `05-configure-power.ps1`.
- Post-Windows Update **`Check-Drift.ps1`** (read-only `-CheckOnly` + interactive re-apply) integrated into Toolkit GUI and CLI.

### Changed
- Batched `Get-CimInstance Win32_Service` and `Get-ScheduledTask` queries in `Audit-System.ps1` and `00-preflight-backup.ps1` for substantially faster execution.
- Deferred `Get-QuickStatus` to `Add_Shown` in `GulOS-Toolkit-GUI.ps1` with a dedicated **Refresh** button for instant window startup.
- Targeted `Get-AppxPackage -Name` for small removal lists and explicit `winget` install scopes (`machine` / `user`) in `04-install-browsers.ps1`.
