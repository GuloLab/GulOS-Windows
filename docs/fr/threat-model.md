# Modèle de menace & limites OPSEC honnêtes

| Niveau | Configuration | Ce que cela protège | Ce que cela NE protège PAS |
| :--- | :--- | :--- | :--- |
| **1. PC quotidien durci** | GulOS OSINT Safe In-Place + VPN + Mullvad Browser | Réduit télémétrie/pubs/IA Windows, bruit local (LLMNR/NetBIOS/WPAD), tracking navigateur courant et fuites de métadonnées. | Ne garantit pas l'anonymat face à un FAI/adversaire système ou un fichier malveillant sur l'hôte. |
| **2. VM OSINT dédiée** | VM Windows 11 + GulOS OSINT + snapshots + Kill-Switch + UTC + profils isolés | Sépare les enquêtes de votre identité personnelle ; rollback instantané par snapshot VM ; bonne hygiène MAC/IP/traces. | Reste un noyau Windows propriétaire ; attention au presse-papiers et dossiers partagés VM/hôte. |
| **3. Anonymat fort** | **Whonix / Tails / Qubes OS** (hors Windows) | Isolation Tor forte, sessions amnésiques en RAM, cloisonnement noyau/réseau strict. | Hors de portée de tout playbook Windows. |

## Rappel légal

Utilisez GulOS OSINT **exclusivement** pour la recherche en sources ouvertes légale, la vie privée, l'hygiène des métadonnées et les diagnostics autorisés.
