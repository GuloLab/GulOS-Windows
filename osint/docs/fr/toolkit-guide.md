# Guide du GulOS OSINT Toolkit

Lancez **`GulOS OSINT Toolkit`** depuis le Menu Démarrer (`Launch-OSINT-Toolkit.cmd --cli` pour le mode terminal).

| Outil | Rôle |
| :--- | :--- |
| `Check-OpsecLeaks.ps1` | Audit OPSEC hors-ligne par défaut (policies, DNS, MAC, VPN, Kill-Switch, fuseau). `-OnlineCheck` pour vérifier explicitement l'IP publique de sortie. |
| `Toggle-MacSpoof.ps1` | MAC LAA aléatoire valide, préfixe style constructeur (Intel/Realtek/Dell/Lenovo), MAC perso, ou restauration 1 clic de la MAC d'origine (`baseline\mac.json`). |
| `Toggle-KillSwitch.ps1` | Kill-Switch pare-feu Windows WFP-correct (`DefaultOutboundAction=Block` + règles `Allow` `GulOS-OSINT-KS-*` + restauration `killswitch-state.json`). |
| `Check-Drift.ps1` | Détection de dérive OPSEC post-Windows Update (`-CheckOnly` lecture seule) avec réapplication optionnelle. |
| `Toggle-NetworkHardening.ps1` | Bascules profils Public/Privé, IPv6, NetBIOS, mDNS et vidage DNS/ARP. |
| `Toggle-TimezoneLocale.ps1` | Bascule le fuseau horaire entre `UTC` et le fuseau d'origine sauvegardé. |
| `Manage-CaseWorkspace.ps1` | Crée des dossiers d'enquête horodatés UTC dans `C:\OSINT-Cases\`, génère/vérifie la chaîne SHA-256 et archive en ZIP. |
| `Inspect-Metadata.ps1` | Inspecte les métadonnées (ExifTool ou natif) et crée des copies `_clean` sans jamais modifier l'original. |
| `New-OsintBrowserProfile.ps1` | Lance des profils navigateurs isolés par enquête ou éphémères (supprimés automatiquement à la fermeture). |
| `Clean-OpsecTraces.ps1` | Nettoyage granulaire : presse-papiers, caches DNS/ARP, Recent/JumpLists/RunMRU, `%TEMP%` (ne touche jamais à `C:\OSINT-Cases\`). |
| `Manage-OsintPythonEnv.ps1` | Gère le venv Python isolé `C:\OSINT-Tools\venv\` (`sherlock-project`, `maigret`, `holehe`, `oletools`, `dnspython`, `python-whois`, `exifread`). |
| `Toggle-Branding.ps1` | Applique ou retire le fond d'écran, l'écran de verrouillage (`PersonalizationCSP`) et le mode sombre + accent Cyan-glacier (`#18E8F5`). |
| `Restore-Baseline.ps1` | Restauration sélective ou complète depuis `C:\ProgramData\GulOS-OSINT\Backups\baseline\`. |
