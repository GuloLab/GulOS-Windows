# Security Policy

## Transparency & Supply Chain

- **No opaque third-party binaries**: GulOS FOR WINDOWS ships only readable YAML configurations, plain PowerShell 5.1 / Batch scripts, and static image assets (`icon.ico`, `wallpaper.png`, `lockscreen.png`).
- **Always verify downloads**: check SHA-256 hashes of `.apbx` archives against `SHA256SUMS.txt` published alongside each official release under `https://github.com/GuloLab/GulOS-Windows/releases`.
- **Reproducible local builds**: anyone can audit the source and rebuild both EN and FR `.apbx` files locally using `scripts/build-apbx.ps1`.

## Windows Defender & AME Wizard

AME Wizard's TrustedUninstaller engine requires temporarily disabling **Windows Defender Real-Time Protection** while applying a playbook.
- GulOS **never** permanently disables Windows Defender, SmartScreen, Firewall, UAC, or Windows Update security.
- Always **re-enable Windows Defender Real-Time Protection** immediately after the post-install reboot.
- `C:\ProgramData\GulOS\Logs\install-report.txt` explicitly checks and flags if Real-Time Protection is still OFF.

## Reporting a Vulnerability

If you discover a security weakness, unsafe registry change, privilege issue, or destructive edge case in GulOS FOR WINDOWS Playbook:
- Please open a private security advisory on GitHub (`GuloLab/GulOS-Windows` -> **Security** -> **Report a vulnerability**) when possible.
- Otherwise, open an issue without posting sensitive personal credentials or exploit material.
- You can also write directly to [gulos@gulolab.fr](mailto:gulos@gulolab.fr).
