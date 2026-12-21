#!/usr/bin/env python3
"""Bannières App Store (en-tête de page produit, résultats de recherche) : logo, nom et sous-titre sur le fond de l'icône.

Usage : python3 make_header.py   (nécessite Pillow ; écrit les PNG à côté du script)
"""
from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

NOIR = (0x1A, 0x1A, 0x2E)
CREME = (0xFA, 0xF9, 0xF6)
AMBRE = (0xF5, 0x9E, 0x0B)
GRIS = (0xA6, 0xAB, 0xB8)
FONT = "/System/Library/Fonts/SFNS.ttf"
TITRE, POINT, SOUS_TITRE = "Combien il en reste", " ?", "Le destin des prénoms français"
# En-tête de page produit (deux formats), puis visuel des résultats de recherche (deux définitions).
SIZES = [(5244, 2950), (3840, 1646), (3840, 2560), (1920, 1280)]


def font(size: int, weight: str) -> ImageFont.FreeTypeFont:
    f = ImageFont.truetype(FONT, size)
    f.set_variation_by_name(weight)
    return f


def arc(cx: float, cy: float, r: float, a0: float, a1: float) -> list[tuple[float, float]]:
    steps = max(8, int(abs(a1 - a0) * 2))
    return [
        (cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / steps)),
         cy + r * math.sin(math.radians(a0 + (a1 - a0) * i / steps)))
        for i in range(steps + 1)
    ]


def skull(size: int) -> Image.Image:
    """Tracé Lucide « skull » (grille 24×24), identique à SkullShape de l'app."""
    k = 2  # suréchantillonnage
    s = size * k / 24
    img = Image.new("L", (size * k, size * k), 0)
    d = ImageDraw.Draw(img)
    w = 1.75 * s  # épaisseur du trait, comme sur l'icône de l'app

    def stroke(points: list[tuple[float, float]]) -> None:
        """Trait à bouts ronds : un disque posé tous les quarts d'épaisseur."""
        pts = [(x * s, y * s) for x, y in points]
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            n = max(1, int(math.hypot(x1 - x0, y1 - y0) / (w / 4)))
            for i in range(n + 1):
                x, y = x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n
                d.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=255)

    crane = arc(16, 18, 2, 90, -38.7) + arc(12, 11, 8, 45.96, -225.96) + arc(8, 18, 2, 218.7, 90)
    stroke(crane)
    stroke([(8, 20), (8, 22), (16, 22), (16, 20)])
    stroke([(12.5, 17), (12, 16), (11.5, 17), (12.5, 17)])
    r = 1 + 1.75 / 2
    for cx in (9, 15):
        d.ellipse(((cx - r) * s, (12 - r) * s, (cx + r) * s, (12 + r) * s), fill=255)
    return img.resize((size, size), Image.LANCZOS)


def render(width: int, height: int) -> Image.Image:
    img = Image.new("RGB", (width, height), NOIR)
    d = ImageDraw.Draw(img)
    title_size = round(height * 0.118)
    while True:
        ft, fs = font(title_size, "Black"), font(round(title_size * 0.42), "Medium")
        logo = round(title_size * 2.5)
        gap = round(title_size * 0.75)
        text_w = max(d.textlength(TITRE + POINT, font=ft), d.textlength(SOUS_TITRE, font=fs))
        if logo + gap + text_w <= width * 0.72:
            break
        title_size -= 4
    x = round((width - (logo + gap + text_w)) / 2)
    cy = height / 2
    img.paste(Image.new("RGB", (logo, logo), CREME), (x, round(cy - logo / 2)), skull(logo))
    tx = x + logo + gap
    line_gap = round(title_size * 0.38)
    block_h = title_size + line_gap + fs.size
    ty = cy - block_h / 2
    d.text((tx, ty), TITRE, font=ft, fill=CREME, anchor="lt")
    d.text((tx + d.textlength(TITRE, font=ft), ty), POINT, font=ft, fill=AMBRE, anchor="lt")
    d.text((tx, ty + title_size + line_gap), SOUS_TITRE, font=fs, fill=GRIS, anchor="lt")
    return img


if __name__ == "__main__":
    out = Path(__file__).resolve().parent
    for w, h in SIZES:
        path = out / f"header-{w}x{h}.png"
        render(w, h).save(path, optimize=True)
        print(path.name)
