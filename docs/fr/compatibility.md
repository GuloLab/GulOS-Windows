# Compatibilité — GulOS Playbook

## Anti-cheats & Gaming

GulOS maintient la sécurité noyau Windows intacte par défaut, évitant les conflits fréquents des scripts de débloat agressifs :

| Anti-cheat / Plateforme | Statut par défaut | Notes |
| :--- | :--- | :--- |
| **Riot Vanguard** | Compatible | Laissez `disable-vbs` **décoché** (exigences HVCI/TPM). |
| **FACEIT Anti-Cheat** | Compatible | Gardez VBS/HVCI actif si requis par votre configuration. |
| **Easy Anti-Cheat (EAC)** | Compatible | Aucun pilote noyau ni composant de sécurité supprimé. |
| **BattlEye** | Compatible | Services système, EventLog et Defender laissés actifs. |
| **Ricochet** | Compatible | Posture de sécurité Windows 11 standard préservée. |
| **Steam / Epic / GOG / Battle.net** | Compatible | WebView2 Runtime est toujours préservé. |
| **Xbox / Game Pass** | Compatible | Store, Xbox Identity Provider et Teredo conservés par défaut (`xbox-keep`). |

## Windows Update & mises à jour majeures

- Les mises à jour de sécurité et qualitatives restent **100 % actives**.
- Les mises à jour de pilotes via WU sont exclues par défaut (`ExcludeWUDriversInQualityUpdate=1`) pour éviter l'écrasement des pilotes GPU/chipset récents. Basculable à tout moment via `GulOS Toolkit -> Toggle WU Drivers`.
- Vous pouvez **ré-exécuter GulOS Playbook après une grosse mise à jour** (ex. 24H2 -> 25H2) : `baseline\` n'est jamais écrasé et un snapshot daté est créé dans `Backups\snapshots\`.

## VPN, DNS personnalisés & résolveurs locaux

- Le DoH optionnel (`dns-quad9`, `dns-cloudflare`, `dns-mullvad`) n'est appliqué **qu'aux interfaces physiques actives en DHCP sans DNS statique**. Si le serveur DoH ne répond pas, Windows repasse en DNS classique, non chiffré.
- Les adaptateurs correspondant à `TAP`, `TUN`, `Wintun`, `WireGuard`, `Tailscale`, `ZeroTier`, `OpenVPN`, `Hyper-V`, `vEthernet`, `WSL`, `Loopback`, `VMware`, `VirtualBox`, `Bluetooth`, `Cisco`, `Fortinet`, `AnyConnect`, `NordLynx`, `Proton` sont explicitement ignorés.
- Les configurations Pi-hole / AdGuard Home / DNS d'entreprise restent intactes.
- La découverte automatique de proxy WPAD est coupée pour les applications WinHTTP (`DisableWpad=1`). Sur un réseau d'entreprise qui en dépend, configurez le proxy à la main ou utilisez `Restore Baseline`.

## PC Windows ayant déjà du vécu

- **Fichiers personnels & OneDrive** : jamais supprimés, même si `onedrive-remove` est coché.
- **Navigateurs** : `edge-remove` vérifie la présence d'un autre navigateur (Chrome, Firefox, Brave, Vivaldi, Opera, LibreWolf, Floorp, Zen, Chromium). Sinon, la suppression est annulée proprement avec repli sur le débloat d'Edge.
- **Plans d'alimentation** : les plans OEM/Ryzen/personnalisés existants ne sont jamais supprimés.
- **Services tiers** : anti-cheats, VPN, utilitaires matériel et pilotes GPU ne sont jamais modifiés.
- **Applications** : Store, Winget, Terminal, Calculatrice, Photos, Paint, Outil Capture et panneaux pilotes OEM (NVIDIA, AMD, Intel, Realtek, Dolby) ne sont jamais ciblés.
- **WSL2 / Docker / Hyper-V** : intacts et pleinement fonctionnels.
