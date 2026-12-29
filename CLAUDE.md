# GulOS for Windows Playbooks (Monorepo)

Monorepo regroupant les 3 playbooks AME Wizard **GuloLab** :
- `windows/` — **GulOS FOR WINDOWS** (Windows 11 `26100`/`26200`/`26300`)
- `lite/` — **GulOS Lite** (Windows 10 `19045` & Windows 11 `22621`–`26300`, sécurité 100 % intacte)
- `osint/` — **GulOS OSINT** (Windows 11 `26100`/`26200`/`26300`, poste OSINT légal & OPSEC)

Priorités : réversibilité, sécurité, puis performances.

## Interdit sur cette machine
- Ne jamais exécuter `<edition>/src/Executables/**/*.ps1`, `C:\ProgramData\GulOS*` ni AME
  Wizard : ils modifient le système. Seule exception : ce que lance la suite de tests.
- Un comportement système se valide en VM (`windows/docs/fr/vm-testing.md`). Sinon, écrire
  « non vérifié en VM ».

## Vérifier
```powershell
powershell -STA -NoProfile -ExecutionPolicy Bypass -File .\windows\tests\Run-Tests.ps1
powershell -STA -NoProfile -ExecutionPolicy Bypass -File .\lite\tests\Run-Tests.ps1
powershell -STA -NoProfile -ExecutionPolicy Bypass -File .\osint\tests\Run-Tests.ps1
```
- Sans effet sur le système, mais régénère `<edition>/dist/`.

## Règles
- `.ps1` / `.vbs` : Windows PowerShell 5.1, ASCII pur. Textes accentués dans les JSON.
- Tout texte existe en EN et FR (`locales/`, `strings-*.json`, `docs/`).
- Toute valeur de registre écrite (YAML, script ou bascule) figure dans la liste de
  `Registry-State.ps1` de son édition.
- Le pilote UCPD refuse à PowerShell d'écrire `TaskbarDa`, `ShellFeedsTaskbarViewMode` et
  `Dsh\AllowNewsAndInterests`, même dans une ruche privée.
- La version de chaque édition s'écrit uniquement dans `<edition>/src/playbook.conf.template`.
- Tags de release : `windows-vX.Y.Z`, `lite-vX.Y.Z`, `osint-vX.Y.Z`.
