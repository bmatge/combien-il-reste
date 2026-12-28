#!/usr/bin/env python3
"""Bannières App Store (en-tête de page produit, résultats de recherche) : logo, nom, sous-titre et fiche d'un prénom.

Usage : python3 make_header.py   (nécessite Pillow ; écrit les PNG à côté du script)
L'écran vient de ../screenshots/iphone-6.9/01-fiche.png : relancer le script après de nouvelles captures.
"""
from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

NOIR = (0x1A, 0x1A, 0x2E)
CREME = (0xFA, 0xF9, 0xF6)
AMBRE = (0xF5, 0x9E, 0x0B)
GRIS = (0xA6, 0xAB, 0xB8)
FONT = "/System/Library/Fonts/SFNS.ttf"
TITRE, POINT, SOUS_TITRE = ("Combien il", "en reste"), " ?", "Le destin des prénoms en France"
ECRAN = Path(__file__).resolve().parent.parent / "screenshots/iphone-6.9/01-fiche.png"
# Taille de l'image : zone centrale où tout doit tenir. Apple ne garantit que celle-ci (3840 × 1646 et 3840 × 2560) ;
# les deux autres formats en reprennent les proportions.
SIZES = {
    (5244, 2950): (2961, 1187),
    (3840, 1646): (1646, 661),
    (3840, 2560): (2168, 1030),
    (1920, 1280): (1084, 515),
}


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


def rounded(size: tuple[int, int], radius: int) -> Image.Image:
    big = Image.new("L", (size[0] * 2, size[1] * 2), 0)
    ImageDraw.Draw(big).rounded_rectangle((0, 0, size[0] * 2 - 1, size[1] * 2 - 1), radius * 2, fill=255)
    return big.resize(size, Image.LANCZOS)


def phone(width: int) -> Image.Image:
    """La fiche d'un prénom dans un téléphone dessiné, sans marque ni détail."""
    edge = round(width * 0.028)
    inner = width - 2 * edge
    screen = Image.open(ECRAN).convert("RGB")
    screen = screen.resize((inner, round(inner * screen.height / screen.width)), Image.LANCZOS)
    w, h, top = inner * 0.29, inner * 0.084, inner * 0.032
    ImageDraw.Draw(screen).rounded_rectangle(((inner - w) / 2, top, (inner + w) / 2, top + h), h / 2, fill=(0, 0, 0))
    body = Image.new("RGBA", (width, screen.height + 2 * edge), (22, 24, 28, 255))
    ring = max(2, round(width * 0.006))
    ImageDraw.Draw(body).rounded_rectangle(
        (ring // 2, ring // 2, body.width - ring // 2 - 1, body.height - ring // 2 - 1),
        round(width * 0.165), outline=(116, 122, 128, 255), width=ring)
    body.paste(screen, (edge, edge), rounded(screen.size, round(width * 0.14)))
    body.putalpha(rounded(body.size, round(width * 0.165)))
    return body


def render(size: tuple[int, int], safe: tuple[int, int]) -> Image.Image:
    (width, height), (safe_w, safe_h) = size, safe
    img = Image.new("RGB", size, NOIR)
    left, top = (width - safe_w) // 2, (height - safe_h) // 2

    # Le téléphone part du haut de la zone et dépasse vers le bas : le prénom et son chiffre restent dedans.
    item = phone(round(safe_h * 0.93))
    x = left + safe_w - item.width
    halo = Image.new("L", size, 0)
    halo.paste(item.getchannel("A").point(lambda v: v // 2), (x, top + round(safe_h * 0.03)))
    img.paste((0, 0, 0), (0, 0), halo.filter(ImageFilter.GaussianBlur(safe_h * 0.04)))
    img.paste(item, (x, top), item)

    d = ImageDraw.Draw(img)
    room = safe_w - item.width - round(safe_w * 0.05)
    title_size = round(safe_h * 0.3)
    while True:
        ft, fs = font(title_size, "Black"), font(round(title_size * 0.4), "Medium")
        widest = max(d.textlength(TITRE[0], font=ft), d.textlength(TITRE[1] + POINT, font=ft), d.textlength(SOUS_TITRE, font=fs))
        logo = round(title_size * 1.4)
        leading = round(title_size * 1.08)
        block_h = logo + round(title_size * 0.35) + 2 * leading + round(title_size * 0.25) + fs.size
        if widest <= room and block_h <= safe_h:
            break
        title_size -= 2
    y = round((height - block_h) / 2)
    # Le tracé du crâne commence à 3/24 du bord : on l'aligne sur le texte.
    img.paste(Image.new("RGB", (logo, logo), CREME), (left - round(logo * 2.1 / 24), y), skull(logo))
    y += logo + round(title_size * 0.35)
    d.text((left, y), TITRE[0], font=ft, fill=CREME, anchor="lt")
    y += leading
    d.text((left, y), TITRE[1], font=ft, fill=CREME, anchor="lt")
    d.text((left + d.textlength(TITRE[1], font=ft), y), POINT, font=ft, fill=AMBRE, anchor="lt")
    y += leading + round(title_size * 0.25)
    d.text((left, y), SOUS_TITRE, font=fs, fill=GRIS, anchor="lt")
    return img


def apercu() -> Image.Image:
    """Aperçu des liens partagés (1200 × 630) : logo, nom et sous-titre, centrés."""
    img = Image.new("RGB", (1200, 630), NOIR)
    d = ImageDraw.Draw(img)
    ft, fs = font(96, "Black"), font(42, "Medium")
    titre = " ".join(TITRE)
    x = (1200 - d.textlength(titre + POINT, font=ft)) / 2
    img.paste(Image.new("RGB", (190, 190), CREME), (505, 75), skull(190))
    d.text((x, 310), titre, font=ft, fill=CREME, anchor="lt")
    d.text((x + d.textlength(titre, font=ft), 310), POINT, font=ft, fill=AMBRE, anchor="lt")
    d.text((600, 475), SOUS_TITRE, font=fs, fill=GRIS, anchor="mt")
    return img


if __name__ == "__main__":
    out = Path(__file__).resolve().parent
    apercu().save(out.parents[2] / "public" / "apercu.png", optimize=True)
    for (w, h), zone in SIZES.items():
        path = out / f"header-{w}x{h}.png"
        render((w, h), zone).save(path, optimize=True)
        print(path.name)
