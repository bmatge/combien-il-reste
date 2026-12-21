"""Génère l'icône de l'app iOS (1024 px) : la tête de mort du logo, au trait.

Même tracé que `IconSkull` (web) et `SkullShape` (iOS), couleurs de shared/tokens.json.

Usage : python3 scripts/gen_app_icon.py   (nécessite Pillow)
"""
import json
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "ios/CombienIlReste/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
COLORS = json.loads((ROOT / "shared/tokens.json").read_text())["colors"]

SIZE = 1024
SS = 4  # suréchantillonnage pour l'anticrénelage
N = SIZE * SS
S = N * 0.66 / 24  # la grille 24×24 du tracé occupe 66 % de l'icône
OX, OY = N / 2 - 12 * S, N / 2 - 12.5 * S  # le tracé est centré sur (12, 12.5)
W = 2 * S  # épaisseur du trait

img = Image.new("RGB", (N, N), COLORS["noir"])
d = ImageDraw.Draw(img)
FG = COLORS["creme"]


def pt(x: float, y: float) -> tuple[float, float]:
    return (OX + x * S, OY + y * S)


def dot(x: float, y: float, r: float = 1) -> None:
    cx, cy = pt(x, y)
    d.ellipse([cx - r * S, cy - r * S, cx + r * S, cy + r * S], fill=FG)


def arc(cx: float, cy: float, r: float, start: float, end: float) -> None:
    x, y = pt(cx, cy)
    rr = r * S + W / 2  # Pillow épaissit vers l'intérieur
    d.arc([x - rr, y - rr, x + rr, y + rr], start, end, fill=FG, width=round(W))


def line(*points: tuple[float, float]) -> None:
    d.line([pt(*p) for p in points], fill=FG, width=round(W), joint="curve")
    for p in points:
        dot(*p)  # extrémités et angles arrondis


# Crâne : dôme et coins de mâchoire
arc(12, 11, 8, 134.04, 405.96)
arc(16, 18, 2, -38.7, 90)
arc(8, 18, 2, 90, 218.7)
for p in [(16, 20), (17.56, 16.75), (6.44, 16.75), (8, 20)]:
    dot(*p)
# Mâchoire
line((8, 20), (8, 22), (16, 22), (16, 20))
# Nez
line((12.5, 17), (12, 16), (11.5, 17), (12.5, 17))
# Yeux (cercle de rayon 1, trait de 2 : un disque de rayon 2)
dot(9, 12, 2)
dot(15, 12, 2)

img.resize((SIZE, SIZE), Image.LANCZOS).save(OUT)
print(f"✓ {OUT.relative_to(ROOT)}")
