# Contributing to GulOS OSINT

1. **Lawful & defensive only**: OSINT research, OPSEC, metadata hygiene, and authorized diagnostics.
2. **Honest OPSEC**: never claim Windows provides nation-state anonymity.
3. **PowerShell 5.1 & pure ASCII**: no PS 7-only operators; UTF-8 strings belong in `locales/*.json` or `strings-*.json`.
4. **Reversible by design**: every network/MAC/firewall toggle must be reversible in `Restore-Baseline.ps1`.
5. Run `powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\Run-Tests.ps1` before opening a PR.
