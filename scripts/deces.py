"""Lecture d'une ligne du fichier des personnes décédées (Insee, largeur fixe).

Seule implémentation : utilisée par `build_db.py` (années) et `build_veille.py` (mois).
"""

import unicodedata
from datetime import date
from typing import NamedTuple

ANNEE_MAX = date.today().year
# Le fichier des prénoms couvre la métropole et ces cinq départements d'outre-mer.
OUTRE_MER = ("971", "972", "973", "974", "976")
# Alger, Oran, Constantine et Sud : départements français jusqu'en 1962, dont le code
# commence comme ceux de l'Essonne ou des Hauts-de-Seine.
ALGERIE = ("91352", "92352", "93352", "94352")


class Deces(NamedTuple):
    prenom: str
    sexe: str
    annee_naissance: int
    annee_deces: int
    lieu_naissance: str
    # Identifiant de l'acte, tel que dans le fichier des oppositions : date, lieu, numéro
    acte: tuple[str, str, str]


def normalize_prenom(s):
    """Remove accents and normalize: GÉRARD -> GERARD, preserving hyphens."""
    if not isinstance(s, str):
        return s
    nfkd = unicodedata.normalize("NFD", s)
    return "".join(c for c in nfkd if unicodedata.category(c) != "Mn").upper().strip()


def lire_deces(line: str) -> Deces | None:
    """Décode une ligne, ou None si elle est inexploitable.

    Seul le premier prénom compte, tel qu'il est écrit : c'est la règle de l'Insee
    pour les naissances. « JEAN PIERRE » est un Jean, « JEAN-PIERRE » un Jean-Pierre.
    Recoller les deux premiers prénoms surcompte les décès des composés (#9).
    """
    if len(line) < 162:
        return None

    # NOM*PRENOMS/ (positions 1-80)
    _, sep, prenoms = line[0:80].partition("*")
    tokens = prenoms.split("/")[0].split()
    if not sep or not tokens:
        return None
    prenom = normalize_prenom(tokens[0])
    # L'Insee diffuse aussi des prénoms à apostrophe (ABD'ALLAH)
    if not all(p.isalpha() for p in prenom.replace("'", "").split("-")):
        return None

    # Années de naissance (positions 82-85) et de décès (positions 155-158)
    nais, deces = line[81:85], line[154:158]
    if not (nais.isdigit() and deces.isdigit()):
        return None
    annee_nais, annee_deces = int(nais), int(deces)
    if not (1800 < annee_nais <= ANNEE_MAX and 1970 <= annee_deces <= ANNEE_MAX):
        return None
    acte = (line[154:162], line[162:167].strip(), line[167:176].strip())
    return Deces(prenom, line[80], annee_nais, annee_deces, line[89:94].strip(), acte)


def ne_en_france(code: str) -> bool:
    """Vrai si le lieu de naissance est dans le champ du fichier des prénoms.

    99 = étranger. 975, 977, 978 et 98x = collectivités d'outre-mer et anciennes
    colonies (« EX-TONKIN », « ANCIEN SENEGAL »), absentes du fichier des prénoms.
    L'Algérie d'avant 1962 est codée à part, comme des départements.
    """
    if not code or code.startswith("99") or code in ALGERIE:
        return False
    if code.startswith(("97", "98")):
        return code.startswith(OUTRE_MER)
    return True


def extract_deces(line: str) -> tuple[str, int, int] | None:
    """(prenom, annee_naissance, annee_deces) d'une ligne, ou None."""
    d = lire_deces(line)
    return (d.prenom, d.annee_naissance, d.annee_deces) if d else None
