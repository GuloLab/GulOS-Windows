# Architecture — GulOS OSINT

## Isolation vis-à-vis de GulOS-Windows

- Racine système : `C:\ProgramData\GulOS-OSINT\` (`Backups\baseline\`, `Backups\snapshots\`, `Logs\`, `Assets\`, `Toolkit\`).
- Dossiers d'enquête : `C:\OSINT-Cases\` (`_profiles\` pour les profils navigateurs isolés).
- Environnement Python isolé : `C:\OSINT-Tools\venv\`.

## Direction Artistique officielle (Cobalt-Pétrole & Cyan-Glacier)

`GulOS-OSINT-GUI.ps1` charge la palette officielle depuis `C:\ProgramData\GulOS-OSINT\Assets\theme.json` (`official-DA-prop5-optique-polaire`). Les assets embarqués (`icon.ico`, `wallpaper.png`, `lockscreen.png`, `theme.json`, `lang.txt`) sont dans `src\Executables\GulOS-OSINT-Assets\` ; le pack propre (sans `raw/` ni `proposals/`) est dans `assets\brand\`.

## Flux AME Wizard

`Configuration\main.yml` (avec wrapper legacy `custom.yml`) enchaîne les modules `00` à `07` :
1. `00-preflight-backup` — vérif build, point de restauration, baseline immuable (services, tâches, DNS, MAC, fuseau, profils réseau, manifeste registre), audit offline `before.json`.
2. `01-telemetry` — policies, tâches nommées, pubs, Copilot/Recall/Widgets.
3. `02-opsec-privacy` — identifiants, Bing Search OFF, SMBv1/AutoRun/WU, options UTC & localisation/presse-papiers/sync.
4. `03-network-opsec` — LLMNR/WPAD/Wi-Fi Sense/Remote Assistance OFF, options profil Public, NetBIOS, mDNS, IPv6, MAC Wi-Fi, DoH.
5. `04-browsers-compartment` — `browsers.yml` s'exécute AVANT `edge.yml`.
6. `05-osint-suite` — outils `winget` officiels opt-in.
7. `06-bloatware-services` — nettoyage Appx exact, OneDrive, Démarrage rapide, services ciblés.
8. `07-postinstall` — déploie assets + Toolkit, raccourci Menu Démarrer, audit offline `after.json`, `install-report.txt`.
