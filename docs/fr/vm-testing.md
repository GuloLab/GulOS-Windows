# Protocole de validation OPSEC en VM

1. Créez un snapshot d'une VM Windows 11 24H2 (`26100`), 25H2 (`26200`) ou 26H2 (`26300`).
2. Appliquez `dist\GulOS-OSINT-0.1.0-FR.apbx` (ou `-EN.apbx`) dans AME Wizard.
3. Redémarrez et réactivez la protection temps réel de Windows Defender.
4. Vérifiez que `C:\ProgramData\GulOS-OSINT\Backups\baseline\` contient `mac.json`, `timezone.json`, `dns.json`, `netprofiles.json`, `services.json`, `tasks.json`, `registry-manifest.json`.
5. Testez `Toggle-MacSpoof.ps1` (MAC LAA aléatoire, vérification, restauration MAC d'origine).
6. Testez `Toggle-KillSwitch.ps1` (blocage hors-VPN, confirmation coupure, suppression règles, reprise trafic).
7. Lancez `Check-OpsecLeaks.ps1` hors-ligne, puis `-OnlineCheck` derrière votre VPN + tests fuites DNS/IPv6/WebRTC dans Mullvad/Tor Browser.
8. Testez `Manage-CaseWorkspace.ps1`, `Inspect-Metadata.ps1` (copie `_clean`), et `New-OsintBrowserProfile.ps1` (effacement profil éphémère).
9. Testez `Restore-Baseline.ps1` sur un snapshot jetable.
