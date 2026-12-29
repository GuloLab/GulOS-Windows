"""Generate official studio-grade Slate & Mint/Emerald brand assets for GulOS Lite.

Produces:
- assets/brand/icon.png (512x512 PNG)
- src/playbook.png (512x512 PNG)
- src/Executables/GulOS-Lite-Assets/icon.ico (multi-size 16..256)
- assets/brand/wallpapers/{wallpaper,lockscreen}-{1920x1080,2560x1440,3840x2160,3440x1440,5120x1440}.png
- src/Executables/GulOS-Lite-Assets/{wallpaper,lockscreen}.png (1920x1080)
- src/Executables/GulOS-Lite-Assets/{wallpaper,lockscreen}-{2560x1440,3840x2160,3440x1440,5120x1440}.jpg (4:4:4 q=98)
"""

from __future__ import annotations

import math
import os
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

REPO_ROOT = Path(__file__).resolve().parent.parent
BRAND_DIR = REPO_ROOT / "assets" / "brand"
WP_OUT_DIR = BRAND_DIR / "wallpapers"
SRC_DIR = REPO_ROOT / "src"
ASSETS_DIR = SRC_DIR / "Executables" / "GulOS-Lite-Assets"

# Official DA: Slate & Mint/Emerald
BG_NIGHT = (15, 20, 25)       # #0F1419
BG_DEEP = (11, 15, 20)        # #0B0F14
PANEL_SLATE = (24, 32, 40)    # #182028
BORDER_SLATE = (42, 57, 71)   # #2A3947
ACCENT = (52, 211, 153)       # #34D399
ACCENT_SOFT = (167, 243, 208) # #A7F3D0
ACCENT_DEEP = (16, 120, 92)   # #10785C
TEXT_PRIMARY = (241, 245, 249)# #F1F5F9
TEXT_MUTED = (148, 163, 184)  # #94A3B8

RESOLUTIONS = [
    (1920, 1080),
    (2560, 1440),
    (3840, 2160),
    (3440, 1440),
    (5120, 1440),
]


def load_font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    candidates = (
        [
            r"C:\Windows\Fonts\segoeuib.ttf",
            r"C:\Windows\Fonts\SegoeUI-Bold.ttf",
            r"C:\Windows\Fonts\arialbd.ttf",
        ]
        if bold
        else [
            r"C:\Windows\Fonts\seguisb.ttf",
            r"C:\Windows\Fonts\segoeui.ttf",
            r"C:\Windows\Fonts\arial.ttf",
        ]
    )
    for path in candidates:
        if os.path.exists(path):
            return ImageFont.truetype(path, size=size)
    return ImageFont.load_default()


