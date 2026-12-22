# Protocole de validation en VM (Phase 4)

Exécutez ce protocole sur **deux** snapshots Windows 11 24H2/25H2/26H2 avant toute release :
1. **VM propre** : Windows 11 24H2 (`26100`), 25H2 (`26200`) ou 26H2 (`26300`) Home/Pro fraîchement installé.
2. **VM « Windows vécu »** : même build avec Chrome/Firefox installé, fichiers témoins dans `OneDrive\`, interface DNS statique ou adaptateur VPN, barre des tâches personnalisée, plan d'alimentation personnalisé et mises à jour Windows en attente.

## Avant application

1. Créez un snapshot VM (`pre-gulos`).
2. Lancez `scripts\audit-system.ps1 -OutputPath C:\Temp\pre.json -NoPrompt`.
3. Notez le nombre de processus au repos, la RAM utilisée, le plan d'alimentation actif et la config DNS.

## Application du playbook

1. Copiez `dist\GulOS-Playbook-<version>-FR.apbx` (et testez `-EN.apbx` sur un second snapshot).
2. Vérifiez l'empreinte SHA-256 via `dist\SHA256SUMS.txt`.
3. Lancez dans AME Wizard avec les **options par défaut**, puis testez les options à risque sur un run dédié :
   - `dns-quad9` + vérifiez dans `install.log` que l'adaptateur VPN / DNS statique est ignoré.
   - `edge-remove` **sans** autre navigateur -> vérifiez la création de `edge-removal-skipped.flag` et qu'Edge reste utilisable.
   - `edge-remove` **avec** Firefox/Chrome -> vérifiez le retrait d'Edge et le maintien de WebView2.
   - `onedrive-remove` -> vérifiez que les fichiers témoins dans `OneDrive\` sont intacts.
4. Redémarrez Windows une fois.
5. Réactivez la **protection temps réel de Windows Defender**.

## Checklist de vérification post-application

- [ ] `C:\ProgramData\GulOS\Backups\baseline\` contient `services.json`, `tasks.json`, `power.json`, `dns.json` et `registry-values.json`.
- [ ] `icacls C:\ProgramData\GulOS` : aucun droit d'écriture pour `BUILTIN\Utilisateurs`.
- [ ] Bloquez la sauvegarde (créez un **fichier** `C:\ProgramData\GulOS\Backups` en administrateur) puis lancez le playbook : AME s'arrête et aucun réglage n'est appliqué.
- [ ] `Restore-Baseline` -> **Tout restaurer** se termine par `Restore finished and verified`, puis fond d'écran, couleurs et menu contextuel d'origine sont revenus après reconnexion.
- [ ] Avec un second compte Windows, vérifiez quels réglages utilisateur GulOS lui applique et ce qui est restauré.
- [ ] Une seconde exécution crée un dossier daté sous `Backups\snapshots\` sans écraser `baseline\`.
- [ ] `C:\ProgramData\GulOS\Logs\install-report.txt` existe et affiche l'état réel de sécurité.
- [ ] `sfc /scannow` ne rapporte aucune violation d'intégrité.
- [ ] `DISM /Online /Cleanup-Image /CheckHealth` indique un magasin de composants sain.
- [ ] Windows Update détecte, télécharge et installe une mise à jour cumulative proprement.
- [ ] `Audit-System.ps1 -CompareWith C:\ProgramData\GulOS\Logs\before.json` confirme :
  - Defender temps réel = `True`, Pare-feu = `True/True/True`, UAC = `1`, VBS/HVCI préservé.
  - `AllowTelemetry = 0`, `ExcludeWUDriversInQualityUpdate = 1`, `DODownloadMode = 0`.
  - Tâches télémétrie ciblées désactivées (`14 / 14` lorsqu'elles existent).
  - Nombre de processus et RAM au repos inférieurs ou égaux.
- [ ] `DisableWpad = 1` sous `Internet Settings\WinHttp` ; Windows Update, le Store et `winget` se connectent toujours (tester derrière un proxy WPAD si possible).
- [ ] Autorisez les pilotes dans le Toolkit, puis lancez la vérification de dérive : ils ne sont pas signalés, et « Réappliquer » ne les bloque pas de nouveau.
- [ ] Fond d'écran, écran de verrouillage et Toolkit (interface et `--cli`) fonctionnent toujours après une installation complète.
- [ ] Le Microsoft Store s'ouvre, Winget fonctionne, Calculatrice/Photos/Terminal s'ouvrent.
- [ ] Lancez `GulOS Toolkit` depuis le Menu Démarrer et testez `Toggle-WUDrivers`, `Toggle-MPO`, `Toggle-Peripherals` et `Restore-Baseline` (sur un snapshot jetable).
- [ ] Mesurez CPU/RAM au repos et, si pertinent, la latence DPC (LatencyMon) avant/après redémarrage.
