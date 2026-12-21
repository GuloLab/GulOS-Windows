# Security Policy — GulOS OSINT

- **Zero opaque binaries**: readable YAML, PowerShell 5.1, Batch, JSON, and static icons only.
- **Third-party tools**: installed exclusively via `winget` official package IDs on explicit opt-in.
- **Security intact**: Defender, Firewall, SmartScreen, UAC, VBS/HVCI and security updates stay ON by default.
- **Verify hashes**: always check `.apbx` SHA-256 values against `SHA256SUMS.txt`.
- **Report vulnerabilities**: open a private GitHub Security Advisory on `GuloLab/GulOS-OSINT` once published.
