"""Régionalité des prénoms, d'après les naissances par département (Insee).

Taux : part des porteurs à déplacer pour que le prénom soit réparti comme l'ensemble
des naissances des mêmes années. 0 % : partout pareil. Le hasard crée à lui seul un
petit écart, d'autant plus grand que le prénom est rare : il est retiré.
"""

import csv
import io
import math
import zipfile
from collections import defaultdict
from pathlib import Path
from typing import NamedTuple

from deces import normalize_prenom

NAISSANCES_MIN = 1000
# Sous 3 naissances par an, un département n'est pas publié : avec trop de trous, le prénom
# paraît concentré dans les grands départements alors qu'il est partout
COUVERTURE_MIN = 0.9
# Département phare : assez de naissances pour ne pas être un accident
PHARE_MIN = 50
PHARE_PART_MIN = 0.02


class Region(NamedTuple):
    prenom: str
    taux: int
    departement: str
    rapport: float


def lire(fichier: Path) -> dict[str, dict[tuple[int, str], int]]:
    """prénom → (année, département) → naissances."""
    out: dict = defaultdict(lambda: defaultdict(int))
    with zipfile.ZipFile(fichier) as z, z.open(z.namelist()[0]) as brut:
        lignes = csv.reader(io.TextIOWrapper(brut, encoding="utf-8"), delimiter=";")
        next(lignes)
        for _, prenom, annee, dep, valeur, _ in lignes:
            if annee.isdigit() and valeur:
                out[normalize_prenom(prenom)][(int(annee), dep)] += int(valeur)
    return out


def calculer(naissances: dict, nationales: dict[str, int]) -> list[Region]:
    """`nationales` : total par prénom du fichier national, pour mesurer la couverture."""
    totaux: dict = defaultdict(int)
    par_an: dict = defaultdict(int)
    for cellules in naissances.values():
        for (annee, dep), n in cellules.items():
            totaux[(annee, dep)] += n
            par_an[annee] += n
    parts: dict = defaultdict(dict)
    for (annee, dep), n in totaux.items():
        parts[annee][dep] = n / par_an[annee]

    out = []
    for prenom, cellules in naissances.items():
        n = sum(cellules.values())
        if n < NAISSANCES_MIN or n < COUVERTURE_MIN * nationales.get(prenom, 0):
            continue
        observe: dict = defaultdict(int)
        annees: dict = defaultdict(int)
        for (annee, dep), v in cellules.items():
            observe[dep] += v
            annees[annee] += v
        attendu: dict = defaultdict(float)
        for annee, v in annees.items():
            for dep, part in parts[annee].items():
                attendu[dep] += v * part
        ecart = sum(abs(observe[d] - e) for d, e in attendu.items()) / 2 / n
        hasard = sum(math.sqrt(2 / math.pi * e) for e in attendu.values()) / 2 / n
        taux = max(0.0, (ecart - hasard) / (1 - hasard))
        phares = [(observe[d] / e, d) for d, e in attendu.items() if observe[d] >= max(PHARE_MIN, PHARE_PART_MIN * n)]
        if phares:
            rapport, dep = max(phares)
            out.append(Region(prenom, round(taux * 100), dep, round(rapport, 1)))
    return out
