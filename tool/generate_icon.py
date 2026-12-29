"""Generira neon ikonu aplikacije (assets/icon/icon.png i icon_foreground.png).

Pokretanje: python tool/generate_icon.py
"""

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "assets" / "icon"
S = 2048  # crtamo u dvostrukoj rezoluciji pa smanjimo na 1024

CYAN = (34, 211, 238, 255)
PINK = (244, 114, 182, 255)
VIOLET = (167, 139, 250, 255)
AMBER = (251, 191, 36, 255)
GREEN = (74, 222, 128, 255)
WHITE = (255, 255, 255, 255)


def px(size: int) -> int:
    return int(round(size * S / 2048))


def scene(scale: float, foreground: bool) -> Image.Image:
    cx = cy = S / 2

    def T(x: float, y: float) -> tuple[float, float]:
        return (cx + (x - cx) * scale, cy + (y - cy) * scale)

    def TP(points):
        return [T(x, y) for x, y in points]

    # --- Pozadina: tamni gradijent + nježni neon sjaj -------------------------
    bg = Image.new("RGBA", (S, S), (5, 7, 15, 255))
    grad = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    gd = ImageDraw.Draw(grad)
    for y in range(S):
        t = y / (S - 1)
        r = int(10 + (5 - 10) * t)
        g = int(16 + (7 - 16) * t)
        b = int(38 + (15 - 38) * t)
        gd.line([(0, y), (S, y)], fill=(r, g, b, 255))
    bg.alpha_composite(grad)

    halo = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    hd = ImageDraw.Draw(halo)
    hd.ellipse(px_rect(360, 520, 1500, 1460), fill=(34, 211, 238, 42))
    hd.ellipse(px_rect(1080, 1120, 2000, 1900), fill=(34, 197, 94, 30))
    bg.alpha_composite(halo.filter(ImageFilter.GaussianBlur(px(140))))

    # --- Zvijezde -------------------------------------------------------------
    rng = random.Random(1981)
    stars = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    sd = ImageDraw.Draw(stars)
    for _ in range(90):
        x = rng.uniform(0, S)
        y = rng.uniform(0, S * 0.72)
        r = rng.uniform(2, 6)
        alpha = int(rng.uniform(80, 220))
        color = (34, 211, 238, alpha) if rng.random() < 0.3 else (255, 255, 255, alpha)
        sd.ellipse([x - r, y - r, x + r, y + r], fill=color)
    bg.alpha_composite(stars)

    # --- Teren ----------------------------------------------------------------
    def ground_y(x: float) -> float:
        return (
            1560
            + 70 * math.sin(x * 0.0021 + 0.6)
            + 28 * math.sin(x * 0.0057 + 1.9)
            + 10 * math.sin(x * 0.013)
        )

    terrain_pts = [(-260 + i * 14, ground_y(-260 + i * 14)) for i in range(0, 185)]

    terrain_fill = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    td = ImageDraw.Draw(terrain_fill)
    poly = TP(terrain_pts) + [T(S + 400, S + 600), T(-400, S + 600)]
    td.polygon(poly, fill=(8, 26, 22, 255))
    bg.alpha_composite(terrain_fill)

    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    dl = ImageDraw.Draw(glow)

    def stroke(points, color, width):
        pts = TP(points)
        dl.line(pts, fill=color, width=px(width), joint="curve")
        r = px(width) / 2
        for x, y in (pts[0], pts[-1]):
            dl.ellipse([x - r, y - r, x + r, y + r], fill=color)

    # --- Raketa na terenu (desno) ---------------------------------------------
    rx = 1600.0
    ry = ground_y(rx)

    def R(x: float, y: float) -> tuple[float, float]:
        return T(rx + x, ry + y)

    rocket_body = [(-44, -6), (-44, -250), (0, -390), (44, -250), (44, -6)]
    rocket_fins = [(-44, -150), (-104, -6), (-44, -6)]
    rocket_fins_r = [(44, -150), (104, -6), (44, -6)]
    dl.polygon([R(*p) for p in rocket_body], fill=(167, 139, 250, 210))
    dl.polygon([R(*p) for p in rocket_fins], fill=VIOLET)
    dl.polygon([R(*p) for p in rocket_fins_r], fill=VIOLET)
    # plamen motora
    dl.polygon([R(-26, -6), R(0, 120), R(26, -6)], fill=(251, 191, 36, 170))

    # --- NLO tanjur (gore lijevo) ---------------------------------------------
    sx, sy = 560.0, 560.0

    def U(x: float, y: float) -> tuple[float, float]:
        return T(sx + x, sy + y)

    dl.ellipse([*U(-150, -42), *U(150, 42)], fill=(244, 114, 182, 200))
    dl.pieslice([*U(-68, -92), *U(68, 44)], 180, 360, fill=(244, 114, 182, 170))

    # --- Brod ------------------------------------------------------------------
    ship_cx, ship_cy = 1000.0, 900.0

    def P(x: float, y: float) -> tuple[float, float]:
        return T(ship_cx + x * 21, ship_cy + y * 21)

    ship = [
        (30, 0), (14, -6), (-2, -7), (-13, -16), (-20, -8),
        (-28, -7), (-23, 0), (-28, 7), (-18, 6), (-8, 11), (8, 8), (16, 4),
    ]
    dl.polygon([P(*p) for p in ship], fill=CYAN)
    # veliki sjaj oko broda
    dl.polygon([P(*p) for p in ship], fill=(34, 211, 238, 255))

    # --- Sjaj (blur) -----------------------------------------------------------
    blurred = glow.filter(ImageFilter.GaussianBlur(px(26)))
    bg.alpha_composite(blurred)
    bg.alpha_composite(blurred)

    # --- Oštri oblici ----------------------------------------------------------
    sharp = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    sdw = ImageDraw.Draw(sharp)

    # Teren: ispun i neon rub
    sdw.polygon(poly, fill=(6, 14, 24, 255))
    line = TP(terrain_pts)
    sdw.line(line, fill=GREEN, width=px(16), joint="curve")
    sdw.line(line, fill=(220, 255, 235, 255), width=px(5), joint="curve")

    # Raketa
    sdw.polygon([R(*p) for p in rocket_body], fill=(76, 29, 149, 255))
    sdw.polygon([R(*p) for p in rocket_fins], fill=VIOLET)
    sdw.polygon([R(*p) for p in rocket_fins_r], fill=VIOLET)
    sdw.line([R(*p) for p in rocket_body + [rocket_body[0]]], fill=WHITE, width=px(7), joint="curve")
    sdw.line([R(*p) for p in rocket_fins + [rocket_fins[0]]], fill=WHITE, width=px(4), joint="curve")
    sdw.line([R(*p) for p in rocket_fins_r + [rocket_fins_r[0]]], fill=WHITE, width=px(4), joint="curve")
    sxr, syr = R(0, -262)
    rr = 21 * S / 2048 * scale + 6 * scale
    sdw.ellipse([sxr - rr * 1.5, syr - rr * 1.5, sxr + rr * 1.5, syr + rr * 1.5], fill=(226, 232, 240, 255), outline=VIOLET, width=px(6))
    sdw.polygon([R(-26, -6), R(0, 120), R(26, -6)], fill=AMBER)
    sdw.polygon([R(-12, -6), R(0, 66), R(12, -6)], fill=(255, 250, 220, 255))

    # NLO
    sdw.ellipse([*U(-150, -42), *U(150, 42)], fill=(190, 24, 93, 255), outline=WHITE, width=px(7))
    sdw.pieslice([*U(-68, -92), *U(68, 44)], 180, 360, fill=(249, 168, 212, 255), outline=WHITE, width=px(7))
    for lx in (-84, 0, 84):
        ly = 8
        lr = 11
        ux, uy = U(lx, ly)
        sdw.ellipse([ux - lr, uy - lr, ux + lr, uy + lr], fill=AMBER)

    # Plamen broda (iza tijela)
    flame_outer = [(-27, -6), (-52, 0), (-27, 6)]
    flame_mid = [(-27, -4), (-44, 0), (-27, 4)]
    flame_inner = [(-27, -2.4), (-38, 0), (-27, 2.4)]
    sdw.polygon([P(*p) for p in flame_outer], fill=AMBER)
    sdw.polygon([P(*p) for p in flame_mid], fill=(253, 230, 138, 255))
    sdw.polygon([P(*p) for p in flame_inner], fill=WHITE)

    # Tijelo broda s gradijentom (gornji svjetliji, donji tamniji sloj)
    sdw.polygon([P(*p) for p in ship], fill=(8, 145, 178, 255))
    upper = [(30, 0), (14, -6), (-2, -7), (-13, -16), (-20, -8), (-28, -7), (-23, 0), (-6, -1), (12, -3)]
    sdw.polygon([P(*p) for p in upper], fill=CYAN)
    top_gloss = [(24, -1), (12, -5), (-2, -6), (-12, -13), (-16, -8), (-6, -4), (10, -4)]
    sdw.polygon([P(*p) for p in top_gloss], fill=(165, 243, 252, 255))
    sdw.line([P(*p) for p in ship + [ship[0]]], fill=WHITE, width=px(8), joint="curve")

    # Kokpit
    cockpit = [(16, -3), (8, -8), (0, -4), (8, 0)]
    sdw.polygon([P(*p) for p in cockpit], fill=WHITE)
    # Crvena oznaka na repu
    sdw.line([P(-13, -13), P(-19, -8)], fill=PINK, width=px(9))

    bg.alpha_composite(sharp)
    return bg.resize((1024, 1024), Image.LANCZOS)


def px_rect(x0, y0, x1, y1):
    return [px(x0), px(y0), px(x1), px(y1)]


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    icon = scene(1.0, False).convert("RGB")
    icon.save(OUT / "icon.png", optimize=True)
    fg = scene(0.68, True).convert("RGB")
    fg.save(OUT / "icon_foreground.png", optimize=True)
    print("icon.png i icon_foreground.png generirani u", OUT)


if __name__ == "__main__":
    main()
