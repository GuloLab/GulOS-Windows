# Matrice des réglages — GulOS Lite

| Module | Réglage / Cible | Défaut | Réversible | OS | Sécurité |
|---|---|---|---|---|---|
| `00` | Sauvegarde atomique (`registry-values.json`, services, tâches, power, CompactOS, hibernation) | Toujours | — | Win 10/11 | ACL durcie (`Protect-GulOSLiteRoot`) |
| `01` | Télémétrie (`AllowTelemetry`, CEIP, AppCompat, WER, publicités & suggestions) | Activé | Oui | Win 10/11 | Intacte (`26H2` safe) |
| `02` | Confidentialité & réseau (LLMNR, WPAD, Advertising ID, Bing Search, activité) | Activé | Oui | Win 10/11 | Intacte |
| `02` | DNS chiffré (`Quad9` / `Cloudflare` / `Mullvad`) | Conserver | Oui | Win 11 DoH / Win 10 DNS + rollback DHCP | Exclut VPN/virtuels |
| `03` | `SMB1=0`, `NoDriveTypeAutoRun=255`, `DODownloadMode=0` | Activé | Oui | Win 10/11 | Renforcée |
| `03` | Defender, Pare-feu, UAC, **VBS/HVCI**, BitLocker, WU sécurité | **Intacts** | — | Win 10/11 | **100 % préservée** |
| `03` | Exclure les pilotes de Windows Update (`wu-exclude-drivers`) | Option | Oui | Win 10/11 | Sécurité intacte |
| `04` | Copilot, Recall (Win 11), Widgets / Actualités (`TaskbarDa` / `ShellFeedsTaskbarViewMode`) | Activé | Oui | Win 10/11 | `UCPD.sys` non touché |
| `04` | Debloat Edge (ou suppression si navigateur alternatif installé) | Debloat | — | Win 10/11 | Intacte |
| `04` | OneDrive (`keep` / `no-autostart` / `remove`) | Pas au démarrage | Oui | Win 10/11 | Intacte |
| `04` | Bloatware exact (zéro wildcard, provisioned puis user) | Activé | — | Win 10 + Win 11 | Store/Terminal/Drivers protégés |
| `05` | Effets visuels (`Lite` / `Ultra` / `Keep`) — ClearType conservé | `Lite` | Oui | Win 10/11 | Intacte |
| `05` | Stockage : `CompactOS`, nettoyage caches Temp/WU | `CompactOS` ON | Oui | Win 10/11 | Intacte |
| `05` | Hibernation OFF / Démarrage rapide OFF | FastStartup OFF | Oui | Win 10/11 | Intacte |
| `05` | Plan d'alimentation (`power-lite` / `power-keep` / `power-high`) | `power-lite` | Oui | Win 10/11 | S0ix/S3 sûr |
| `06` | Services cœur non-sécurité (`DiagTrack`, `dmwappushservice`, `MapsBroker`, `RetailDemo`, `RemoteRegistry`, `WerSvc`) | Désactivés | Oui | Win 10/11 | Intacte |
| `06` | Services optionnels (`WSearch`, `SysMain`, `Spooler`, `bthserv`) | Conservés | Oui | Win 10/11 | Intacte |
| `07` | Barre des tâches Fin de tâche, menu contextuel classique (Win 11), extensions visibles | EndTask + Ext | Oui | Guarded Win 11 | Intacte |
| `07` | EverythingToolbar (`ui-everything-toolbar`) | Option | Oui | Win 10/11 | `WSearch` non touché |
| `07` | Branding multi-écrans (`wallpaper` primaire / `lockscreen` secondaire, `#34D399`) | Option | Oui | Win 10/11 | Intacte |
| `08` | GulOS Lite Toolkit + raccourcis Bureau Public & Menu Démarrer + rapport Avant/Après | Toujours | — | Win 10/11 | Intacte |
