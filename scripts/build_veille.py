#!/usr/bin/env python3
"""
build_veille.py — Solde mensuel naissances estimées / décès enregistrés, par prénom.

Usage : python scripts/build_veille.py SORTIE [--mois AAAA-MM] [--nb 12]

  Sans --mois : le dernier mois dont décès ET naissances sont publiés.
  --nb N      : traite aussi les N-1 mois précédents.

Écrit SORTIE/AAAA-MM.json et SORTIE/latest.json. Bibliothèque standard seulement.

Le fichier des décès est nominatif : il est lu au fil du téléchargement, jamais écrit
sur le disque. Seuls des totaux par prénom diffusé par l'Insee sortent d'ici.

Codes de sortie : 0 publié ou déjà à jour, 2 anomalie (rien n'est publié), 1 erreur.
"""

import argparse
import csv
import hashlib
import io
import json
import re
import sys
import urllib.request
import zipfile
from collections import Counter
from collections.abc import Iterable, Iterator
from dataclasses import dataclass, field
from pathlib import Path

from deces import lire_deces, normalize_prenom

DATASET_DECES = "https://www.data.gouv.fr/api/1/datasets/fichier-des-personnes-decedees/"
NAISSANCES_MENSUELLES = "https://api.insee.fr/melodi/file/DS_EC_NAIS/DS_EC_NAIS_CSV_FR"
PAGE_PRENOMS = "https://www.insee.fr/fr/statistiques/8595130"

VERSION = 1
ECART_MAX = 0.40  # variation des décès d'un mois à l'autre au-delà de laquelle on ne publie pas
# Le fichier des prénoms couvre la métropole et ces cinq départements d'outre-mer.
OUTRE_MER = ("971", "972", "973", "974", "976")

Effectifs = dict[tuple[str, str], int]  # (prénom, sexe) -> effectif


class Anomalie(Exception):
    """Chiffres suspects : ne rien publier."""


@dataclass
class Bilan:
    """Décès d'un mois. Les catégories s'excluent : leur somme est le nombre de lignes."""

    deces: Counter = field(default_factory=Counter)
    lignes: int = 0
    rejetes: int = 0
    oppositions: int = 0
    hors_champ: int = 0  # nés hors du champ du fichier des prénoms
    hors_liste: int = 0  # prénom jamais diffusé par l'Insee

    @property
    def retenus(self) -> int:
        return sum(self.deces.values())


@dataclass
class Prenoms:
    """Fichier annuel des prénoms : prénoms connus et effectifs des dernières années."""

    connus: set[str]
    par_annee: dict[int, Effectifs]

    @property
    def derniere(self) -> int:
        return max(self.par_annee)


def ne_en_france(code: str) -> bool:
    """Vrai si le lieu de naissance est dans le champ du fichier des prénoms.

    99 = étranger. 975, 977, 978 et 98x = collectivités d'outre-mer et anciennes
    colonies (« EX-TONKIN », « ANCIEN SENEGAL »), absentes du fichier des prénoms.
    """
    if not code or code.startswith("99"):
        return False
    if code.startswith(("97", "98")):
        return code.startswith(OUTRE_MER)
    return True


def compter(lignes: Iterable[str], connus: set[str], oppositions: set[tuple[str, str, str]]) -> Bilan:
    b = Bilan()
    for ligne in lignes:
        b.lignes += 1
        d = lire_deces(ligne)
        if d is None or d.sexe not in ("1", "2"):
            b.rejetes += 1
        elif d.acte in oppositions:
            b.oppositions += 1
        elif not ne_en_france(d.lieu_naissance):
            b.hors_champ += 1
        elif d.prenom not in connus:
            b.hors_liste += 1
        else:
            b.deces[(d.prenom, d.sexe)] += 1
    return b


def assembler(mois: str, bilan: Bilan, prenoms: Prenoms, mensuelles: dict[str, int], annuelles: dict[int, int],
              provisoire: bool) -> dict:
    """Assemble le JSON d'un mois. Les naissances sont des estimations :

        part = naissances du prénom / naissances totales, sur la dernière année connue
        naissances estimées du mois = part × naissances totales du mois
    """
    annee = min(int(mois[:4]), prenoms.derniere)
    ratio = mensuelles[mois] / annuelles[annee]
    naissances = {k: round(n * ratio, 2) for k, n in prenoms.par_annee[annee].items()}
    sortie: dict[str, dict[str, list]] = {}
    for prenom, sexe in sorted(bilan.deces.keys() | naissances.keys()):
        # null : moins de 3 naissances dans l'année, à ne pas afficher comme un zéro
        sortie.setdefault(prenom, {})[sexe] = [bilan.deces[(prenom, sexe)], naissances.get((prenom, sexe))]
    return {
        "version": VERSION,
        "mois": mois,
        "annee_prenoms": annee,
        "naissances_provisoires": provisoire,
        "totaux": {
            "naissances": mensuelles[mois],
            "deces_lignes": bilan.lignes,
            "deces_retenus": bilan.retenus,
            "deces_nes_hors_champ": bilan.hors_champ,
            "deces_prenom_non_diffuse": bilan.hors_liste,
            "deces_oppositions": bilan.oppositions,
            "deces_rejetes": bilan.rejetes,
        },
        "prenoms": sortie,
    }


