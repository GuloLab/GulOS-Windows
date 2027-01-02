# GulOS for Windows Playbooks

Monorepo unifié **GuloLab** regroupant les trois playbooks **AME Wizard** *Safe In-Place* pour Windows.

| Édition | Dossier | OS supportés | Politique sécurité | Objectif |
|---|---|---|---|---|
| **GulOS FOR WINDOWS** | [`windows/`](windows/) | Windows 11 (`24H2`–`26H2` : `26100`, `26200`, `26300`) | Defender, Pare-feu, UAC intacts ; bascule VBS optionnelle | Usage quotidien, performances, vie privée, suppression télémétrie, runtimes gaming & Toolkit réversible |
| **GulOS Lite** | [`lite/`](lite/) | Windows 10 `22H2` (`19045`) & Windows 11 (`22H2`–`26H2`) | **Zéro compromis** (Defender, Pare-feu, UAC, **VBS/HVCI** intacts) | Petites configs (4–8 Go RAM, eMMC / petit SSD / HDD, iGPU), `CompactOS`, visuels Lite/Ultra |
| **GulOS OSINT** | [`osint/`](osint/) | Windows 11 (`24H2`–`26H2` : `26100`, `26200`, `26300`) | OPSEC durci + Defender/Pare-feu/VBS intacts | Poste OSINT légal, randomisation MAC, kill-switch WFP, espaces d'enquête & outils forensics |

Voir [README.md](README.md) pour la documentation anglaise.

## Garanties communes
- **Safe In-Place** : s'applique sur un Windows déjà utilisé sans effacer vos données.
- **Réversible** : chaque édition crée une sauvegarde initiale immuable et installe son Toolkit WPF NoConsole (raccourcis Bureau Public & Menu Démarrer).
- **Vérifié** : chaque édition est validée automatiquement (XML, règles AME Wizard `0.8.4`, intégrité ZipCrypto `7z`, syntaxe PS 5.1, tests de restauration).

## Compiler & Tester

Depuis la racine du dépôt, pour chaque édition (`windows`, `lite`, `osint`) :

```powershell
powershell -STA -NoProfile -ExecutionPolicy Bypass -File .\windows\tests\Run-Tests.ps1
powershell -STA -NoProfile -ExecutionPolicy Bypass -File .\lite\tests\Run-Tests.ps1
powershell -STA -NoProfile -ExecutionPolicy Bypass -File .\osint\tests\Run-Tests.ps1
```

Les archives `.apbx` (EN et FR) ainsi que `SHA256SUMS.txt` sont générés dans `<edition>\dist\`.

## Assistance
Une question, un problème ? Écrivez à [gulos@gulolab.fr](mailto:gulos@gulolab.fr) ou [ouvrez un ticket](https://github.com/GuloLab/GulOS-Windows/issues).

## Licence
MIT — voir [LICENSE](LICENSE).
