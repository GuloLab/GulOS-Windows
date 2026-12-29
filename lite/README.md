<p align="center">
  <img src="assets/brand/logo-512.png" alt="GulOS LITE logo" width="180" />
</p>

<h1 align="center">GulOS LITE (Windows 10 / 11)</h1>

<p align="center">
  <a href="README.fr.md">🇫🇷 Lire en français</a>
</p>

Lightweight, Safe In-Place **AME Wizard** playbook by **GuloLab** crafted for **low-spec and older hardware** (4-8 GB RAM, 2-4 core CPUs, 64 GB eMMC / small SSD / HDD, integrated GPUs) — **with zero security compromises**.

- Supported OS: **Windows 10 22H2 (19045)** and **Windows 11 22H2-26H2 (22621, 22631, 26100, 26200, 26300)** — Home & Pro.
- Security kept 100% intact: Windows Defender (Real-Time, AV, Cloud, SmartScreen), Windows Firewall, UAC, **VBS/HVCI untouched**, BitLocker, and Windows Update security patches. `UCPD.sys` is never modified.
- Reversible by design: atomic baseline backup (`C:\ProgramData\GulOS-Lite\Backups\baseline`) + native WPF NoConsole **GulOS Lite Toolkit** with Desktop & Start Menu shortcuts.

See [README.fr.md](README.fr.md) for French documentation, [docs/en/tweak-matrix.md](docs/en/tweak-matrix.md) for the complete tweak matrix.

## Visual Identity (Slate & Mint-Emerald)

<p align="center">
  <img src="assets/brand/preview-lite-suite.png" alt="GulOS LITE Slate & Mint-Emerald art direction preview" width="820" />
</p>

- **Emblem**: *Vigilance Légère* (GuloLab wolverine family, clean slate shoulder without chevron).
- **Palette**: Night slate `#0F1419` · Steel slate `#22303C` · Mint-Emerald `#34D399` · Mint mist `#E2FBF0`.
- **Opt-in only**: wallpaper, lockscreen, and dark mode + `#34D399` accent are **unchecked by default** in AME Wizard and reversible via `GulOS Lite Toolkit` or `Restore Baseline`.
- Full specification: [assets/brand/DA-LITE.md](assets/brand/DA-LITE.md).

## Build & Verify

```powershell
powershell -STA -NoProfile -ExecutionPolicy Bypass -File .\scripts\validate-playbook.ps1
powershell -STA -NoProfile -ExecutionPolicy Bypass -File .\scripts\build-apbx.ps1
powershell -STA -NoProfile -ExecutionPolicy Bypass -File .\tests\Run-Tests.ps1
```

## Notes
- Place `AME-Beta-v0.8.4.exe` inside `tools\AME-Wizard\` (never committed) or use your existing AME Wizard binary.
- Re-enable Windows Defender Real-Time Protection after AME Wizard finishes (AME requires it off only while applying the playbook).
