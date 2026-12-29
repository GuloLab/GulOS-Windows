# Tweak Matrix — Included & Intentionally Excluded

## Module Overview

| Module | Base Layer (always applied) | AME Wizard Options | Reversible via Toolkit / Backup |
| :--- | :--- | :--- | :--- |
| **00 Preflight & Backup** | OS build check, System Restore point, immutable baseline export, `before.json` audit | None | Baseline stored in `C:\ProgramData\GulOS\Backups\baseline\` |
| **01 Telemetry** | `AllowTelemetry=0`, CEIP off, AppCompat telemetry off, WER `DontSendAdditionalData=1`, 14 explicitly named tasks disabled, `ContentDeliveryManager` ads/suggestions off | None | `Restore-Baseline.ps1` |
| **02 Privacy & Network** | Advertising ID off, `Start_TrackProgs=0`, Activity Upload off, Bing web search in Start off, speech/ink personalization off, LLMNR off, WPAD auto-discovery off for WinHTTP (`DisableWpad=1`), Wi-Fi Sense off, Remote Assistance off | `dns-keep` (default) / `dns-quad9` / `dns-cloudflare` / `dns-mullvad`; `wifi-mac-random` | `Restore-Baseline.ps1` / Windows Settings |
| **03 Security & WU** | SMBv1 off, AutoRun off (`255`), `DODownloadMode=0` (no P2P), `ExcludeWUDriversInQualityUpdate=1` + Home parity (`SearchOrderConfig=0`, `PreventDeviceMetadataFromNetwork=1`); **Defender/Firewall/SmartScreen/UAC/VBS kept intact** | `disable-vbs` (unchecked by default, explicit warning) | `Toggle-VBS.ps1`, `Toggle-WUDrivers.ps1` |
| **04 AI & Bloatware** | Copilot off, Recall/AI snapshots off, Widgets off; exact-match removal (provisioned-first) of core consumer bloatware | `edge-debloat` (default) / `edge-remove`; `install-firefox`, `install-brave`, `install-librewolf` (before Edge check); `onedrive-keep`/`no-autostart`/`remove`; `xbox-keep`/`remove-apps`; optional `remove-clipchamp`, `remove-teams`, `remove-outlook`, `remove-phonelink` (+ `CrossDevice`), `remove-todos`, `remove-powerautomate`, `remove-devhome`, `remove-quickassist`; optional `winget` bundle: `app-gaming-runtimes`, `app-nanazip`, `app-powertoys`, `app-eartrumpet`, `app-vlc`, `app-keepassxc`, `app-notepadpp`, `app-crow` | Store reinstall / `Manage-Apps.ps1` |
| **05 Performance** | Game Mode ON, background GameDVR off (`AppCaptureEnabled=0`, `GameDVR_Enabled=0`), conservative MMCSS (`SystemResponsiveness=10`, `Games` Scheduling Category High); **HAGS & MPO kept ON** | `power-keep` (default) / `power-gulos` (desktop) / `power-laptop` (AC responsive, DC battery-saving); `fast-startup-off` (checked by default); `visuals-optimize` | `Toggle-MPO.ps1`, `Restore-Baseline.ps1` |
| **06 Services** | `DiagTrack` (Disabled), `dmwappushservice` (Disabled), `MapsBroker` (Disabled), `RetailDemo` (Disabled), `RemoteRegistry` (Disabled), `WerSvc` (Manual) | `disable-printing` (`Spooler`), `disable-bluetooth` (`bthserv`), `disable-wsearch` (`WSearch`) | `Toggle-Peripherals.ps1`, `Restore-Baseline.ps1` |
| **07 UI, Explorer & Branding** | Copies `icon.ico`, `wallpaper.png`, `lockscreen.png` passively to `C:\ProgramData\GulOS\Assets\` (desktop untouched) | `ui-taskbar-end-task` (checked by default: native `TaskbarEndTask=1`), `ui-everything-toolbar` (opt-in: `voidtools.Everything` + `srwi.EverythingToolbar.Launcher`; hides taskbar Search button `SearchboxTaskbarMode=0` only if both succeed, Start Menu search & `WSearch` untouched), `ui-classic-context`, `ui-show-extensions`, `ui-clean-taskbar`, `brand-wallpaper`, `brand-lockscreen`, `brand-accent` | `Toggle-Branding.ps1`, `Restore-Baseline.ps1` (`appearance.json`) |
| **08 Post-Install** | Installs `GulOS Toolkit`, Start Menu shortcut, `after.json`, `install-report.txt` | None | N/A |

## Intentionally Excluded Tweaks (Why Not Included)

| Excluded Tweak | Reason |
| :--- | :--- |
| Disabling Windows Defender / SmartScreen / Firewall / UAC | Violates security-first principle; marginal or zero gaming gain. |
| Disabling Windows Update | Leaves the OS exposed to unpatched vulnerabilities. |
| Disabling CPU mitigations (Spectre/Meltdown) | Reduces kernel/hardware security for negligible gaming gains on modern CPUs. |
| `bcdedit useplatformclock` / synthetic timers | Can degrade frame pacing, increase DPC latency and hurt modern CPU scheduling. |
| Disabling C-States | Hurts single-core turbo boost frequencies on modern Intel/AMD processors. |
| Disabling Pagefile / `DisablePagingExecutive` / `LargeSystemCache` | Causes OOM crashes, hurts caching and provides no benefit on Windows 11. |
| TCP/IP myths (`TcpAckFrequency`, global `TCPNoDelay`, `NetworkThrottlingIndex=ffffffff`) | Legacy or situational tweaks with no consistent gain and potential throughput regressions. |
| Mega `hosts` blocklists / aggressive firewall blocking | Frequently breaks Microsoft Store, Xbox Live, Windows Update and game licensing. |
| Disabling Teredo by default | Used by some Xbox / Game Pass peer-to-peer multiplayer titles. |
| Disabling `EventLog`, `WpnService`, `SysMain`, `Dhcp`, `Dnscache`, `BITS`, `CryptSvc` | Breaks diagnostics, notifications, updates or core OS reliability with no proven net gain. |
| `DISM /ResetBase` during install | Prevents uninstalling a recent Windows cumulative update if needed. |
| Wildcard `Remove-AppxPackage` | Risks removing Store, Winget, Terminal, codecs or OEM driver control panels. |
| `GlobalUserDisabled` for all background apps | Breaks legitimate apps/widgets on lived-in PCs. |
