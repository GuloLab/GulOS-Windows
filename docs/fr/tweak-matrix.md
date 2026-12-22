# Matrice des tweaks — Inclus et volontairement exclus

## Vue d'ensemble des modules

| Module | Socle commun (toujours appliqué) | Options AME Wizard | Réversibilité (Toolkit / Backup) |
| :--- | :--- | :--- | :--- |
| **00 Preflight & Backup** | Vérif build OS, point de restauration, sauvegarde baseline immuable, audit `before.json` | Aucune | Sauvegarde dans `C:\ProgramData\GulOS\Backups\baseline\` |
| **01 Télémétrie** | `AllowTelemetry=0`, CEIP OFF, AppCompat OFF, WER `DontSendAdditionalData=1`, 14 tâches explicitement nommées désactivées, pubs/suggestions `ContentDeliveryManager` OFF | Aucune | `Restore-Baseline.ps1` |
| **02 Vie privée & Réseau** | ID publicitaire OFF, `Start_TrackProgs=0`, Activity Upload OFF, recherche Bing dans Démarrer OFF, personnalisation voix/encre OFF, LLMNR OFF, WPAD auto-discovery OFF pour WinHTTP (`DisableWpad=1`), Wi-Fi Sense OFF, Remote Assistance OFF | `dns-keep` (défaut) / `dns-quad9` / `dns-cloudflare` / `dns-mullvad` ; `wifi-mac-random` | `Restore-Baseline.ps1` / Paramètres Windows |
| **03 Sécurité & WU** | SMBv1 OFF, AutoRun OFF (`255`), `DODownloadMode=0` (pas de P2P), `ExcludeWUDriversInQualityUpdate=1` + parité Home (`SearchOrderConfig=0`, `PreventDeviceMetadataFromNetwork=1`) ; **Defender/Pare-feu/SmartScreen/UAC/VBS intacts** | `disable-vbs` (décoché par défaut, avertissement explicite) | `Toggle-VBS.ps1`, `Toggle-WUDrivers.ps1` |
| **04 IA & Bloatware** | Copilot OFF, Recall/AI snapshots OFF, Widgets OFF ; suppression exacte (provisioned d'abord) des bloatwares grand public | `edge-debloat` (défaut) / `edge-remove` ; `install-firefox`, `install-brave`, `install-librewolf` (avant le retrait d'Edge) ; `onedrive-keep`/`no-autostart`/`remove` ; `xbox-keep`/`remove-apps` ; opt-in `remove-clipchamp`, `remove-teams`, `remove-outlook`, `remove-phonelink` (+ `CrossDevice`), `remove-todos`, `remove-powerautomate`, `remove-devhome`, `remove-quickassist` ; suite `winget` opt-in : `app-gaming-runtimes`, `app-nanazip`, `app-powertoys`, `app-eartrumpet`, `app-vlc`, `app-keepassxc`, `app-notepadpp`, `app-crow` | Réinstallation Store / `Manage-Apps.ps1` |
| **05 Performances** | Game Mode ON, capture GameDVR arrière-plan OFF (`AppCaptureEnabled=0`, `GameDVR_Enabled=0`), MMCSS conservateur (`SystemResponsiveness=10`, `Scheduling Category` de `Games` High) ; **HAGS et MPO conservés** | `power-keep` (défaut) / `power-gulos` (bureau) / `power-laptop` (réactif secteur, économe batterie) ; `fast-startup-off` (coché par défaut) ; `visuals-optimize` | `Toggle-MPO.ps1`, `Restore-Baseline.ps1` |
| **06 Services** | `DiagTrack` (Disabled), `dmwappushservice` (Disabled), `MapsBroker` (Disabled), `RetailDemo` (Disabled), `RemoteRegistry` (Disabled), `WerSvc` (Manual) | `disable-printing` (`Spooler`), `disable-bluetooth` (`bthserv`), `disable-wsearch` (`WSearch`) | `Toggle-Peripherals.ps1`, `Restore-Baseline.ps1` |
| **07 UI, Explorer & DA** | Copie passive de `icon.ico`, `wallpaper.png`, `lockscreen.png` vers `C:\ProgramData\GulOS\Assets\` (bureau intact) | `ui-taskbar-end-task` (coché par défaut : `TaskbarEndTask=1` natif), `ui-everything-toolbar` (opt-in : `voidtools.Everything` + `srwi.EverythingToolbar.Launcher` ; masque uniquement le bouton Recherche de la barre des tâches `SearchboxTaskbarMode=0` si les deux réussissent, Démarrer & `WSearch` intacts), `ui-classic-context`, `ui-show-extensions`, `ui-clean-taskbar`, `brand-wallpaper`, `brand-lockscreen`, `brand-accent` | `Toggle-Branding.ps1`, `Restore-Baseline.ps1` (`appearance.json`) |
| **08 Post-install** | Installe `GulOS Toolkit`, raccourci Menu Démarrer, `after.json`, `install-report.txt` | Aucune | N/A |

## Tweaks volontairement exclus (et pourquoi)

| Tweak exclu | Raison |
| :--- | :--- |
| Désactivation de Windows Defender / SmartScreen / Pare-feu / UAC | Contraire au pilier sécurité ; gain gaming nul ou marginal. |
| Désactivation de Windows Update | Expose le système aux failles non corrigées. |
| Désactivation des mitigations CPU (Spectre/Meltdown) | Réduit la sécurité noyau/matérielle pour des gains négligeables sur CPU modernes. |
| `bcdedit useplatformclock` / timers forcés | Peut dégrader le frame pacing, augmenter la latence DPC et perturber l'ordonnancement. |
| Désactivation des C-States | Pénalise les fréquences boost mono-cœur sur Intel/AMD modernes. |
| Suppression du Pagefile / `DisablePagingExecutive` / `LargeSystemCache` | Provoque des crashs mémoire (OOM) et dégrade le cache sans bénéfice sous Windows 11. |
| Mythes TCP/IP (`TcpAckFrequency`, `TCPNoDelay` global, `NetworkThrottlingIndex=ffffffff`) | Tweaks obsolètes/situationnels sans gain prouvé et à risque de régression débit. |
| Méga-listes `hosts` / blocages pare-feu agressifs | Cassent régulièrement Microsoft Store, Xbox Live, Windows Update et les licences de jeux. |
| Désactivation de Teredo par défaut | Utilisé par certains jeux multijoueur Xbox / Game Pass. |
| Désactivation de `EventLog`, `WpnService`, `SysMain`, `Dhcp`, `Dnscache`, `BITS`, `CryptSvc` | Casse le diagnostic, les notifications, les mises à jour ou la fiabilité globale. |
| `DISM /ResetBase` pendant l'installation | Empêche de désinstaller une mise à jour cumulative récente si nécessaire. |
| `Remove-AppxPackage` générique (wildcard) | Risque de retirer Store, Winget, Terminal, codecs ou utilitaires pilotes OEM. |
| `GlobalUserDisabled` (coupure globale des apps en arrière-plan) | Casse des apps légitimes sur un PC déjà utilisé. |