def verifier(mois: str, bilan: Bilan, precedent: int | None) -> None:
    total = bilan.retenus + bilan.hors_champ + bilan.hors_liste + bilan.oppositions + bilan.rejetes
    if total != bilan.lignes:
        raise Anomalie(f"{mois} : {total} lignes classées pour {bilan.lignes} lues")
    if not bilan.lignes or bilan.rejetes > bilan.lignes * 0.05:
        raise Anomalie(f"{mois} : {bilan.rejetes} lignes rejetées sur {bilan.lignes}, format modifié ?")
    if precedent and abs(bilan.lignes - precedent) > ECART_MAX * precedent:
        raise Anomalie(f"{mois} : {bilan.lignes} décès contre {precedent} le mois précédent")


# --- Sources ---------------------------------------------------------------


def ouvrir(url: str):
    if not url.startswith("https://"):
        raise ValueError("URL non sécurisée")
    req = urllib.request.Request(url, headers={"User-Agent": "combien-il-reste (veille mensuelle)"})
    return urllib.request.urlopen(req, timeout=60)


def lire_csv_zip(url: str, motif: str) -> Iterator[dict[str, str]]:
    with ouvrir(url) as r:
        archive = zipfile.ZipFile(io.BytesIO(r.read()))
    nom = next(n for n in archive.namelist() if re.search(motif, n))
    with archive.open(nom) as f:
        yield from csv.DictReader(io.TextIOWrapper(f, encoding="utf-8-sig"), delimiter=";")


def charger_naissances() -> tuple[dict[str, int], dict[int, int], set[str]]:
    """Naissances totales en France, Mayotte comprise : par mois, par année, mois provisoires."""
    mensuelles, annuelles, provisoires = {}, {}, set()
    for x in lire_csv_zip(NAISSANCES_MENSUELLES, r"_data\.csv$"):
        if x["GEO"] != "F" or x["EC_MEASURE"] != "LVB":
            continue
        if x["FREQ"] == "M":
            mensuelles[x["TIME_PERIOD"]] = int(x["OBS_VALUE"])
            if x["OBS_STATUS_FR"] == "PROV":
                provisoires.add(x["TIME_PERIOD"])
        elif x["FREQ"] == "A":
            annuelles[int(x["TIME_PERIOD"])] = int(x["OBS_VALUE"])
    return mensuelles, annuelles, provisoires


def charger_prenoms(annees: int = 3) -> Prenoms:
    """Dernière édition du fichier des prénoms, trouvée sur la page de l'Insee."""
    with ouvrir(PAGE_PRENOMS) as r:
        page = r.read().decode("utf-8", "replace")
    editions = re.findall(r"/fr/statistiques/fichier/\d+/prenoms-(\d{4})-nat_csv\.zip", page)
    if not editions:
        raise RuntimeError("Fichier des prénoms introuvable sur la page de l'Insee")
    derniere = max(editions)
    chemin = re.search(rf"/fr/statistiques/fichier/\d+/prenoms-{derniere}-nat_csv\.zip", page)[0]
    connus: set[str] = set()
    par_annee: dict[int, Effectifs] = {}
    for x in lire_csv_zip("https://www.insee.fr" + chemin, r"\.csv$"):
        if x["prenom"].startswith("_") or not x["periode"].isdigit():
            continue
        prenom, annee = normalize_prenom(x["prenom"]), int(x["periode"])
        connus.add(prenom)
        if annee > int(derniere) - annees:
            effectifs = par_annee.setdefault(annee, {})
            cle = (prenom, x["sexe"])
            effectifs[cle] = effectifs.get(cle, 0) + int(x["valeur"])
    return Prenoms(connus, par_annee)


