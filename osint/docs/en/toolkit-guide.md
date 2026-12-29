# GulOS OSINT Toolkit Guide

Launch **`GulOS OSINT Toolkit`** from the Start Menu (`Launch-OSINT-Toolkit.cmd --cli` for terminal mode).

| Tool | Purpose |
| :--- | :--- |
| `Check-OpsecLeaks.ps1` | Offline OPSEC audit by default (policies, DNS, MAC, VPN, Kill-Switch, timezone). Pass `-OnlineCheck` for explicit public exit-IP check. |
| `Toggle-MacSpoof.ps1` | Random valid LAA MAC, vendor-style LAA prefix (Intel/Realtek/Dell/Lenovo), custom MAC, or 1-click restore of original hardware MAC from `baseline\mac.json`. |
| `Toggle-KillSwitch.ps1` | WFP-correct reversible Windows Firewall Kill-Switch (`DefaultOutboundAction=Block` + `GulOS-OSINT-KS-*` Allow rules + `killswitch-state.json` restore). |
| `Check-Drift.ps1` | Post-Windows Update OPSEC drift check (`-CheckOnly` read-only) with optional re-apply. |
| `Toggle-NetworkHardening.ps1` | Toggle Public/Private profiles, IPv6, NetBIOS, mDNS, and flush DNS/ARP. |
| `Toggle-TimezoneLocale.ps1` | Switch system timezone between `UTC` and original baseline timezone. |
| `Manage-CaseWorkspace.ps1` | Create UTC-timestamped cases under `C:\OSINT-Cases\`, generate/verify SHA-256 chain of custody, and archive to ZIP. |
| `Inspect-Metadata.ps1` | Inspect metadata (ExifTool or native fallback) and produce stripped `_clean` copies without modifying original evidence. |
| `New-OsintBrowserProfile.ps1` | Launch isolated persistent per-case browser profiles or disposable ephemeral profiles wiped on close. |
| `Clean-OpsecTraces.ps1` | Granular cleanup: clipboard, DNS/ARP caches, Recent/JumpLists/RunMRU, `%TEMP%` (never touches `C:\OSINT-Cases\`). |
| `Manage-OsintPythonEnv.ps1` | Manage isolated Python venv at `C:\OSINT-Tools\venv\` (`sherlock-project`, `maigret`, `holehe`, `oletools`, `dnspython`, `python-whois`, `exifread`). |
| `Toggle-Branding.ps1` | Apply or clear the official **GulOS OSINT** wallpaper, lockscreen (`PersonalizationCSP`), and dark mode + Cyan-Glacier (`#18E8F5`) accent. |
| `Restore-Baseline.ps1` | Selective or full restore from `C:\ProgramData\GulOS-OSINT\Backups\baseline\`. |
