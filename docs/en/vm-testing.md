# VM Validation Protocol (Phase 4)

Run this protocol against **two** Windows 11 24H2/25H2/26H2 snapshots before tagging any release:
1. **Clean VM**: fresh Windows 11 24H2 (`26100`), 25H2 (`26200`) or 26H2 (`26300`) Home/Pro.
2. **Lived-In VM**: same build populated with Chrome/Firefox, sample files in `OneDrive\`, a static DNS interface or VPN adapter, a pinned taskbar layout, a custom power plan, and pending Windows Updates.

## Pre-Run Baseline

1. Take a VM snapshot (`pre-gulos`).
2. Run `scripts\audit-system.ps1 -OutputPath C:\Temp\pre.json -NoPrompt`.
3. Note idle process count, RAM usage, active power plan and DNS settings.

## Apply Playbook

1. Copy `dist\GulOS-Playbook-<version>-EN.apbx` (and test `-FR.apbx` on a second snapshot).
2. Verify SHA-256 against `dist\SHA256SUMS.txt`.
3. Run via AME Wizard with **default options** first; test non-default options in a separate run:
   - `dns-quad9` + verify static DNS / VPN adapter is skipped in `install.log`.
   - `edge-remove` with **no** other browser -> confirm `edge-removal-skipped.flag` is created and Edge stays usable.
   - `edge-remove` **with** Firefox/Chrome -> confirm Edge is removed and WebView2 still works.
   - `onedrive-remove` -> confirm test files inside `OneDrive\` remain intact.
4. Reboot Windows once.
5. Re-enable **Windows Defender Real-Time Protection**.

## Post-Run Verification Checklist

- [ ] `C:\ProgramData\GulOS\Backups\baseline\` contains `services.json`, `tasks.json`, `power.json`, `dns.json` and `registry-values.json`.
- [ ] `icacls C:\ProgramData\GulOS`: no write access for `BUILTIN\Users`.
- [ ] Break the backup (create a **file** named `C:\ProgramData\GulOS\Backups` as administrator), then run the playbook: AME stops and no setting is applied.
- [ ] `Restore-Baseline` -> **Restore ALL** ends with `Restore finished and verified`; the original wallpaper, colors and context menu are back after signing in again.
- [ ] With a second Windows account, check which user settings GulOS applies to it and what gets restored.
- [ ] Re-running the playbook creates a new folder under `Backups\snapshots\` and does **not** overwrite `baseline\`.
- [ ] `C:\ProgramData\GulOS\Logs\install-report.txt` exists and shows accurate security state.
- [ ] `sfc /scannow` reports zero integrity violations.
- [ ] `DISM /Online /Cleanup-Image /CheckHealth` reports healthy component store.
- [ ] Windows Update checks, downloads and installs a cumulative update cleanly.
- [ ] `Audit-System.ps1 -CompareWith C:\ProgramData\GulOS\Logs\before.json` confirms:
  - Defender Real-Time = `True`, Firewall = `True/True/True`, UAC = `1`, VBS/HVCI preserved.
  - `AllowTelemetry = 0`, `ExcludeWUDriversInQualityUpdate = 1`, `DODownloadMode = 0`.
  - Targeted telemetry tasks disabled (`14 / 14` where present).
  - Lower or equal idle process count and RAM footprint.
- [ ] `DisableWpad = 1` under `Internet Settings\WinHttp`; Windows Update, Store and `winget` still connect (test behind a WPAD proxy if you have one).
- [ ] Allow driver updates in the Toolkit, then run the drift check: they are not reported, and re-apply does not block them again.
- [ ] Wallpaper, lockscreen and Toolkit (GUI and `--cli`) still work after a full install.
- [ ] Microsoft Store opens, Winget updates work, Calculator/Photos/Terminal open.
- [ ] Launch `GulOS Toolkit` from Start Menu and test `Toggle-WUDrivers`, `Toggle-MPO`, `Toggle-Peripherals` and `Restore-Baseline` (restore test on a disposable snapshot).
- [ ] Measure idle CPU, RAM, and optional DPC latency (LatencyMon) before vs after reboot.