def ressources_deces() -> tuple[dict[str, dict], dict]:
    """Fichiers mensuels par mois, et fichier des oppositions."""
    with ouvrir(DATASET_DECES) as r:
        ressources = json.load(r)["resources"]
    mensuels = {}
    for r in ressources:
        if m := re.fullmatch(r"deces-(\d{4})-m(\d{2})\.txt", r["title"].strip().lower()):
            mensuels[f"{m[1]}-{m[2]}"] = r
    oppositions = [r for r in ressources if "opposition" in r["title"].lower()]
    if len(oppositions) != 1:
        raise RuntimeError("Fichier des oppositions introuvable : publication impossible")
    return mensuels, oppositions[0]


def charger_oppositions(ressource: dict) -> set[tuple[str, str, str]]:
    """Décès dont les proches refusent la rediffusion : à exclure (loi Informatique et libertés, art. 85)."""
    with ouvrir(ressource["url"]) as r:
        lignes = csv.reader(io.TextIOWrapper(r, encoding="utf-8-sig"), delimiter=";")
        next(lignes)
        out = {(x[0].strip(), x[1].strip(), x[2].strip()) for x in lignes if len(x) >= 3}
    if not out:
        raise RuntimeError("Fichier des oppositions vide : publication impossible")
    return out


def lire_deces_distant(ressource: dict) -> Iterator[str]:
    """Lignes du fichier, sans jamais l'écrire sur le disque ; empreinte vérifiée à la fin."""
    empreinte = hashlib.sha1(usedforsecurity=False)
    with ouvrir(ressource["url"]) as r:
        for brut in r:
            empreinte.update(brut)
            yield brut.decode("utf-8", "replace").rstrip("\r\n")
    attendu = ressource.get("checksum") or {}
    if attendu.get("type") == "sha1" and attendu["value"] != empreinte.hexdigest():
        raise RuntimeError("Fichier des décès incomplet ou modifié")


# --- Publication -----------------------------------------------------------


def mois_precedent(mois: str) -> str:
    annee, m = int(mois[:4]), int(mois[5:])
    return f"{annee - 1}-12" if m == 1 else f"{annee}-{m - 1:02d}"


def ecrire(chemin: Path, contenu: dict) -> None:
    """Remplacement atomique : un lecteur ne voit jamais un fichier à moitié écrit."""
    tmp = chemin.with_suffix(".tmp")
    tmp.write_text(json.dumps(contenu, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    tmp.replace(chemin)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[1])
    parser.add_argument("sortie", type=Path)
    parser.add_argument("--mois", help="AAAA-MM ; par défaut, le dernier mois complet")
    parser.add_argument("--nb", type=int, default=1, help="nombre de mois à traiter")
    args = parser.parse_args()

    mensuels, res_oppositions = ressources_deces()
    mensuelles, annuelles, provisoires = charger_naissances()
    disponibles = mensuels.keys() & mensuelles.keys()
    dernier = args.mois or max(disponibles)
    a_traiter = [dernier]
    while len(a_traiter) < args.nb:
        a_traiter.insert(0, mois_precedent(a_traiter[0]))
    if manquants := [m for m in a_traiter if m not in disponibles]:
        print(f"Décès ou naissances pas encore publiés : {', '.join(manquants)}", file=sys.stderr)
        return 1

    prenoms = charger_prenoms()
    oppositions = charger_oppositions(res_oppositions)
    args.sortie.mkdir(parents=True, exist_ok=True)

    # Tout calculer avant d'écrire : une anomalie sur un mois n'en publie aucun.
    resultats, precedent = [], None
    avant = args.sortie / f"{mois_precedent(a_traiter[0])}.json"
    if avant.exists():
        precedent = json.loads(avant.read_text(encoding="utf-8"))["totaux"]["deces_lignes"]
    try:
        for mois in a_traiter:
            bilan = compter(lire_deces_distant(mensuels[mois]), prenoms.connus, oppositions)
            verifier(mois, bilan, precedent)
            precedent = bilan.lignes
            resultats.append(assembler(mois, bilan, prenoms, mensuelles, annuelles, mois in provisoires))
            print(f"{mois} : {bilan.lignes} lignes, {bilan.retenus} retenues, {bilan.hors_champ} nés hors champ, "
                  f"{bilan.hors_liste} prénoms non diffusés, {bilan.oppositions} oppositions, {bilan.rejetes} rejets")
    except Anomalie as e:
        print(f"ANOMALIE, rien n'est publié — {e}", file=sys.stderr)
        return 2

    for r in resultats:
        ecrire(args.sortie / f"{r['mois']}.json", r)
    publies = sorted(p.stem for p in args.sortie.glob("????-??.json"))
    ecrire(args.sortie / "latest.json", {"version": VERSION, "mois": publies[-1], "disponibles": publies})
    return 0


if __name__ == "__main__":
    sys.exit(main())
