# Matrice des tweaks — GulOS OSINT

| Module | Socle commun | Options opt-in | Réversibilité |
| :--- | :--- | :--- | :--- |
| **00 Preflight** | Vérif build, point de restauration, baseline immuable (`services`, `tasks`, `DNS`, `MAC`, `timezone`, `netprofiles`, `registry-manifest`), `before.json` offline | Aucune | `Restore-Baseline.ps1` |
| **01 Télémétrie & IA** | `AllowTelemetry=0`, CEIP/AppCompat OFF, 14 tâches nommées désactivées, pubs, Copilot/Recall/Widgets OFF | Aucune | `Restore-Baseline.ps1` |
| **02 OPSEC Vie privée** | ID pub, Activity History, Bing Start OFF, SMBv1, AutoRun, WU sans reboot forcé & P2P OFF | `tz-utc`, `disable-location-sync` | `Toggle-TimezoneLocale.ps1`, `Restore-Baseline.ps1` |
| **03 Réseau OPSEC** | LLMNR, WPAD, Wi-Fi Sense, Remote Assistance OFF | `net-profile-public`, `wifi-mac-random`, `disable-netbios`, `disable-mdns`, `disable-ipv6`, `dns-mullvad`/`quad9`/`cloudflare` | `Toggle-NetworkHardening.ps1`, `Restore-Baseline.ps1` |
| **04 Navigateurs** | Ordre : `browsers.yml` avant `edge.yml` | `install-mullvad`, `install-tor`, `install-librewolf`, `install-firefox`, `edge-debloat`/`edge-remove` | Désinstallation / policies officielles |
| **05 Suite OSINT** | Rien d'imposé | `tool-wireguard`, `tool-mullvadvpn`, `tool-protonvpn`, `tool-veracrypt`, `tool-gpg4win`, `tool-wireshark`, `tool-nmap`, `tool-keepassxc`, `tool-exiftool`, `tool-obsidian`, `tool-7zip`, `tool-greenshot`, `tool-python-git`, `tool-ytdlp-ffmpeg`, `tool-jq-ripgrep`, `tool-hxd`, `tool-winmerge` | `Manage-Apps.ps1` / désinstallation winget |
| **06 Bloatware & Services** | Nettoyage Appx exact (provisioned d'abord, incl. `QuickAssist`, `PowerAutomateDesktop`, `DevHome`, `CrossDevice`) ; `DiagTrack`, `dmwappushservice`, `MapsBroker`, `RetailDemo`, `RemoteRegistry` Disabled ; `WerSvc` Manual | `remove-clipchamp`, `remove-teams`, `remove-outlook`, `remove-phonelink`, `onedrive-keep`/`no-autostart`/`remove`, `fast-startup-off`, `disable-printing`, `disable-bluetooth`, `disable-wsearch`, `ui-taskbar-end-task` (coché par défaut : `TaskbarEndTask=1` natif) | `Restore-Baseline.ps1` |
| **07 Post-install & DA** | Déploie assets + Toolkit + raccourci + `install-report.txt` | `brand-wallpaper`, `brand-lockscreen`, `brand-accent` (tous décochés par défaut) | `Toggle-Branding.ps1`, `Restore-Baseline.ps1` (`appearance.json`) |

## Volontairement exclus

- MAC spoofing ou Kill-Switch silencieux pendant AME Wizard (risque de coupure réseau/802.1X — toujours à la demande dans le Toolkit).
- Désactivation Defender, Pare-feu, SmartScreen, UAC, VBS/HVCI ou Windows Update.
- Outils offensifs ou de contournement de contrôle d'accès.
- **Everything / EverythingToolbar** : volontairement exclus de `GulOS OSINT` car l'indexation NTFS globale conserve localement les noms de fichiers d'enquête (disponible en opt-in dans `GulOS FOR WINDOWS`).
- Tweaks TCP/IP placebo, `bcdedit useplatformclock`, wildcard Appx, méga-listes `hosts`.
