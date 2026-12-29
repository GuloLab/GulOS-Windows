<p align="center">
  <img src="assets/brand/logo-512.png" alt="Logo GulOS OSINT" width="180" />
</p>

<h1 align="center">GulOS OSINT</h1>

<p align="center">
  <a href="README.md">🇬🇧 Read in English</a>
</p>

**GulOS OSINT** est un playbook Windows 11 autonome, modulaire et dédié à l'**OSINT légal et à l'OPSEC** pour **AME Wizard** (`.apbx`), compatible **Windows 11 24H2 (`26100`), 25H2 (`26200`) et 26H2 (`26300`), Home & Pro**.

> **Avertissement OPSEC honnête** : ce playbook réduit fortement le bruit Windows et les fuites accidentelles, **mais ne remplace ni Whonix ni Tails**. Pour un anonymat fort ou des fichiers/liens non fiables, utilisez toujours une VM Linux jetable, Whonix ou Tails.

## Points clés

- **Sécurité Windows intacte** : Defender, Pare-feu, SmartScreen, UAC, VBS/HVCI et mises à jour de sécurité actifs.
- **Anti-fuites par défaut** : télémétrie, CEIP, pubs, Copilot, Recall, Widgets, LLMNR, WPAD et Wi-Fi Sense coupés.
- **Durcissement réseau opt-in** : profil Public, bascules NetBIOS/mDNS/IPv6, randomisation MAC Wi-Fi, DoH (interfaces physiques DHCP uniquement — VPN/WSL/DNS statiques intacts).
- **Suite OSINT opt-in (`winget`)** : Mullvad Browser, Tor Browser, LibreWolf, Firefox (installés avant le retrait d'Edge), WireGuard, Mullvad VPN, Wireshark, Nmap, KeePassXC, ExifTool, Obsidian, 7-Zip, CROW (GuloLab), Python 3.12 + Git, yt-dlp + FFmpeg.
- **`GulOS OSINT Toolkit` supercomplet** (GUI WinForms 3 colonnes bilingue FR/EN + CLI, `theme.json` plug-and-play) :
  - **MAC Spoofing réversible** (LAA unicast valides + restauration MAC d'origine)
  - **Kill-Switch Pare-feu VPN réversible** (règles `GulOS-OSINT-KS-*`)
  - **Audit OPSEC & fuites** (100 % hors-ligne par défaut, `-OnlineCheck` opt-in)
  - **Dossiers d'enquête** (`C:\OSINT-Cases\`, horodatage UTC, chaîne SHA-256)
  - **Inspecteur & nettoyeur de métadonnées** (copie `_clean`, original préservé)
  - **Profils navigateurs isolés & éphémères** (suppression auto à la fermeture)
  - **Venv Python OSINT isolé** (`C:\OSINT-Tools\venv\`)
  - **Nettoyeur de traces locales**, **bascule fuseau UTC**, **restauration baseline complète**

## Build & Tests locaux

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\Run-Tests.ps1
```

Pour lancer **AME Wizard / AME Beta** en local sans commiter le binaire propriétaire : téléchargez-le depuis https://ameliorated.io/, extrayez-le dans `tools\AME-Wizard\` (ignoré par Git), puis lancez `Launch-AME-Wizard.cmd` (ou `.\scripts\launch-ame-wizard.ps1`).

## Identité visuelle (Cobalt-Pétrole & Cyan-Glacier)

<p align="center">
  <img src="assets/brand/preview-osint-suite.png" alt="Aperçu direction artistique GulOS OSINT Cobalt-Pétrole & Cyan-Glacier" width="820" />
</p>

- **Emblème** : *Optique Polaire* (famille visuelle carcajou GuloLab — zéro rouge/orange).
- **Palette** : Pétrole nuit `#071118` · Bleu pétrole profond `#0D2536` · Cobalt-acier `#1B3F59` · Cyan-glacier `#18E8F5` · Blanc givre `#E8FAFC`.
- **100 % optionnel** : fond d'écran, écran de verrouillage et mode sombre + accent `#18E8F5` sont **décochés par défaut** et réversibles via `Toggle-Branding.ps1` / `Restore-Baseline.ps1`.
- Charte complète : [assets/brand/DA-OSINT.md](assets/brand/DA-OSINT.md).

## Documentation

- [Architecture](docs/fr/architecture.md)
- [Modèle de menace & limites](docs/fr/threat-model.md)
- [Matrice des tweaks](docs/fr/tweak-matrix.md)
- [Guide du Toolkit](docs/fr/toolkit-guide.md)
- [Protocole de test VM](docs/fr/vm-testing.md)

Licence **GPL-3.0** ([LICENSE](LICENSE)) — **GuloLab**.
