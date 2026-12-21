# Threat Model & Honest OPSEC Limits

| Level | Setup | What It Protects | What It Does NOT Protect |
| :--- | :--- | :--- | :--- |
| **1. Daily Hardened PC** | GulOS OSINT Safe In-Place + VPN + Mullvad Browser | Cuts Windows telemetry/ads/AI, local network leaks (LLMNR/NetBIOS/WPAD), casual browser tracking, accidental metadata leaks. | Cannot guarantee anonymity against ISP/OS-level adversaries or compromised files on host. |
| **2. Dedicated OSINT VM** | Windows 11 VM + GulOS OSINT + snapshots + Kill-Switch + UTC + isolated browser profiles | Separates investigations from personal identity/files; instant rollback via VM snapshot; clean MAC/exit IP hygiene. | Still a closed-source Windows kernel; host OS compromises propagate if clipboard/shared folders are enabled. |
| **3. High-Risk Anonymity** | **Whonix / Tails / Qubes OS** (outside Windows) | Strong Tor stream isolation, amnesic RAM-only sessions, strict kernel/network separation. | Out of scope for any Windows playbook. |

## Legal Reminder

Use GulOS OSINT **exclusively** for lawful open-source research, privacy protection, metadata hygiene, and authorized diagnostics.