def make_studio_background(width: int, height: int, seed: int = 42) -> Image.Image:
    """Create a smooth dark slate backdrop with a subtle emerald glow wave and anti-banding dither."""
    x = np.linspace(-1.0, 1.0, width, dtype=np.float32)
    y = np.linspace(-1.0, 1.0, height, dtype=np.float32)
    aspect = width / max(height, 1)
    xx, yy = np.meshgrid(x * aspect, y)

    # Smooth vertical-radial base gradient
    rad = np.sqrt((xx * 0.65) ** 2 + ((yy + 0.12) * 1.15) ** 2)
    base_t = np.clip(rad / 1.85, 0.0, 1.0)

    r = BG_NIGHT[0] * (1.0 - base_t) + BG_DEEP[0] * base_t
    g = BG_NIGHT[1] * (1.0 - base_t) + BG_DEEP[1] * base_t
    b = BG_NIGHT[2] * (1.0 - base_t) + BG_DEEP[2] * base_t

    # Soft central emerald ambient halo
    halo = np.exp(-(((xx) / (0.85 * max(1.0, aspect * 0.55))) ** 2 + ((yy + 0.08) / 0.72) ** 2))
    r += halo * 8.0
    g += halo * 28.0
    b += halo * 22.0

    # Flowing dual ribbon wave across the lower horizon
    wave_y1 = 0.24 + 0.13 * np.sin(xx * 1.45 - 0.35) + 0.05 * np.cos(xx * 2.3 + 0.4)
    dist1 = np.abs(yy - wave_y1)
    ribbon1 = np.exp(-((dist1 / 0.18) ** 2))
    crest1 = np.exp(-((dist1 / 0.014) ** 2))

    wave_y2 = 0.30 + 0.10 * np.sin(xx * 1.15 + 0.7) - 0.04 * np.sin(xx * 2.6)
    dist2 = np.abs(yy - wave_y2)
    ribbon2 = np.exp(-((dist2 / 0.13) ** 2))
    crest2 = np.exp(-((dist2 / 0.010) ** 2))

    r += ribbon1 * 7.0 + crest1 * 38.0 + ribbon2 * 4.0 + crest2 * 20.0
    g += ribbon1 * 36.0 + crest1 * 125.0 + ribbon2 * 20.0 + crest2 * 85.0
    b += ribbon1 * 28.0 + crest1 * 88.0 + ribbon2 * 18.0 + crest2 * 64.0

    # Subtle diagonal geometric facets on outer wings
    img = np.stack([r, g, b], axis=-1)
    rng = np.random.default_rng(seed)
    dither = rng.uniform(-0.65, 0.65, size=(height, width, 1)).astype(np.float32)
    img = np.clip(img + dither, 0, 255).astype(np.uint8)
    base_img = Image.fromarray(img, mode="RGB").convert("RGBA")

    overlay = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    od = ImageDraw.Draw(overlay)

    # Minimal architectural low-poly facets
    h = float(height)
    w = float(width)
    facets = [
        ([(0, h * 0.68), (w * 0.22, h * 0.56), (w * 0.34, h), (0, h)], (22, 34, 42, 70)),
        ([(0, h * 0.80), (w * 0.16, h * 0.64), (w * 0.28, h * 0.86), (0, h)], (52, 211, 153, 18)),
        ([(w, h * 0.62), (w * 0.78, h * 0.52), (w * 0.68, h), (w, h)], (22, 34, 42, 65)),
        ([(w, h * 0.76), (w * 0.84, h * 0.60), (w * 0.72, h * 0.88), (w, h)], (52, 211, 153, 16)),
        ([(w * 0.12, 0), (w * 0.30, h * 0.14), (w * 0.0, h * 0.26), (0, 0)], (18, 28, 36, 48)),
        ([(w * 0.88, 0), (w * 0.72, h * 0.16), (w, h * 0.24), (w, 0)], (18, 28, 36, 48)),
    ]
    for pts, color in facets:
        od.polygon(pts, fill=color)

    # Crisp fine horizon lines
    line_pts_1 = []
    line_pts_2 = []
    steps = max(160, width // 12)
    for i in range(steps + 1):
        u = -1.0 + 2.0 * (i / steps)
        ux = u * aspect
        wy1 = 0.24 + 0.13 * math.sin(ux * 1.45 - 0.35) + 0.05 * math.cos(ux * 2.3 + 0.4)
        wy2 = 0.30 + 0.10 * math.sin(ux * 1.15 + 0.7) - 0.04 * math.sin(ux * 2.6)
        px = (u + 1.0) * 0.5 * w
        line_pts_1.append((px, (wy1 + 1.0) * 0.5 * h))
        line_pts_2.append((px, (wy2 + 1.0) * 0.5 * h))

    lw = max(1, int(round(height / 720)))
    od.line(line_pts_1, fill=(167, 243, 208, 70), width=lw)
    od.line(line_pts_2, fill=(52, 211, 153, 45), width=lw)

    return Image.alpha_composite(base_img, overlay)


def draw_emblem(size: int) -> Image.Image:
    """Draw a sharp supersampled minimal hexagonal emerald shield/feather emblem."""
    ss = 4
    s = size * ss
    canvas = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(canvas)
    cx, cy = s / 2.0, s / 2.0

    # Outer hexagon
    r_outer = s * 0.42
    hex_outer = [
        (cx + r_outer * math.cos(math.radians(a)), cy + r_outer * math.sin(math.radians(a)))
        for a in range(-90, 270, 60)
    ]
    d.polygon(hex_outer, fill=(20, 29, 36, 235), outline=(52, 211, 153, 255))
    stroke = max(2, int(round(s * 0.022)))
    d.line(hex_outer + [hex_outer[0]], fill=(52, 211, 153, 255), width=stroke, joint="curve")

    # Inner faceted core
    r_inner = s * 0.31
    hex_inner = [
        (cx + r_inner * math.cos(math.radians(a)), cy + r_inner * math.sin(math.radians(a)))
        for a in range(-90, 270, 60)
    ]
    d.polygon(hex_inner, fill=(14, 21, 27, 255))

    # Minimal angular "G" / lightweight wing geometry inside hexagon
    wing_top = [
        (cx - s * 0.19, cy + s * 0.02),
        (cx + s * 0.03, cy - s * 0.19),
        (cx + s * 0.19, cy - s * 0.10),
        (cx - s * 0.02, cy + s * 0.07),
    ]
    wing_bot = [
        (cx - s * 0.11, cy + s * 0.13),
        (cx + s * 0.16, cy - s * 0.02),
        (cx + s * 0.11, cy + s * 0.16),
        (cx - s * 0.02, cy + s * 0.21),
    ]
    d.polygon(wing_top, fill=(52, 211, 153, 255))
    d.polygon(wing_bot, fill=(167, 243, 208, 235))

    # Small crisp core diamond accent
    dm = s * 0.048
    diamond = [(cx, cy - dm), (cx + dm, cy), (cx, cy + dm), (cx - dm, cy)]
    d.polygon(diamond, fill=(15, 20, 25, 255))

    return canvas.resize((size, size), Image.Resampling.LANCZOS)


def draw_spaced_text(
    draw: ImageDraw.ImageDraw,
    text: str,
    font: ImageFont.FreeTypeFont,
    center_x: float,
    y: float,
    fill: tuple[int, int, int, int],
    spacing: float,
) -> None:
    widths = []
    for ch in text:
        bbox = draw.textbbox((0, 0), ch, font=font)
        widths.append(bbox[2] - bbox[0])
    total = sum(widths) + spacing * max(0, len(text) - 1)
    x = center_x - total / 2.0
    for ch, cw in zip(text, widths):
        draw.text((x, y), ch, font=font, fill=fill)
        x += cw + spacing


def compose_wallpaper(width: int, height: int, with_brand: bool) -> Image.Image:
    base = make_studio_background(width, height, seed=42 if with_brand else 84)
    if not with_brand:
        return base.convert("RGB")

    # Scale typography strictly from height so 16:9, 21:9, and 32:9 keep identical crisp proportions
    emblem_size = int(round(height * 0.21))
    emblem = draw_emblem(emblem_size)

    # Soft glow behind emblem
    glow_pad = emblem_size
    glow_layer = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow_layer)
    cx = width // 2
    emblem_cy = int(round(height * 0.39))
    r_glow = int(round(emblem_size * 0.62))
    gd.ellipse(
        [cx - r_glow, emblem_cy - r_glow, cx + r_glow, emblem_cy + r_glow],
        fill=(52, 211, 153, 55),
    )
    glow_layer = glow_layer.filter(ImageFilter.GaussianBlur(radius=max(12, glow_pad // 5)))
    base = Image.alpha_composite(base, glow_layer)

    base.alpha_composite(emblem, dest=(cx - emblem_size // 2, emblem_cy - emblem_size // 2))

    # Crisp typography: "Gul" (white) + "OS" (emerald) and spaced "LITE"
    text_layer = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    td = ImageDraw.Draw(text_layer)

    title_size = int(round(height * 0.088))
    sub_size = int(round(height * 0.025))
    title_font = load_font(title_size, bold=True)
    sub_font = load_font(sub_size, bold=False)

    part_a = "Gul"
    part_b = "OS"
    ba = td.textbbox((0, 0), part_a, font=title_font)
    bb = td.textbbox((0, 0), part_b, font=title_font)
    wa = ba[2] - ba[0]
    wb = bb[2] - bb[0]
    total_w = wa + wb
    title_y = int(round(height * 0.535))
    tx = cx - total_w / 2.0

    # Subtle crisp drop shadow for contrast on light wave crests
    shadow_off = max(2, int(round(height / 360)))
    td.text((tx + shadow_off, title_y + shadow_off), part_a, font=title_font, fill=(0, 0, 0, 120))
    td.text((tx + wa + shadow_off, title_y + shadow_off), part_b, font=title_font, fill=(0, 0, 0, 120))
    td.text((tx, title_y), part_a, font=title_font, fill=TEXT_PRIMARY + (255,))
    td.text((tx + wa, title_y), part_b, font=title_font, fill=ACCENT + (255,))

    # Accent hairline divider
    div_y = title_y + int(round(title_size * 1.18))
    div_half = int(round(height * 0.115))
    div_h = max(2, int(round(height / 540)))
    td.rectangle([cx - div_half, div_y, cx + div_half, div_y + div_h], fill=ACCENT + (180,))

    # Spaced "LITE  •  WIN 10 / 11" subtitle
    sub_y = div_y + int(round(height * 0.022))
    draw_spaced_text(
        td,
        "LITE",
        sub_font,
        center_x=cx,
        y=sub_y,
        fill=ACCENT_SOFT + (240,),
        spacing=height * 0.015,
    )

    return Image.alpha_composite(base, text_layer).convert("RGB")


def generate_icon() -> None:
    size = 512
    # Rounded square slate card with subtle emerald border & crisp emblem
    bg = make_studio_background(size, size, seed=7).convert("RGBA")
    mask = Image.new("L", (size, size), 0)
    md = ImageDraw.Draw(mask)
    md.rounded_rectangle([8, 8, size - 9, size - 9], radius=96, fill=255)

    icon = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    icon.paste(bg, (0, 0), mask)

    border_layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    bd = ImageDraw.Draw(border_layer)
    bd.rounded_rectangle([10, 10, size - 11, size - 11], radius=94, outline=(52, 211, 153, 180), width=6)
    icon = Image.alpha_composite(icon, border_layer)

    emblem = draw_emblem(332)
    icon.alpha_composite(emblem, dest=((size - 332) // 2, (size - 332) // 2))

    BRAND_DIR.mkdir(parents=True, exist_ok=True)
    SRC_DIR.mkdir(parents=True, exist_ok=True)
    ASSETS_DIR.mkdir(parents=True, exist_ok=True)

    icon.save(BRAND_DIR / "icon.png", format="PNG", optimize=True)
    icon.save(SRC_DIR / "playbook.png", format="PNG", optimize=True)
    icon.save(
        ASSETS_DIR / "icon.ico",
        format="ICO",
        sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)],
    )
    print(f"[OK] Icons written: icon.png, playbook.png, icon.ico")


def main() -> None:
    WP_OUT_DIR.mkdir(parents=True, exist_ok=True)
    ASSETS_DIR.mkdir(parents=True, exist_ok=True)

    generate_icon()

    for w, h in RESOLUTIONS:
        tag = f"{w}x{h}"
        for kind, branded in [("wallpaper", True), ("lockscreen", False)]:
            img = compose_wallpaper(w, h, with_brand=branded)
            png_path = WP_OUT_DIR / f"{kind}-{tag}.png"
            img.save(png_path, format="PNG", compress_level=6)
            if (w, h) == (1920, 1080):
                img.save(ASSETS_DIR / f"{kind}.png", format="PNG", compress_level=6)
            else:
                jpg_path = ASSETS_DIR / f"{kind}-{tag}.jpg"
                img.save(jpg_path, format="JPEG", quality=98, subsampling=0, optimize=True)
            print(f"[OK] {kind}-{tag}")


if __name__ == "__main__":
    main()
