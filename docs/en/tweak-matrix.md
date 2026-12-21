# Tweak Matrix — GulOS OSINT

| Module | Base Layer | Opt-In Options | Reversibility |
| :--- | :--- | :--- | :--- |
| **00 Preflight** | Build check, restore point, immutable baseline (`services`, `tasks`, `DNS`, `MAC`, `timezone`, `netprofiles`, `registry-manifest`), offline `before.json` | None | `Restore-Baseline.ps1` |
| **01 Telemetry & AI** | `AllowTelemetry=0`, CEIP/AppCompat off, 14 named tasks disabled, ads, Copilot/Recall/Widgets off | None | `Restore-Baseline.ps1` |
| **02 OPSEC Privacy** | Advertising ID, Activity History, Bing Start search, SMBv1, AutoRun, WU no-forced-reboot & P2P off | `tz-utc`, `disable-location-sync` | `Toggle-TimezoneLocale.ps1`, `Restore-Baseline.ps1` |
| **03 Network OPSEC** | LLMNR, WPAD, Wi-Fi Sense, Remote Assistance off | `net-profile-public`, `wifi-mac-random`, `disable-netbios`, `disable-mdns`, `disable-ipv6`, `dns-mullvad`/`quad9`/`cloudflare` | `Toggle-NetworkHardening.ps1`, `Restore-Baseline.ps1` |
| **04 Browsers** | Order: `browsers.yml` before `edge.yml` | `install-mullvad`, `install-tor`, `install-librewolf`, `install-firefox`, `edge-debloat`/`edge-remove` | Uninstall / official policies |
| **05 OSINT Suite** | None forced | `tool-wireguard`, `tool-mullvadvpn`, `tool-protonvpn`, `tool-veracrypt`, `tool-gpg4win`, `tool-wireshark`, `tool-nmap`, `tool-keepassxc`, `tool-exiftool`, `tool-obsidian`, `tool-7zip`, `tool-greenshot`, `tool-python-git`, `tool-ytdlp-ffmpeg`, `tool-jq-ripgrep`, `tool-hxd`, `tool-winmerge` | `Manage-Apps.ps1` / winget uninstall |
| **06 Bloatware & Services** | Exact-match Appx cleanup (provisioned-first, incl. `QuickAssist`, `PowerAutomateDesktop`, `DevHome`, `CrossDevice`); `DiagTrack`, `dmwappushservice`, `MapsBroker`, `RetailDemo`, `RemoteRegistry` Disabled; `WerSvc` Manual | `remove-clipchamp`, `remove-teams`, `remove-outlook`, `remove-phonelink`, `onedrive-keep`/`no-autostart`/`remove`, `fast-startup-off`, `disable-printing`, `disable-bluetooth`, `disable-wsearch`, `ui-taskbar-end-task` (checked by default: native `TaskbarEndTask=1`) | `Restore-Baseline.ps1` |
| **07 Post-Install & Branding** | Deploys assets + Toolkit + shortcut + `install-report.txt` | `brand-wallpaper`, `brand-lockscreen`, `brand-accent` (all unchecked by default) | `Toggle-Branding.ps1`, `Restore-Baseline.ps1` (`appearance.json`) |

## Intentionally Excluded

- Silent MAC spoofing or silent Kill-Switch activation during AME Wizard (could lock out remote/802.1X systems — always opt-in via Toolkit).
- Disabling Defender, Firewall, SmartScreen, UAC, VBS/HVCI, or Windows Update.
- Offensive tooling or access-control bypass utilities.
- **Everything / EverythingToolbar**: intentionally excluded from `GulOS OSINT` because global NTFS filename indexing retains local investigation filenames (available as an opt-in option in `GulOS FOR WINDOWS`).
- Placebo TCP/IP tweaks, `bcdedit useplatformclock`, wildcard Appx removal, mega `hosts` lists.
