# Tweak Matrix — GulOS Lite

| Stage | Setting / Target | Default | Reversible | OS | Security |
|---|---|---|---|---|---|
| `00` | Atomic baseline backup (`registry-values.json`, services, tasks, power, CompactOS, hibernation) | Always | — | Win 10/11 | Hardened ACL (`Protect-GulOSLiteRoot`) |
| `01` | Telemetry (`AllowTelemetry`, CEIP, AppCompat, WER, ads & suggestions) | On | Yes | Win 10/11 | Intact (`26H2` safe) |
| `02` | Privacy & network (LLMNR, WPAD, Advertising ID, Bing Search, activity feed) | On | Yes | Win 10/11 | Intact |
| `02` | DNS (`Quad9` / `Cloudflare` / `Mullvad`) | Keep | Yes | Win 11 DoH / Win 10 DNS + DHCP rollback | Excludes VPN/virtual adapters |
| `03` | `SMB1=0`, `NoDriveTypeAutoRun=255`, `DODownloadMode=0` | On | Yes | Win 10/11 | Hardened |
| `03` | Defender, Firewall, UAC, **VBS/HVCI**, BitLocker, WU security updates | **Intact** | — | Win 10/11 | **100% preserved** |
| `03` | Exclude drivers from Windows Update (`wu-exclude-drivers`) | Option | Yes | Win 10/11 | Security intact |
| `04` | Copilot, Recall (Win 11), Widgets / News (`TaskbarDa` / `ShellFeedsTaskbarViewMode`) | On | Yes | Win 10/11 | `UCPD.sys` untouched |
| `04` | Edge debloat (or removal if an alternative browser is installed) | Debloat | — | Win 10/11 | Intact |
| `04` | OneDrive (`keep` / `no-autostart` / `remove`) | No autostart | Yes | Win 10/11 | Intact |
| `04` | Exact-name bloatware removal (zero wildcards, provisioned before user) | On | — | Win 10 + Win 11 | Store/Terminal/Drivers protected |
| `05` | Visual presets (`Lite` / `Ultra` / `Keep`) — ClearType preserved | `Lite` | Yes | Win 10/11 | Intact |
| `05` | Storage: `CompactOS`, safe Temp/WU cache cleanup | `CompactOS` ON | Yes | Win 10/11 | Intact |
| `05` | Hibernation OFF / Fast Startup OFF | FastStartup OFF | Yes | Win 10/11 | Intact |
| `05` | Power plan (`power-lite` / `power-keep` / `power-high`) | `power-lite` | Yes | Win 10/11 | S0ix/S3 safe |
| `06` | Core non-security services (`DiagTrack`, `dmwappushservice`, `MapsBroker`, `RetailDemo`, `RemoteRegistry`, `WerSvc`) | Disabled | Yes | Win 10/11 | Intact |
| `06` | Optional services (`WSearch`, `SysMain`, `Spooler`, `bthserv`) | Kept | Yes | Win 10/11 | Intact |
| `07` | Taskbar End Task, classic context menu (Win 11), file extensions visible | EndTask + Ext | Yes | Win 11 guarded | Intact |
| `07` | EverythingToolbar (`ui-everything-toolbar`) | Option | Yes | Win 10/11 | `WSearch` untouched |
| `07` | Multi-monitor branding (`wallpaper` primary / `lockscreen` secondary, `#34D399`) | Option | Yes | Win 10/11 | Intact |
| `08` | GulOS Lite Toolkit + Public Desktop & Start Menu shortcuts + Before/After report | Always | — | Win 10/11 | Intact |
