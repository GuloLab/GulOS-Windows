<p align="center">
  <img src="assets/brand/logo-512.png" alt="GulOS FOR WINDOWS logo" width="180" />
</p>

<h1 align="center">GulOS FOR WINDOWS — Playbook</h1>

<p align="center">
  <a href="README.fr.md">🇫🇷 Lire en français</a>
</p>

**GulOS FOR WINDOWS** is a transparent, modular, **Safe In-Place** Windows 11 playbook built for **AME Wizard** (`.apbx`).  
It targets **Windows 11 24H2 (build 26100), 25H2 (build 26200) and 26H2 (build 26300), Home & Pro**, with a clear priority hierarchy:

1. **Stability & coherence** — no conflicting policies, healthy `SFC`/`DISM`, safe on existing Windows installations.
2. **Intact security by default** — Defender, Firewall, SmartScreen, UAC, VBS/HVCI and security updates remain ON.
3. **Gaming compatibility** — designed to stay compatible with Riot Vanguard, Easy Anti-Cheat, BattlEye, FACEIT, Ricochet, Steam and Xbox/Game Pass.
4. **Telemetry removal & pragmatic privacy** — disables diagnostic telemetry, ads, suggestions, Copilot/Recall/Widgets, LLMNR/WPAD; optional DoH and Wi-Fi MAC randomization.
5. **Real performance** — zero placebo tweaks, reversible options, and the included **GulOS Toolkit**.

## Visual Identity (Orange Dawn / Dusk)

<p align="center">
  <img src="assets/brand/preview-windows-suite.png" alt="GulOS FOR WINDOWS Orange Dawn / Dusk art direction preview" width="820" />
</p>

- **Emblem**: *Prisme d'Aube* (GuloLab wolverine family).
- **Palette**: Night twilight `#120E1D` · Plum slate `#35274D` · Horizon Orange `#FF7A2F` · Dawn ivory `#FFE2C4`.
- **Opt-in only**: wallpaper, lockscreen, and dark mode + `#FF7A2F` accent are **unchecked by default** in AME Wizard and reversible via `GulOS Toolkit -> GulOS Visual Identity` or `Restore Baseline`.
- Full specification: [assets/brand/DA-WINDOWS.md](assets/brand/DA-WINDOWS.md).

## Safe In-Place Design (Lived-In Windows PCs)

Unlike playbooks that assume a freshly formatted drive, GulOS Playbook is safe to apply on an existing Windows 11 machine (and re-apply after a major update):

- Creates a **System Restore point** and an **immutable baseline backup** in `C:\ProgramData\GulOS\Backups\baseline\` (subsequent runs write timestamped snapshots instead of overwriting baseline).
- **Never deletes user files** or OneDrive folder contents.
- **Preserves custom/VPN/Pi-hole DNS**: optional DoH only touches active physical DHCP adapters with no static DNS.
- **Edge removal safeguard**: automatically aborts and falls back to Edge debloat if no other browser is installed; **WebView2 is always kept**.
- **Strict Appx list**: zero wildcards; Store, Winget, Terminal, Calculator, Photos, Paint, Snipping Tool and OEM drivers are never removed.
- **Preserves existing power plans** and **taskbar/desktop layout** unless explicitly opted in.

## Quick Start (Applying the Playbook)

1. Download **AME Wizard / AME Beta** from https://ameliorated.io/ (extract it into the gitignored `tools\AME-Wizard\` folder to keep it locally in the project) and download or build the latest `GulOS-Playbook-<version>-EN.apbx` (or `-FR.apbx`). You can then run `Launch-AME-Wizard.cmd` (or `.\scripts\launch-ame-wizard.ps1`) to open `dist\` alongside AME Wizard.
2. Verify the SHA-256 hash against `SHA256SUMS.txt`.
3. Drag and drop the `.apbx` into AME Wizard.
4. When prompted by AME Wizard, temporarily disable Windows Defender Real-Time Protection so TrustedUninstaller can run.
5. Review the feature pages (safe defaults are preselected) and run the playbook.
6. **Restart Windows** and **re-enable Windows Defender Real-Time Protection** in *Windows Security -> Virus & threat protection -> Manage settings*.
7. Review `C:\ProgramData\GulOS\Logs\install-report.txt` and launch **GulOS Toolkit** (bilingual EN/FR **Orange Dawn / Dusk** GUI, or `--cli` for terminal menu) from the Start Menu for audits or reversible toggles.

## Building Locally

Requires Windows PowerShell 5.1 and 7-Zip (`7z.exe` in `PATH`):

```powershell
# Validate repository (locales, XML, YAML graph, script refs, options, conflicts, PS syntax, icon)
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\validate-playbook.ps1

# Build both EN and FR .apbx packages into .\dist\ with SHA256SUMS.txt
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\build-apbx.ps1
```

Read-only system audit (no changes made):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\audit-system.ps1 -NoPrompt
```

## Documentation

- [Architecture](docs/en/architecture.md)
- [Tweak Matrix (Included & Excluded)](docs/en/tweak-matrix.md)
- [Compatibility (Anti-Cheats, Updates, VPNs, Lived-In PCs)](docs/en/compatibility.md)
- [VM Validation Protocol](docs/en/vm-testing.md)

## License

Licensed under **GPL-3.0** — see [LICENSE](LICENSE). Maintained by **GuloLab**.
