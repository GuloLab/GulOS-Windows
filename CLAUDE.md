# GulOS Playbook

Playbook AME Wizard pour Windows 11 (26100/26200/26300), appliqué en TrustedInstaller
sur des PC réels. Priorités : réversibilité, sécurité, puis performances.

## Interdit sur cette machine
- Ne jamais exécuter `src/Executables/**/*.ps1`, `C:\ProgramData\GulOS\Toolkit` ni AME
  Wizard : ils modifient le système. Seule exception : ce que lance la suite de tests.
- `C:\ProgramData\GulOS` contient la vraie sauvegarde de ce PC : lecture seule.
- Un comportement système se valide en VM (`docs/fr/vm-testing.md`). Sinon, écrire
  « non vérifié en VM ».

## Vérifier
`powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\Run-Tests.ps1`
- Sans effet sur le système, mais régénère `dist/`.
- `Run-Tests.ps1` cherche surtout du texte dans les scripts. Un comportement se teste dans
  `Restore-Tests.ps1` : ruche de registre privée et cmdlets remplacées par des doublures.

## Règles
- `.ps1` : Windows PowerShell 5.1, ASCII pur. Textes accentués dans les JSON.
- Tout texte existe en EN et FR (`locales/`, `strings-*.json`, `docs/`).
- Toute valeur de registre écrite (YAML, script ou bascule) figure dans la liste de
  `GulOS-Toolkit/Registry-State.ps1`, sinon elle n'est ni sauvegardée ni restaurée.
- Service ou tâche ciblé : l'ajouter aussi aux listes de `scripts/common.ps1`.
- Tout réglage ajouté a une source Microsoft et une ligne dans les deux `tweak-matrix.md`.
- N'annoncer un succès (« OK », code 0) qu'après avoir relu l'état obtenu.
- `baseline\` est immuable et les baselines v0.2.0 (`.reg`) doivent rester restaurables.
- La version s'écrit seulement dans `src/playbook.conf.template`. Avant un tag, dater sa
  section du `CHANGELOG.md`, puis lancer `scripts/check-release.ps1 -Tag vX.Y.Z`.

## Pièges
- Sous SYSTEM, `HKCU:` n'est pas l'utilisateur : passer par `Get-InteractiveUserSid`.
- Dans une fonction, toute sortie non capturée s'ajoute à la valeur de retour.
- Le pilote UCPD refuse à PowerShell d'écrire `TaskbarDa` et `Dsh\AllowNewsAndInterests`,
  même dans une ruche privée : ce refus n'est pas un bug du script.
- AME ignore un code de sortie non nul, sauf avec `handleExitCodes` dans le YAML.
- Le Toolkit installé n'a pas accès à `scripts/common.ps1` : le code partagé va dans
  `GulOS-Toolkit/` (`Registry-State.ps1`, `Visual-Assets.ps1`).
- Shell : chemins absolus, pas de `cd` dans des appels parallèles.
