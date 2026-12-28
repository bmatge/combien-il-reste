#!/usr/bin/env python3
"""« Tout savoir » : rues et entrepreneurs d'un prénom → data/annuaires.json.

    python3 scripts/build_annuaires.py adresses-france.csv.gz StockUniteLegale.parquet

Des totaux par prénom seulement. Les deux fichiers, trop lourds pour le dépôt, se téléchargent à la main :
- rues : Base Adresse Nationale, https://adresse.data.gouv.fr/data/ban/adresses/latest/csv/ (945 Mo)
- entrepreneurs individuels : stock Sirene des unités légales au format parquet, data.gouv.fr (722 Mo)
"""

import argparse
import datetime
import json
import re
import sqlite3
from collections import Counter, defaultdict
from pathlib import Path

import duckdb

from build_etymologies import normaliser

RACINE = Path(__file__).resolve().parent.parent
SORTIE = RACINE / "data" / "annuaires.json"
RUES_MIN = 3  # sous ce seuil, une erreur de lecture pèse trop
ENTREPRENEURS_MIN = 10
NAISSANCES_MIN = 300  # sous ce seuil, le premier mot est plutôt un nom de famille

# --- Rues -------------------------------------------------------------------

VOIES = set(
    "RUE CHEMIN IMPASSE ROUTE ALLEE ALLEES PLACE AVENUE BOULEVARD RUELLE PASSAGE SQUARE QUAI COURS COUR SENTIER "
    "SENTE ESPLANADE PROMENADE PONT VOIE MONTEE TRAVERSE VENELLE ROND-POINT PLACETTE MAIL PARVIS RESIDENCE "
    "LOTISSEMENT CITE STRADA HENT CLOS VILLA".split())
ARTICLES = {"DU", "DE", "D'", "L'", "LE", "LA"}
TITRES = set(
    "DOCTEUR DR GENERAL GAL MARECHAL MAL COLONEL COMMANDANT CAPITAINE LIEUTENANT SERGENT CAPORAL ADJUDANT SOLDAT "
    "AMIRAL PRESIDENT PDT PROFESSEUR PR ABBE PERE FRERE CHANOINE CURE CARDINAL MONSEIGNEUR MGR EVEQUE PASTEUR "
    "MAITRE ME MONSIEUR MADAME MADEMOISELLE COMTE DUC BARON MARQUIS PRINCE SENATEUR DEPUTE MAIRE INGENIEUR "
    "AVIATEUR RESISTANT INSTITUTEUR SOEUR ANCIEN".split())
SAINTS = {"SAINT", "SAINTE", "ST", "STE"}
PAS_UN_NOM = set(
    "D' LA LE LES L' ET EN AU AUX A DES SUR SOUS BIS TER PROLONGEE NORD SUD EST OUEST "
    # « Pierre Blanche », « Rose Trémière », « Martin Pêcheur », « France Libre »
    "BLANC BLANCHE BLANCHES BLEUE ROUGE NOIRE GRISE JAUNE VERTE LEVEE PLATE PERCEE TREMIERE PECHEUR LIBRE".split())
COMPOSABLES = {"JEAN", "MARIE", "ANNE", "ROSE"}  # « Jean Pierre X » : Jean-Pierre ; « Paul Jacques X » : Paul
# Mots plus souvent que prénoms dans une adresse : « Al » et « Tal » bretons, « Lou » occitan…
PAS_UN_PRENOM = {"AL", "TAL", "MANE", "LOU", "VAN", "SANTA", "COLLINE", "ELYSEE", "PRINCESSE"}
PETITS_MOTS = {"de", "du", "des", "la", "le", "les", "et", "d'", "l'"}


def mots(voie: str) -> list[str]:
    return re.sub(r"\b([DdLl])['’]\s*", r"\1' ", voie).split()


def personnes(voie: str, naissances: dict[str, int]) -> tuple[list[str], str]:
    """« Avenue du Docteur Paul Gachet » → ([PAUL], « Paul Gachet »). Liste vide si ce n'est pas une personne."""
    bruts = mots(voie)
    cles = [normaliser(m) for m in bruts]
    if not cles or cles[0] not in VOIES:
        return [], ""
    i, article = 1, False
    while i < len(cles) and cles[i] in ARTICLES | TITRES:
        article = cles[i] in ARTICLES
        i += 1
    cles, bruts = cles[i:], bruts[i:]
    if cles and (m := re.match(r"(SAINTE?|STE?)-(.+)", cles[0])):
        cles[:1], bruts[:1] = [m[1], m[2]], bruts[0].split("-", 1)
    if len(cles) < 2:
        return [], ""

    def connu(cle: str, minimum: int = NAISSANCES_MIN) -> bool:
        return cle not in PAS_UN_PRENOM and naissances.get(cle, 0) >= minimum

    if cles[0] in SAINTS:
        parties = cles[1].split("-")
        for cle in ("-".join(parties[:2]), parties[0]):
            if connu(cle):
                return [cle], f"{'Sainte' if cles[0] in ('SAINTE', 'STE') else 'Saint'}-{bruts[1]}"
        return [], ""
    if article:  # « rue de la Rose Blanche » : une chose, pas une personne
        return [], ""

    def un(suite: list[str]) -> str | None:
        if len(suite) < 2:
            return None
        compose = f"{suite[0]}-{suite[1]}"
        if len(suite) > 2 and suite[0] in COMPOSABLES and suite[2] not in PAS_UN_NOM and connu(compose, 3000):
            return compose
        particule = suite[1] in ("DE", "DU", "D'") and len(suite) > 2
        return suite[0] if connu(suite[0]) and (particule or suite[1] not in PAS_UN_NOM) else None

    if "ET" in cles:  # « Pierre et Marie Curie »
        k = cles.index("ET")
        trouves = [cles[0] if k == 1 and connu(cles[0]) else un(cles[:k]), un(cles[k + 1:])]
        if k == 1 and not trouves[1]:
            return [], ""
    else:
        trouves = [un(cles)]
    return list(dict.fromkeys(t for t in trouves if t)), " ".join(bruts)


