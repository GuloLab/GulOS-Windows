<p align="center">
  <img src="assets/brand/logo-512.png" alt="Logo GulOS FOR WINDOWS" width="180" />
</p>

<h1 align="center">GulOS FOR WINDOWS — Playbook</h1>

<p align="center">
  <a href="README.md">🇬🇧 Read in English</a>
</p>

**GulOS FOR WINDOWS** est un playbook Windows 11 transparent, modulaire et **Safe In-Place** pour **AME Wizard** (`.apbx`).  
Il cible **Windows 11 24H2 (build 26100), 25H2 (build 26200) et 26H2 (build 26300), éditions Home & Pro**, avec une hiérarchie claire :

1. **Stabilité & cohérence** — zéro règle contradictoire, intégrité `SFC`/`DISM` saine, conçu pour un Windows déjà installé.
2. **Sécurité intacte par défaut** — Defender, Pare-feu, SmartScreen, UAC, VBS/HVCI et mises à jour de sécurité restent actifs.
3. **Compatibilité Gaming** — conçu pour rester compatible avec Riot Vanguard, Easy Anti-Cheat, BattlEye, FACEIT, Ricochet, Steam et Xbox/Game Pass.
4. **Suppression de la télémétrie & vie privée pragmatique** — coupe télémétrie diagnostique, pubs, suggestions, Copilot/Recall/Widgets, LLMNR/WPAD ; DoH et randomisation MAC Wi-Fi en option.
5. **Performances réelles** — zéro tweak placebo, options réversibles et **GulOS Toolkit** intégré.

## Identité visuelle (Orange Dawn / Dusk)

<p align="center">
  <img src="assets/brand/preview-windows-suite.png" alt="Aperçu direction artistique GulOS FOR WINDOWS Orange Dawn / Dusk" width="820" />
</p>

- **Emblème** : *Prisme d'Aube* (famille visuelle carcajou GuloLab).
- **Palette** : Nuit crépusculaire `#120E1D` · Prune-ardoise `#35274D` · Orange horizon `#FF7A2F` · Pêche-ivoire `#FFE2C4`.
- **100 % optionnel** : fond d'écran, écran de verrouillage et mode sombre + accent `#FF7A2F` sont **décochés par défaut** dans AME Wizard et réversibles via `GulOS Toolkit -> GulOS Visual Identity` ou `Restore Baseline`.
- Charte complète : [assets/brand/DA-WINDOWS.md](assets/brand/DA-WINDOWS.md).

## Conception Safe In-Place (Windows ayant déjà du vécu)

Contrairement aux playbooks pensés uniquement pour une installation vierge, GulOS Playbook peut être appliqué sur un PC Windows 11 déjà utilisé (et ré-appliqué après une grosse mise à jour) :

- Crée un **point de restauration système** et une **sauvegarde baseline immuable** dans `C:\ProgramData\GulOS\Backups\baseline\` (les exécutions suivantes écrivent des snapshots datés sans écraser la baseline).
- **Ne supprime jamais vos fichiers personnels** ni le contenu du dossier OneDrive.
- **Préserve vos DNS/VPN/Pi-hole** : le DoH optionnel ne touche que les interfaces physiques actives en DHCP sans DNS statique.
- **Garde-fou Edge** : annule la suppression et se replie sur le débloat si aucun autre navigateur n'est détecté ; **WebView2 est toujours préservé**.
- **Liste Appx stricte** : zéro wildcard ; Store, Winget, Terminal, Calculatrice, Photos, Paint, Outil Capture et pilotes OEM ne sont jamais retirés.
- **Préserve vos plans d'alimentation et votre bureau/barre des tâches** sauf choix explicite.

## Démarrage rapide (Application du playbook)

1. Téléchargez **AME Wizard / AME Beta** depuis https://ameliorated.io/ (extrayez-le dans `tools\AME-Wizard\`, ignoré par Git, pour le garder en local dans le projet) ainsi que `GulOS-Playbook-<version>-FR.apbx` (ou `-EN.apbx`). Vous pouvez ensuite lancer `Launch-AME-Wizard.cmd` (ou `.\scripts\launch-ame-wizard.ps1`) pour ouvrir `dist\` à côté d'AME Wizard.
2. Vérifiez l'empreinte SHA-256 avec `SHA256SUMS.txt`.
3. Glissez-déposez le fichier `.apbx` dans AME Wizard.
4. Lorsque AME Wizard le demande, désactivez temporairement la protection temps réel de Windows Defender afin que TrustedUninstaller puisse s'exécuter.
5. Passez en revue les pages d'options (les valeurs sûres sont présélectionnées) puis lancez l'application.
6. **Redémarrez Windows** et **réactivez la protection temps réel de Windows Defender** dans *Sécurité Windows -> Protection contre les virus et menaces -> Gérer les paramètres*.
7. Consultez `C:\ProgramData\GulOS\Logs\install-report.txt` et lancez **GulOS Toolkit** (interface graphique **Orange Dawn / Dusk** bilingue FR/EN, ou `--cli` pour le mode terminal) depuis le Menu Démarrer pour l'audit ou les bascules réversibles.

## Build local

Prérequis : Windows PowerShell 5.1 et 7-Zip (`7z.exe` dans `PATH`) :

```powershell
# Valider le dépôt (locales, XML, graphe YAML, scripts, options, conflits, syntaxe PS, icône)
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\validate-playbook.ps1

# Générer les archives EN et FR dans .\dist\ avec SHA256SUMS.txt
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\build-apbx.ps1
```

Audit système en lecture seule (aucune modification) :

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\audit-system.ps1 -NoPrompt
```

## Documentation

- [Architecture](docs/fr/architecture.md)
- [Matrice des tweaks (inclus & exclus)](docs/fr/tweak-matrix.md)
- [Compatibilité (anti-cheats, mises à jour, VPN, PC vécu)](docs/fr/compatibility.md)
- [Protocole de validation en VM](docs/fr/vm-testing.md)

## Licence

Distribué sous licence **GPL-3.0** — voir [LICENSE](LICENSE). Maintenu par **GuloLab**.
