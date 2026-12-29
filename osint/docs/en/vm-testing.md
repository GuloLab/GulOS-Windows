# VM OPSEC Validation Protocol

1. Snapshot a clean Windows 11 24H2 (`26100`), 25H2 (`26200`) or 26H2 (`26300`) VM.
2. Apply `dist\GulOS-OSINT-0.1.0-EN.apbx` (or `-FR.apbx`) in AME Wizard.
3. Reboot and re-enable Windows Defender Real-Time Protection.
4. Confirm `C:\ProgramData\GulOS-OSINT\Backups\baseline\` contains `mac.json`, `timezone.json`, `dns.json`, `netprofiles.json`, `services.json`, `tasks.json`, `registry-manifest.json`.
5. Test `Toggle-MacSpoof.ps1` (apply LAA MAC, verify change, restore original MAC).
6. Test `Toggle-KillSwitch.ps1` (block non-VPN adapter, confirm traffic stops, remove rules, confirm traffic resumes).
7. Run `Check-OpsecLeaks.ps1` offline, then `-OnlineCheck` behind your VPN and verify DNS/IPv6/WebRTC leak tests in Mullvad/Tor Browser.
8. Test `Manage-CaseWorkspace.ps1`, `Inspect-Metadata.ps1` (`_clean` copy), and `New-OsintBrowserProfile.ps1` (ephemeral wipe check).
9. Test `Restore-Baseline.ps1` on a disposable snapshot.