def joli(graphies: Counter, prenom: str) -> str:
    """La graphie la plus courante, accentuée si elle n'est pas marginale : « Rue Leo Ferre » → « Léo Ferré »."""
    accentuees = Counter({g: n for g, n in graphies.items() if any(normaliser(c) != c.upper() for c in g)})
    choix = accentuees if accentuees.total() >= graphies.total() * 0.2 else graphies
    nom = min(choix, key=lambda g: (-choix[g], g))
    if "-" in prenom and not nom.startswith("Saint"):
        nom = nom.replace(" ", "-", prenom.count("-") - nom.split()[0].count("-"))
    petits = [m.lower() if m.lower() in PETITS_MOTS else m.upper() if re.fullmatch("[IVX]+", m, re.I) else "-".join(p[:1].upper() + p[1:].lower() for p in m.split("-"))
              for m in nom.split()]
    return " ".join(petits).replace("' ", "'")


def rues(fichier: Path, naissances: dict[str, int]) -> dict[str, dict]:
    voies = duckdb.sql(f"""SELECT DISTINCT code_insee, nom_voie FROM read_csv('{fichier}', delim=';', header=true,
        all_varchar=true, quote='"') WHERE nom_voie IS NOT NULL ORDER BY ALL""").fetchall()
    vues: set[tuple[str, str]] = set()
    noms: dict[str, Counter] = defaultdict(Counter)
    graphies: dict[str, Counter] = defaultdict(Counter)
    for commune, voie in voies:
        # La même rue existe parfois en deux graphies dans une commune
        cle = (commune, re.sub(r"[- ]+", " ", normaliser(" ".join(mots(voie)))))
        if cle in vues:
            continue
        vues.add(cle)
        prenoms, nom = personnes(voie, naissances)
        if prenoms:
            forme = re.sub(r"[- ]+", " ", normaliser(nom))
            graphies[forme][nom] += 1
            for p in prenoms:
                noms[p][forme] += 1
    print(f"{len(vues)} voies, {sum(c.total() for c in graphies.values())} au nom d'une personne", flush=True)
    out = {}
    for prenom, formes in noms.items():
        if (n := formes.total()) >= RUES_MIN:
            forme, fois = formes.most_common(1)[0]
            out[prenom] = {"n": n, "nom": joli(graphies[forme], prenom) if fois >= RUES_MIN else None}
    return out


# --- Entrepreneurs ----------------------------------------------------------

# Louer un logement ou revendre l'électricité de son toit suffit à être immatriculé
PAS_ENTREPRENEUR = "'68.20A', '68.20B', '35.11Z'"


def entrepreneurs(fichier: Path, naissances: dict[str, int]) -> dict[str, dict]:
    lignes = duckdb.sql(f"""SELECT prenomUsuelUniteLegale, prenom2UniteLegale, count(*)
        FROM read_parquet('{fichier}')
        WHERE categorieJuridiqueUniteLegale = 1000 AND etatAdministratifUniteLegale = 'A'
          AND statutDiffusionUniteLegale = 'O' AND prenomUsuelUniteLegale IS NOT NULL
          -- code d'une ancienne nomenclature : fiche dormante
          AND nomenclatureActivitePrincipaleUniteLegale = 'NAFRev2'
          AND activitePrincipaleUniteLegale NOT IN ({PAS_ENTREPRENEUR}) GROUP BY ALL""").fetchall()
    total: Counter = Counter()
    for prenom, second, n in lignes:
        cle = "-".join(normaliser(prenom).split())
        # Avant 2010 surtout, « Jean-Pierre » est coupé en « Jean », second prénom « Pierre »
        if second and cle in COMPOSABLES and naissances.get(compose := f"{cle}-{normaliser(second)}", 0) >= 3000:
            cle = compose
        if cle in naissances:
            total[cle] += n
    print(f"{total.total()} entrepreneurs", flush=True)
    return {p: {"n": n} for p, n in total.items() if n >= ENTREPRENEURS_MIN}


def main() -> None:
    options = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    options.add_argument("ban", type=Path)
    options.add_argument("sirene", type=Path)
    choix = options.parse_args()
    with sqlite3.connect(f"file:{RACINE / 'data' / 'prenoms.db'}?mode=ro", uri=True) as db:
        naissances = dict(db.execute("SELECT prenom, SUM(nombre) FROM naissances GROUP BY prenom"))
    faits = {"rues": rues(choix.ban, naissances), "entrepreneurs": entrepreneurs(choix.sirene, naissances)}
    prenoms = {p: {nom: f[p] for nom, f in faits.items() if p in f} for p in sorted(set().union(*faits.values()))}
    date = datetime.date.fromtimestamp(choix.ban.stat().st_mtime).isoformat()
    # Le stock Sirene est arrêté au 1er du mois
    sirene = datetime.date.fromtimestamp(choix.sirene.stat().st_mtime).replace(day=1).isoformat()
    SORTIE.write_text(json.dumps({"date": date, "sirene": sirene, "prenoms": prenoms}, ensure_ascii=False, separators=(",", ":")) + "\n")
    print(f"✓ data/annuaires.json : {len(prenoms)} prénoms, {SORTIE.stat().st_size // 1024} Ko")


if __name__ == "__main__":
    main()
