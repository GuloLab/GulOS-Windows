# GulOS for Windows Playbooks

Unified monorepo by **GuloLab** containing all three Safe In-Place **AME Wizard** playbooks for Windows.

| Edition | Folder | Target OS | Security Policy | Focus |
|---|---|---|---|---|
| **GulOS FOR WINDOWS** | [`windows/`](windows/) | Windows 11 (`24H2`–`26H2`: `26100`, `26200`, `26300`) | Defender, Firewall, UAC intact; optional VBS toggle | Daily driver performance, privacy, telemetry removal, gaming runtimes & reversible Toolkit |
| **GulOS Lite** | [`lite/`](lite/) | Windows 10 `22H2` (`19045`) & Windows 11 (`22H2`–`26H2`) | **Zero compromises** (Defender, Firewall, UAC, **VBS/HVCI** intact) | Low-spec PCs (4–8 GB RAM, eMMC / small SSD / HDD, iGPU), `CompactOS`, Lite/Ultra visuals |
| **GulOS OSINT** | [`osint/`](osint/) | Windows 11 (`24H2`–`26H2`: `26100`, `26200`, `26300`) | Hardened OPSEC + Defender/Firewall/VBS intact | Lawful OSINT workstation, MAC randomization, WFP kill-switch, case workspaces & forensics tools |

See [README.fr.md](README.fr.md) for French documentation.

## Common Guarantees
- **Safe In-Place**: applies cleanly on existing Windows installations without wiping user data.
- **Reversible**: every edition creates an immutable baseline backup and installs a native WPF NoConsole Toolkit with Desktop and Start Menu shortcuts.
- **Verified**: every edition passes automated validation, 7-Zip ZipCrypto integrity tests, and AME Wizard `0.8.4` compatibility rules.

## Build & Test

Run tests from the repository root for any edition (`windows`, `lite`, or `osint`):

```powershell
powershell -STA -NoProfile -ExecutionPolicy Bypass -File .\windows\tests\Run-Tests.ps1
powershell -STA -NoProfile -ExecutionPolicy Bypass -File .\lite\tests\Run-Tests.ps1
powershell -STA -NoProfile -ExecutionPolicy Bypass -File .\osint\tests\Run-Tests.ps1
```

Each suite outputs EN and FR `.apbx` archives + `SHA256SUMS.txt` into `<edition>\dist\`.

## Third-Party Binaries
AME Wizard / AME Beta is **not** redistributed in this repository. Place your local executable inside `tools\AME-Wizard\` (gitignored) and download it only from the official Ameliorated website.

## Support
A question or a problem? Write to [gulos@gulolab.fr](mailto:gulos@gulolab.fr) or [open an issue](https://github.com/GuloLab/GulOS-Windows/issues).

## License
MIT — see [LICENSE](LICENSE).
