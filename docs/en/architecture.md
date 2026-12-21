# Architecture — GulOS Playbook

## Repository Structure

```text
GulOS-Windows/
├── assets/
│   └── brand/                        # Official GulOS FOR WINDOWS brand pack (logo, icon, wallpaper, DA-WINDOWS.md)
├── src/
│   ├── playbook.conf.template        # Single AME Wizard XML template ({{key}} placeholders)
│   ├── playbook.png                  # 512x512 transparent icon (Prisme d'Aube)
│   ├── Configuration/
│   │   ├── main.yml                  # TrustedUninstaller entry point (modern AME format)
│   │   ├── custom.yml                # Legacy wrapper delegating to main.yml
│   │   └── tweaks/
│   │       ├── 00-preflight-backup/  # Build check, restore point, baseline + appearance.json, before audit
│   │       ├── 01-telemetry/         # DataCollection, CEIP, AppCompat, tasks, ads/suggestions
│   │       ├── 02-privacy-network/   # Privacy IDs, Bing Search off, LLMNR/WPAD, optional DoH/MAC
│   │       ├── 03-security/          # SMBv1/AutoRun hardening, WU hygiene, optional VBS toggle
│   │       ├── 04-ai-bloatware/      # Copilot/Recall/Widgets, Edge debloat/remove, targeted Appx
│   │       ├── 05-performance/       # Game Mode, GameDVR off, conservative MMCSS, power/visuals
│   │       ├── 06-services-tasks/    # Strictly targeted telemetry/optional services
│   │       ├── 07-ui-explorer/       # Asset deploy + 100% opt-in Explorer & visual identity tweaks
│   │       └── 08-postinstall/       # GulOS Toolkit install, branded shortcut, install report
│   └── Executables/
│       ├── GulOS-Assets/             # Runtime brand assets bundled in .apbx (icon.ico, wallpaper.png, lockscreen.png, lang.txt)
│       ├── scripts/                  # PowerShell 5.1 idempotent helpers (incl. 04-install-browsers.ps1, 07-apply-branding.ps1)
│       └── GulOS-Toolkit/            # Bilingual EN/FR GUI & CLI tools (GulOS-Toolkit-GUI.ps1, strings-*.json, Toggle-*.ps1)
├── locales/
│   ├── en.json                       # English UI strings for AME Wizard
│   └── fr.json                       # French UI strings for AME Wizard
├── scripts/
│   ├── validate-playbook.ps1         # Automated consistency, syntax & brand asset linter
│   ├── build-apbx.ps1                # Builds EN and FR .apbx archives + SHA256SUMS.txt
│   └── audit-system.ps1              # Wrapper for read-only Audit-System.ps1
├── docs/
│   ├── en/                           # English documentation
│   └── fr/                           # French documentation
└── LICENSE                           # GNU GPL v3.0
```

## Single-Source Bilingual Packaging

AME Wizard `.apbx` files do not support runtime language switching inside a single `playbook.conf`.  
GulOS solves this cleanly by keeping **one single source of truth** under `src/Configuration/` and `src/Executables/`, and instancing `playbook.conf` from `src/playbook.conf.template` + `locales/en.json` / `locales/fr.json` during `scripts/build-apbx.ps1`.

Archives are created with `7z.exe a -tzip -pmalte` (standard ZipCrypto encryption required by AME Wizard — **never** AES-256).

## On-Disk Layout After Installation

| Path | Purpose |
| :--- | :--- |
| `C:\ProgramData\GulOS\Backups\baseline\` | Immutable first-run backup (`services.json`, `tasks.json`, `power.json`, `dns.json`, `appearance.json`, `registry\*.reg`) |
| `C:\ProgramData\GulOS\Backups\snapshots\<timestamp>\` | Subsequent run backups (never overwrite `baseline\`) |
| `C:\ProgramData\GulOS\Assets\` | Brand assets (`icon.ico`, `wallpaper.png`, `lockscreen.png`) used by the shortcut and `Toggle-Branding.ps1` |
| `C:\ProgramData\GulOS\Logs\install.log` | Timestamped execution log |
| `C:\ProgramData\GulOS\Logs\before.json` / `after.json` | System audit snapshots |
| `C:\ProgramData\GulOS\Logs\install-report.txt` | Human-readable post-install summary & Defender reminder |
| `C:\ProgramData\GulOS\Toolkit\` | Installed `GulOS Toolkit` scripts and launcher |

## Execution Context Notes

- `HKCU` registry writes are declared via `!registryValue` in YAML so AME Wizard maps them onto the user profile.
- PowerShell scripts executed under `TrustedInstaller`/`SYSTEM` never assume `HKCU:` maps to the interactive user; they resolve the active `explorer.exe` owner SID via `Get-InteractiveUserSid` in `common.ps1`.
- All `.ps1` scripts are written for **Windows PowerShell 5.1** compatibility using pure ASCII.
