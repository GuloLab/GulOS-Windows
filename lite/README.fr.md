<p align="center">
  <img src="assets/brand/logo-512.png" alt="Logo GulOS LITE" width="180" />
</p>

<h1 align="center">GulOS LITE (Windows 10 / 11)</h1>

<p align="center">
  <a href="README.md">🇬🇧 Read in English</a>
</p>

Playbook **AME Wizard** léger et **Safe In-Place** par **GuloLab**, pensé pour les **configurations modestes** (4 à 8 Go de RAM, CPU 2 à 4 cœurs, eMMC 64 Go / petit SSD / HDD, iGPU) — **sans aucun compromis sur la sécurité**.

- Systèmes supportés : **Windows 10 22H2 (19045)** et **Windows 11 22H2–26H2 (22621, 22631, 26100, 26200, 26300)** — Home & Pro.
- Sécurité intacte à 100 % : Windows Defender (Temps réel, AV, Cloud, SmartScreen), Pare-feu Windows, UAC, **VBS/HVCI non touché**, BitLocker et correctifs de sécurité Windows Update. `UCPD.sys` n'est jamais modifié.
- Entièrement réversible : sauvegarde de base atomique (`C:\ProgramData\GulOS-Lite\Backups\baseline`) + **GulOS Lite Toolkit** (WPF NoConsole) avec raccourcis Bureau Public & Menu Démarrer.

Voir [docs/fr/tweak-matrix.md](docs/fr/tweak-matrix.md) pour la matrice complète des réglages et [README.md](README.md) pour la documentation anglaise.

## Identité visuelle (Ardoise & Vert Menthe)

<p align="center">
  <img src="assets/brand/preview-lite-suite.png" alt="Aperçu de la direction artistique GulOS LITE Ardoise & Vert Menthe" width="820" />
</p>

- **Emblème** : *Vigilance Légère* (famille carcajou GuloLab, épaule ardoise épurée sans chevron).
- **Palette** : Ardoise nuit `#0F1419` · Ardoise-acier `#22303C` · Menthe-émeraude `#34D399` · Brume-menthe `#E2FBF0`.
- **100 % opt-in** : fond d'écran, écran de verrouillage, mode sombre et accent `#34D399` sont **décochés par défaut** dans AME Wizard et réversibles via **GulOS Lite Toolkit** ou **Restaurer la baseline**.
- Charte complète : [assets/brand/DA-LITE.md](assets/brand/DA-LITE.md).

## Compilation & Vérification

```powershell
powershell -STA -NoProfile -ExecutionPolicy Bypass -File .\scripts\validate-playbook.ps1
powershell -STA -NoProfile -ExecutionPolicy Bypass -File .\scripts\build-apbx.ps1
powershell -STA -NoProfile -ExecutionPolicy Bypass -File .\tests\Run-Tests.ps1
```

## Important
- Après l'application via AME Wizard, réactivez la protection en temps réel Windows Defender (AME exige sa désactivation temporaire uniquement pendant l'installation).
