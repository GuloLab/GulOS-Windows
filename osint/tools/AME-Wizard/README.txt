AME Wizard / AME Beta - Local Placement Folder
===============================================

Why the executable is not bundled in this repository:
- Ameliorated prohibits third-party redistribution or mirroring of the
  proprietary AME Beta / AME Wizard GUI executable.
- Keeping this Git repository free of opaque third-party binaries preserves
  compliance with GPL-3.0 and SECURITY.md.

How to use AME Wizard / AME Beta locally with this project:
1. Download the official release from:
   https://ameliorated.io/
2. Extract the executable into this folder:
   tools\AME-Wizard\
3. Run Launch-AME-Wizard.cmd from the repository root (or run
   .\scripts\launch-ame-wizard.ps1 in PowerShell).

Git hygiene:
- Everything placed inside tools\AME-Wizard\ (except this README.txt) is
  ignored by Git via .gitignore and will never be committed or pushed.
