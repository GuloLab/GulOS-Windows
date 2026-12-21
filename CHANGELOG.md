# Changelog

All notable changes to **GulOS FOR WINDOWS Playbook** are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Bilingual EN/FR **GulOS Toolkit** with automatic language detection (`Assets\lang.txt` injected per `.apbx` build) and live `EN / FR` switcher.
- Native WinForms **GulOS Toolkit GUI** (`GulOS-Toolkit-GUI.ps1`) styled with the official **Orange Dawn / Dusk** palette (`#120E1D`, `#1F1830`, `#FF7A2F`, `#FFE2C4`) and headless `-SelfTest` validation (`Launch-Toolkit.cmd --cli` keeps CLI mode accessible).
- Optional privacy browser installer via `winget` (`install-firefox`, `install-brave`, `install-librewolf`) executed **before** Edge removal safeguard checks.
- Optional **`GulOS Laptop Balanced`** power profile (`power-laptop`) preserving battery efficiency on DC while keeping AC responsive.
- Enhanced validator checks for `RadioPage` `DefaultOption` integrity, Toolkit EN/FR string parity, and `browsers.yml -> edge-debloat.yml` ordering.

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
