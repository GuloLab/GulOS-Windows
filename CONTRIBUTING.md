# Contributing to GulOS FOR WINDOWS

Thank you for helping improve **GulOS FOR WINDOWS Playbook**!

## Core Principles

1. **Zero placebo tweaks**: every change must have a documented Windows 11 mechanism and verifiable effect.
2. **Safe In-Place first**: never break existing user files, OneDrive sync folders, custom/VPN DNS, OEM power plans, or third-party services.
3. **Security intact by default**: Defender, Firewall, SmartScreen, UAC, VBS/HVCI and security updates stay ON unless explicitly opt-in with clear warnings.
4. **PowerShell 5.1 & pure ASCII**: all `.ps1` scripts must parse cleanly on Windows PowerShell 5.1 (no PS 7-only operators such as `??`, `&&`, `||`, or `?:`).
5. **Bilingual parity**: any UI option or text added to `src/playbook.conf.template` must be added to both `locales/en.json` and `locales/fr.json`.

## Local Checks Before Opening a PR

Run the automated non-destructive test suite (validates locales, XML, YAML graph, script references, options, base registry conflicts, PS 5.1 syntax, brand assets, color math, bloatware safety, VPN regex, APBX packaging and read-only audit JSON):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\Run-Tests.ps1
```

For behavioral changes affecting services, registry policies, networking or app removal, also follow the VM validation checklist in:
- English: [docs/en/vm-testing.md](docs/en/vm-testing.md)
- Français: [docs/fr/vm-testing.md](docs/fr/vm-testing.md)

## Reporting Issues & Proposing Tweaks

Use the templates under `.github/ISSUE_TEMPLATE/` and include your Windows 11 build number and `install-report.txt` excerpt where relevant.
