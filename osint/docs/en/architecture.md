# Architecture — GulOS OSINT

## Isolation from GulOS-Windows

- System data root: `C:\ProgramData\GulOS-OSINT\` (`Backups\baseline\`, `Backups\snapshots\`, `Logs\`, `Assets\`, `Toolkit\`).
- Investigation workspaces: `C:\OSINT-Cases\` (`_profiles\` for isolated browser profiles).
- Isolated Python environment: `C:\OSINT-Tools\venv\`.

## Official Art Direction (Cobalt-Petrol & Cyan-Glacier)

`GulOS-OSINT-GUI.ps1` loads the official palette from `C:\ProgramData\GulOS-OSINT\Assets\theme.json` (`official-DA-prop5-optique-polaire`). Runtime assets (`icon.ico`, `wallpaper.png`, `lockscreen.png`, `theme.json`, `lang.txt`) live in `src\Executables\GulOS-OSINT-Assets\`; full source pack (without `raw/` or `proposals/`) lives in `assets\brand\`.

## AME Wizard Flow

`Configuration\main.yml` (with legacy `custom.yml` delegating wrapper) runs modules `00` through `07`:
1. `00-preflight-backup` — build check, restore point, immutable baseline (services, tasks, DNS, MAC, timezone, network profiles, registry manifest), offline `before.json`.
2. `01-telemetry` — policies, named tasks, ads, Copilot/Recall/Widgets.
3. `02-opsec-privacy` — IDs, Bing Search off, SMBv1/AutoRun/WU hygiene, optional UTC & location/clipboard/sync off.
4. `03-network-opsec` — LLMNR/WPAD/Wi-Fi Sense/Remote Assistance off, optional Public profile, NetBIOS, mDNS, IPv6, Wi-Fi MAC random, DoH.
5. `04-browsers-compartment` — `browsers.yml` runs BEFORE `edge.yml`.
6. `05-osint-suite` — opt-in official `winget` tools.
7. `06-bloatware-services` — exact-match Appx cleanup, OneDrive options, Fast Startup, targeted services.
8. `07-postinstall` — deploys assets + Toolkit, Start Menu shortcut, offline `after.json`, `install-report.txt`.
