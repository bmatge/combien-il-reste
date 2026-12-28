"""Graphie accentuée des prénoms affichés par l'app iOS : GERARD → Gérard.

    data/prenoms-AAAA-nat.csv  →  shared/graphies.json

La base est indexée sans accents. On retient la graphie la plus donnée selon l'Insee.
L'Insee accentue rarement la première lettre (« ETIENNE ») : quand sa graphie n'a aucun
accent, celle du calendrier des fêtes, saisie à la main, la remplace.
Seuls les prénoms à accent sont écrits. À relancer à chaque édition du fichier des prénoms.

Usage : python scripts/build_graphies.py
"""

import csv
import json
import re
from collections import Counter, defaultdict
from collections.abc import Iterable
from pathlib import Path

from deces import normalize_prenom

ROOT = Path(__file__).resolve().parent.parent
# Accentués dans le calendrier des fêtes, mais donnés sans accent neuf fois sur dix.
SANS_ACCENT = {"KEVIN", "ELENA", "EMY", "ESTEBAN"}
# Prénoms que l'état civil écrit le plus souvent sans accent, contre l'usage du français.
USAGE = """
Adélaïde Aïcha Aloïs Anaël Anaëlle Aurélia Bérangère Bérengère Cédric Célestin Célestine César Célian Chrystèle
Clélia Déborah Dorothée Edmée Églantine Éléa Éléonore Élie Éliette Éline Éloi Éloïse Élyane Émeric
Évariste Éveline Évelyne Félicia Géraldine Guylène Gwenaël Gwenaëlle Gwénola Ismaël Jésus Josèphe Josué Leïla
Léocadie Léonard Lorène Maëlle Maëlys Maëva Maïlys Maïté Mégane Méline Mélodie Moïse Naïma Naïs Napoléon
Nathanaël Noélie Noëlla Noémie Pénélope Philomène Régis Réjane Saïd Séphora Valère Yaël Zinédine
""".split()


def titre(prenom: str) -> str:
    """JEAN-FRANÇOIS → Jean-François, première lettre accentuée comprise."""
    return re.sub(r"(^|[-' ])(\w)", lambda m: m[1] + m[2].upper(), prenom.lower())


def graphies_du_calendrier(dossier: Path) -> dict[str, str]:
    textes = [(dossier / nom).read_text(encoding="utf-8") for nom in ("calendrier.txt", "alias.txt")]
    lignes = [li for t in textes for li in t.splitlines() if li.strip() and not li.startswith("#")]
    noms = re.findall(r"[^\W\d_]+(?:[-'][^\W\d_]+)*", "\n".join(lignes))
    return {normalize_prenom(n): titre(n) for n in noms if normalize_prenom(n) not in SANS_ACCENT | {n.upper()}}


def choisir(naissances: Iterable[tuple[str, int]], calendrier: dict[str, str]) -> dict[str, str]:
    """`naissances` : (graphie de l'Insee, nombre)."""
    totaux: dict[str, Counter[str]] = defaultdict(Counter)
    for prenom, nombre in naissances:
        totaux[normalize_prenom(prenom)][prenom] += nombre
    graphies = {}
    for cle, formes in sorted(totaux.items()):
        # À égalité, l'ordre alphabétique : le fichier produit reste le même d'une fois à l'autre.
        forme = min(formes, key=lambda f: (-formes[f], f))
        if forme == cle:
            forme = calendrier.get(cle) or "-".join(calendrier.get(p, p) for p in cle.split("-"))
        if normalize_prenom(forme) == cle and forme.upper() != cle:
            graphies[cle] = titre(forme)
    return graphies


def main() -> None:
    source = max((ROOT / "data").glob("prenoms-*-nat.csv"))
    with source.open(encoding="utf-8-sig", newline="") as f:
        naissances = [
            (r["prenom"], int(float(r["valeur"])))
            for r in csv.DictReader(f, delimiter=";")
            if r["periode"].isdigit() and r["prenom"] != "_PRENOMS_RARES_"
        ]
    usage = {normalize_prenom(p): p for p in USAGE}
    graphies = choisir(naissances, graphies_du_calendrier(ROOT / "shared" / "fetes") | usage)
    sortie = ROOT / "shared" / "graphies.json"
    sortie.write_text(json.dumps(graphies, ensure_ascii=False, indent=0) + "\n", encoding="utf-8")
    print(f"✓ {sortie.relative_to(ROOT)} : {len(graphies)} prénoms à accent, {sortie.stat().st_size // 1024} Ko")


if __name__ == "__main__":
    main()
