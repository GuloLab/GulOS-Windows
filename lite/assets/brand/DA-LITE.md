# Charte de Direction Artistique — GulOS LITE

Déclinaison **Playbook Windows 10/11 ultra-léger** (`lite/`, Safe In-Place pour petites configurations : 4–8 Go RAM, anciens iGPU, SSD/eMMC 64–128 Go) issue de la famille visuelle **GulOS** (*Gulo gulo*, le carcajou).

- **Emblème retenu** : Proposition 3 — *Vigilance Légère* (pose compacte 3/4 avant-gauche, 4 pattes au sol sans rocher, tête tournée vers le spectateur, **sans chevron ni marque verte sur l'épaule** : seuls les yeux et griffes sont en menthe-émeraude `#34D399`).
- **Sous-titre officiel** : `LITE`

---

## 1. Palette officielle — Ardoise & Vert Menthe

| Rôle | Couleur | Hex |
|---|---|---|
| Fond nuit ardoise (calme, tiers gauche bureau) | Ardoise nuit | `#0F1419` |
| Pelage sombre (ombres) | Ardoise profonde | `#182028` |
| Pelage principal | Ardoise-acier | `#22303C` |
| Pelage arêtes douces | Ardoise-brume | `#3B5164` |
| Accent principal (yeux, griffes, filet, aurore, DWM) | Menthe-émeraude | `#34D399` |
| Accent secondaire | Menthe clair | `#6EE7B7` |
| Masque facial & reflets supérieurs | Brume-menthe | `#E2FBF0` |
| Texte `Gul` | Blanc froid | `#F8FAFC` |
| Texte `OS` (`0,58 * rim + 0,42 * acc`) | Menthe givrée | `#99EACB` |
| Texte `LITE` (`0,45 * rim + 0,55 * acc`) | Menthe boréale | `#82E5C0` |
| Contour externe 2D (logo & icône) | Noir nocturne | `#0A0B0F` |

*Règle stricte : **zéro orange, zéro rouge, zéro violet** ; pelage ardoise froide `#22303C` (distinct du vert forêt saturé de **GulOS Kit** `#064E3B`) et accent menthe-émeraude `#34D399` (distinct du cyan-glacier de **GulOS OSINT** `#18E8F5`).*

---

## 2. Typographie & Grille (`1920×1080`)

- **Police** : `DejaVu Sans Bold` (open source).
- **Résolution wallpaper / lockscreen de base** : `1920×1080` (`16:9`).
- **Axe vertical central (bloc droit)** : `cx = 1386` (ancrage naturel du carcajou 3D sur le pli de l'aurore boréale).
- **Ligne de sol du carcajou 3D CGI** : `y_ground = 547` (lookdev mat anodisé biseauté, zéro contour noir 2D, zéro chevron épaule).
- **Filet lumineux bicolore** (`#34D399 → #E2FBF0`, `largeur = 460 px`) : `y = 567`.
- **`GulOS`** (`104 pt`) : `y = 595`.
- **`LITE`** (`30 pt`, tracking `11 px`) : `y = 717`.

---

## 3. Contenu du pack (`assets/brand/` & `GulOS-LITE-DA/`)

- `DA-LITE.md` — présente fiche de référence.
- `logo.png` — Logo 2D transparent `1024×1024` (normalisé `236 239 px` visibles, `22,53 %`, détourage BFS externe strict, îlot inter-pattes `808 px` vidé).
- `logo-512.png` — Logo 2D transparent `512×512`.
- `logo.svg` — Wrapper SVG (`512×512`, PNG embarqué en base64).
- `icon.png` — Icône de tête 3/4 transparente `512×512` (finition du cou en pointe sans collier, lisible dès `24×24`).
- `icon.ico` — Icône Windows multi-tailles (`16, 24, 32, 48, 64, 128, 256 px`).
- `wallpaper.png` — Wallpaper 3D CGI final `1920×1080` avec `GulOS` / `LITE`.
- `wallpaper.svg` — Wrapper SVG (`1920×1080`, PNG embarqué en base64).
- `lockscreen.png` — Écran de verrouillage vierge `1920×1080` (sans carcajou ni texte).
- `preview-lite-suite.png` — Planche de synthèse (logo, icône + barre des tâches `48/32/24 px`, alignement et wallpaper).
- `src/Executables/GulOS-Lite-Assets/theme.json` — Jeton de palette officiel pour le Toolkit.
- Archives sources conservées hors dépôt (`GulOS-LITE-DA/`) : `raw/` (`bg-lite.jpg`, `wp-integrated-lite.jpg`, `bg-lite-ext.jpg`, `gulos-lite-logo-raw.jpg`, `gulos-lite-icon-raw.jpg`) et `proposals/gulos-lite-proposals.png`.

---

## 4. Déclinaisons multi-résolutions (`assets/brand/wallpapers/`)

Sélection automatique selon la résolution de chaque écran dans `07-apply-branding.ps1` et `Toggle-Branding.ps1` (choix manuel disponible dans le Toolkit). Les `.apbx` embarquent `wallpaper.png` / `lockscreen.png` (`1920×1080`) plus les variantes haute qualité JPEG (`quality=90`, `subsampling=0`).

| Format | Ratio | Résolution | Wallpaper | Lockscreen | Ancrage `cx` |
|---|---|---|---|---|---|
| **FHD** | `16:9` | `1920×1080` | `wallpaper-1920x1080.png` | `lockscreen-1920x1080.png` | `1386 px` (`72,19 %`) |
| **2K / QHD** | `16:9` | `2560×1440` | `wallpaper-2560x1440.png` | `lockscreen-2560x1440.png` | `1848 px` (`72,19 %`) |
| **4K / UHD** | `16:9` | `3840×2160` | `wallpaper-3840x2160.png` | `lockscreen-3840x2160.png` | `2772 px` (`72,19 %`) |
| **Wide** | `21:9` | `3440×1440` | `wallpaper-3440x1440.png` | `lockscreen-3440x1440.png` | `2477 px` (`72,01 %`) |
| **Ultra-Wide** | `32:9` | `5120×1440` | `wallpaper-5120x1440.png` | `lockscreen-5120x1440.png` | `3686 px` (`71,99 %`) |
