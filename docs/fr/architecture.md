# Architecture — GulOS Playbook

## Arborescence du dépôt

```text
GulOS-Windows/
├── assets/
│   └── brand/                        # Pack DA officiel GulOS FOR WINDOWS (logo, icône, wallpaper, DA-WINDOWS.md)
├── src/
│   ├── playbook.conf.template        # Modèle XML AME Wizard unique (placeholders {{key}})
│   ├── playbook.png                  # Icône transparente 512x512 (Prisme d'Aube)
│   ├── Configuration/
│   │   ├── main.yml                  # Point d'entrée TrustedUninstaller (format AME moderne)
│   │   ├── custom.yml                # Wrapper legacy déléguant à main.yml
│   │   └── tweaks/
│   │       ├── 00-preflight-backup/  # Vérif build, point de restauration, baseline + appearance.json, audit avant
│   │       ├── 01-telemetry/         # DataCollection, CEIP, AppCompat, tâches, pubs/suggestions
│   │       ├── 02-privacy-network/   # ID pub, Bing Search OFF, LLMNR/WPAD, DoH/MAC optionnels
│   │       ├── 03-security/          # SMBv1/AutoRun, hygiène WU, bascule VBS optionnelle
│   │       ├── 04-ai-bloatware/      # Copilot/Recall/Widgets, Edge débloat/retrait, Appx ciblés
│   │       ├── 05-performance/       # Game Mode, GameDVR OFF, MMCSS conservateur, énergie/visuel
│   │       ├── 06-services-tasks/    # Services télémétrie/optionnels strictement ciblés
│   │       ├── 07-ui-explorer/       # Déploiement assets + options Explorer & identité visuelle 100 % opt-in
│   │       └── 08-postinstall/       # Install GulOS Toolkit, raccourci avec icon.ico, rapport
│   └── Executables/
│       ├── GulOS-Assets/             # Assets embarqués (icon.ico, wallpaper.png, lockscreen.png, lang.txt)
│       ├── scripts/                  # Scripts PowerShell 5.1 idempotents (incl. 04-install-browsers.ps1, 07-apply-branding.ps1)
│       └── GulOS-Toolkit/            # Outils bilingues EN/FR GUI & CLI (GulOS-Toolkit-GUI.ps1, strings-*.json, Toggle-*.ps1)
├── locales/
│   ├── en.json                       # Textes UI anglais pour AME Wizard
│   └── fr.json                       # Textes UI français pour AME Wizard
├── scripts/
│   ├── validate-playbook.ps1         # Lint automatisé (cohérence, conflits, syntaxe, assets DA)
│   ├── build-apbx.ps1                # Génère les archives .apbx EN/FR + SHA256SUMS.txt
│   └── audit-system.ps1              # Proxy vers Audit-System.ps1 en lecture seule
├── docs/
│   ├── en/                           # Documentation anglaise
│   └── fr/                           # Documentation française
└── LICENSE                           # GNU GPL v3.0
```

## Packaging bilingue à source unique

AME Wizard ne propose pas de sélecteur de langue dynamique à l'intérieur d'un seul `playbook.conf`.  
GulOS conserve donc **une seule source de vérité** (`src/Configuration/` et `src/Executables/`) et instancie `playbook.conf` depuis `src/playbook.conf.template` + `locales/en.json` / `locales/fr.json` via `scripts/build-apbx.ps1`.

Les archives `.apbx` sont créées avec `7z.exe a -tzip -pmalte` (chiffrement ZipCrypto standard requis par AME Wizard — **jamais** AES-256).

## Emplacements sur la machine cible

| Chemin | Rôle |
| :--- | :--- |
| `C:\ProgramData\GulOS\Backups\baseline\` | Sauvegarde initiale immuable (`services.json`, `tasks.json`, `power.json`, `dns.json`, `appearance.json`, `registry\*.reg`) |
| `C:\ProgramData\GulOS\Backups\snapshots\<timestamp>\` | Sauvegardes des ré-exécutions ultérieures (n'écrase jamais `baseline\`) |
| `C:\ProgramData\GulOS\Assets\` | Assets DA (`icon.ico`, `wallpaper.png`, `lockscreen.png`) utilisés par le raccourci et `Toggle-Branding.ps1` |
| `C:\ProgramData\GulOS\Logs\install.log` | Journal d'exécution horodaté |
| `C:\ProgramData\GulOS\Logs\before.json` / `after.json` | Snapshots d'audit avant/après |
| `C:\ProgramData\GulOS\Logs\install-report.txt` | Rapport lisible + rappel de réactivation Defender |
| `C:\ProgramData\GulOS\Toolkit\` | Scripts et lanceur du `GulOS Toolkit` |

## Notes sur le contexte d'exécution

- Les clés `HKCU` sont déclarées en YAML via `!registryValue` afin qu'AME Wizard les applique au profil utilisateur.
- Les scripts PowerShell lancés sous `TrustedInstaller`/`SYSTEM` ne supposent jamais que `HKCU:` correspond à l'utilisateur actif ; ils résolvent le SID propriétaire de `explorer.exe` via `Get-InteractiveUserSid` dans `common.ps1`.
- Tous les scripts `.ps1` sont compatibles **Windows PowerShell 5.1** en ASCII pur.
