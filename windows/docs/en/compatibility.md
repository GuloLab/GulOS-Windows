# Compatibility — GulOS Playbook

## Anti-Cheats & Gaming

GulOS keeps default Windows kernel security intact, avoiding the usual anti-cheat conflicts seen in aggressive debloat scripts:

| Anti-Cheat / Platform | Default Status | Notes |
| :--- | :--- | :--- |
| **Riot Vanguard** | Compatible | Keep `disable-vbs` **unchecked** (HVCI/TPM requirements). |
| **FACEIT Anti-Cheat** | Compatible | Keep VBS/HVCI enabled if required by your account/OS config. |
| **Easy Anti-Cheat (EAC)** | Compatible | No kernel driver or security component removed. |
| **BattlEye** | Compatible | Untouched services, EventLog and Defender kept active. |
| **Ricochet** | Compatible | Standard Windows 11 security posture maintained. |
| **Steam / Epic / GOG / Battle.net** | Compatible | WebView2 Runtime is always preserved. |
| **Xbox / Game Pass** | Compatible | Store, Xbox Identity Provider and Teredo kept by default (`xbox-keep`). |

## Windows Update & Cumulative Upgrades

- Security and quality updates remain **100% active**.
- Automatic driver updates via WU are excluded by default (`ExcludeWUDriversInQualityUpdate=1`) to stop Windows from downgrading GPU/chipset drivers. Toggle back anytime using `GulOS Toolkit -> Toggle WU Drivers`.
- You can safely **re-run GulOS Playbook after a major feature update** (e.g., 24H2 -> 25H2): `baseline\` is preserved and a dated snapshot is written under `Backups\snapshots\`.

## VPNs, Custom DNS & Local Resolvers

- Optional DoH (`dns-quad9`, `dns-cloudflare`, `dns-mullvad`) is applied **only** to active physical DHCP adapters with **no static DNS configured**. If the DoH server does not answer, Windows falls back to plain (unencrypted) DNS.
- Adapters matching `TAP`, `TUN`, `Wintun`, `WireGuard`, `Tailscale`, `ZeroTier`, `OpenVPN`, `Hyper-V`, `vEthernet`, `WSL`, `Loopback`, `VMware`, `VirtualBox`, `Bluetooth`, `Cisco`, `Fortinet`, `AnyConnect`, `NordLynx`, `Proton` are explicitly skipped.
- Pi-hole / AdGuard Home / corporate static DNS setups are untouched.
- WPAD proxy auto-discovery is off for WinHTTP applications (`DisableWpad=1`). On a corporate network that relies on it, set the proxy manually or use `Restore Baseline`.

## Lived-In Windows PCs

- **Personal files & OneDrive**: never deleted, even if `onedrive-remove` is selected.
- **Browsers**: `edge-remove` checks for another installed browser (Chrome, Firefox, Brave, Vivaldi, Opera, LibreWolf, Floorp, Zen, Chromium). If none is found, removal aborts safely and falls back to Edge debloat policies.
- **Power plans**: existing OEM/Ryzen/custom power plans are never deleted.
- **Third-party services**: anti-cheats, VPNs, RGB/fan utilities and GPU software services are never modified.
- **Apps**: Store, Winget, Terminal, Calculator, Photos, Paint, Snipping Tool and OEM driver panels (NVIDIA, AMD, Intel, Realtek, Dolby) are never targeted.
- **WSL2 / Docker / Hyper-V**: left intact and fully functional.
