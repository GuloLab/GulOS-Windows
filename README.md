<p align="center">
  <img src="assets/brand/logo-512.png" alt="GulOS OSINT logo" width="180" />
</p>

<h1 align="center">GulOS OSINT</h1>

<p align="center">
  <a href="README.fr.md">🇫🇷 Lire en français</a>
</p>

**GulOS OSINT** is a standalone, modular, **lawful OSINT & OPSEC** Windows 11 playbook for **AME Wizard** (`.apbx`), supporting **Windows 11 24H2 (`26100`), 25H2 (`26200`) and 26H2 (`26300`), Home & Pro**.

> **Honest OPSEC Notice**: Windows reduces its attack surface and accidental leaks with this playbook, **but it is not Whonix or Tails**. For high-tier anonymity or untrusted files/links, always use disposable Linux VMs, Whonix, or Tails.

## Highlights

- **Intact Windows security**: Defender, Firewall, SmartScreen, UAC, VBS/HVCI and security updates remain ON.
- **Anti-leak defaults**: telemetry, CEIP, ads, Copilot, Recall, Widgets, LLMNR, WPAD and Wi-Fi Sense disabled.
- **Opt-in network hardening**: Public profile, NetBIOS/mDNS/IPv6 toggles, Wi-Fi MAC randomization, DoH (physical DHCP only — VPN/WSL/static DNS untouched).
- **Opt-in OSINT suite (`winget`)**: Mullvad Browser, Tor Browser, LibreWolf, Firefox (installed before Edge removal check), WireGuard, Mullvad VPN, Wireshark, Nmap, KeePassXC, ExifTool, Obsidian, 7-Zip, CROW (GuloLab), Python 3.12 + Git, yt-dlp + FFmpeg.
- **Comprehensive `GulOS OSINT Toolkit`** (bilingual EN/FR 3-column WinForms GUI + CLI, plug-and-play `theme.json`):
  - Reversible **MAC Spoofing** (valid LAA unicast + original hardware MAC restore)
  - Reversible **VPN Firewall Kill-Switch** (`GulOS-OSINT-KS-*` rules)
  - **OPSEC & Leak Audit** (100% offline by default, `-OnlineCheck` opt-in)
  - **Case Workspace** (`C:\OSINT-Cases\`, UTC-timestamped, SHA-256 chain of custody)
  - **Metadata Inspector & Safe Cleaner** (writes `_clean` copies, never alters originals)
  - **Isolated & Ephemeral Browser Profiles** (auto-wiped disposable sessions)
  - **Isolated Python OSINT Venv** (`C:\OSINT-Tools\venv\`)
  - **Local Trace Cleaner**, **Timezone UTC Toggle**, **Full Baseline Restore**

## Quick Build & Test

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\Run-Tests.ps1
```

To run **AME Wizard / AME Beta** locally without committing its proprietary binary: download it from https://ameliorated.io/, extract it into `tools\AME-Wizard\` (gitignored), and run `Launch-AME-Wizard.cmd` (or `.\scripts\launch-ame-wizard.ps1`).

## Visual Identity (Cobalt-Petrol & Cyan-Glacier)

<p align="center">
  <img src="assets/brand/preview-osint-suite.png" alt="GulOS OSINT Cobalt-Petrol & Cyan-Glacier art direction preview" width="820" />
</p>

- **Emblem**: *Optique Polaire* (GuloLab wolverine family — zero red/orange).
- **Palette**: Petrol night `#071118` · Deep petrol `#0D2536` · Cobalt steel `#1B3F59` · Cyan-Glacier `#18E8F5` · Frost white `#E8FAFC`.
- **Opt-in only**: wallpaper, lockscreen and dark mode + `#18E8F5` accent are **unchecked by default** and reversible via `Toggle-Branding.ps1` / `Restore-Baseline.ps1`.
- Full specification: [assets/brand/DA-OSINT.md](assets/brand/DA-OSINT.md).

## Documentation

- [Architecture](docs/en/architecture.md)
- [Threat Model & Limits](docs/en/threat-model.md)
- [Tweak Matrix](docs/en/tweak-matrix.md)
- [Toolkit Guide](docs/en/toolkit-guide.md)
- [VM Testing Protocol](docs/en/vm-testing.md)

Licensed under **GPL-3.0** ([LICENSE](LICENSE)) — **GuloLab**.
