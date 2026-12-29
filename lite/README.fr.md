# GulOS Lite (Windows 10 / 11)

Playbook **AME Wizard** léger et **Safe In-Place** par **GuloLab**, pensé pour les **configurations modestes** (4 à 8 Go de RAM, CPU 2 à 4 cœurs, eMMC 64 Go / petit SSD / HDD, iGPU) — **sans aucun compromis sur la sécurité**.

- Systèmes supportés : **Windows 10 22H2 (19045)** et **Windows 11 22H2–26H2 (22621, 22631, 26100, 26200, 26300)** — Home & Pro.
- Sécurité intacte à 100 % : Windows Defender (Temps réel, AV, Cloud, SmartScreen), Pare-feu Windows, UAC, **VBS/HVCI non touché**, BitLocker et correctifs de sécurité Windows Update. `UCPD.sys` n'est jamais modifié.
- Entièrement réversible : sauvegarde de base atomique (`C:\ProgramData\GulOS-Lite\Backups\baseline`) + **GulOS Lite Toolkit** (WPF NoConsole) avec raccourcis Bureau Public & Menu Démarrer.

Voir [docs/fr/tweak-matrix.md](docs/fr/tweak-matrix.md) pour la matrice complète des réglages et [README.md](README.md) pour la documentation anglaise.

## Compilation & Vérification

```powershell
powershell -STA -NoProfile -ExecutionPolicy Bypass -File .\scripts\validate-playbook.ps1
powershell -STA -NoProfile -ExecutionPolicy Bypass -File .\scripts\build-apbx.ps1
powershell -STA -NoProfile -ExecutionPolicy Bypass -File .\tests\Run-Tests.ps1
```

## Important
- Après l'application via AME Wizard, réactivez la protection en temps réel Windows Defender (AME exige sa désactivation temporaire uniquement pendant l'installation).
- Direction artistique provisoire : **Ardoise & Vert Menthe/Émeraude** (`#0F1419`, `#182028`, `#34D399`, `#A7F3D0`), remplaçable ultérieurement via `scripts\generate-brand-assets.py`.
