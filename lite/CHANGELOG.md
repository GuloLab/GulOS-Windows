# Changelog

All notable changes to **GulOS Lite** are documented here.

## [0.1.0] - 2026-12-29

### Added
- Initial **GulOS Lite** AME Wizard `0.8.4` playbook (bilingual EN/FR, 14 `FeaturePages`).
- Dual-OS Safe In-Place support for Windows 10 `22H2` (`19045`) and Windows 11 `22H2`-`26H2` (`22621`, `22631`, `26100`, `26200`, `26300`), Home & Pro.
- Zero-compromise security policy (Defender, Firewall, UAC, VBS/HVCI, BitLocker, Windows Update security patches kept intact; `UCPD.sys` untouched).
- Lightening modules for low-spec hardware: visual presets (`Lite` / `Ultra` keeping ClearType), storage optimization (`CompactOS`, optional hibernation off, safe cache cleanup), optional non-security services (`WSearch`, `SysMain`, `Spooler`, `bthserv`), and curated lightweight software catalog (7-Zip, SumatraPDF, Notepad++, WizTree, VLC, mpv, CROW with SHA-256 verification).
- Native WPF NoConsole **GulOS Lite Toolkit** with offline HTML guides (`help-fr.html` / `help-en.html`), Desktop & Start Menu shortcuts, drift checker, storage manager, visual/service toggles, and baseline restore.
- Official **GulOS LITE** art direction (*Vigilance Légère*, **Slate & Mint-Emerald** `#0F1419` / `#34D399`, `assets/brand/DA-LITE.md`) with multi-resolution branding (`1920x1080`, `2560x1440`, `3840x2160`, `3440x1440`, `5120x1440`) and DPI-aware per-monitor `IDesktopWallpaper` assignment (logo on primary monitor, clean background on secondary monitors).
