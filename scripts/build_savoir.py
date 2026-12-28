#!/usr/bin/env python3
"""« Tout savoir » : ce qu'un prénom a laissé ailleurs que dans l'état civil → data/savoir.json.

    python3 scripts/build_savoir.py            # réutilise le cache data/savoir
    python3 scripts/build_savoir.py --collecte # interroge de nouveau les sources

Des totaux par prénom seulement, jamais de nom de personne réelle.
- Communes « Saint-… » : geo.api.gouv.fr (Licence Ouverte)
- Personnalités, métiers et personnages de fiction : Wikidata (CC0)
"""

import argparse
import csv
import datetime
import io
import json
import re
import sqlite3
import time
import urllib.error
import urllib.parse
import urllib.request
from collections import defaultdict
from pathlib import Path

from build_etymologies import normaliser

RACINE = Path(__file__).resolve().parent.parent
CACHE = RACINE / "data" / "savoir"
SORTIE = RACINE / "data" / "savoir.json"
AGENT = "build-savoir/1.0 (script de construction, faible cadence)"
NB_PRENOMS = 3000
LOT = 30
PERSONNES_MIN = 10  # seuil d'affichage
# Prénom masculin, féminin, épicène, sans précision (Patrice), masculin composé (Jean-Michel)
TYPES = "wd:Q12308941 wd:Q11879590 wd:Q3409032 wd:Q202444 wd:Q140267725"
# Mentions administratives, et un métier que la fiche, tout public, laisse de côté
PAS_UN_METIER = {"pensionné", "anciens cadres", "ancien militaire", "inconnu", "valeur inconnue",
                 "acteur ou actrice pornographique"}


def lire(url: str, accept: str = "application/json", corps: dict | None = None) -> str:
    donnees = urllib.parse.urlencode(corps).encode() if corps else None
    requete = urllib.request.Request(url, data=donnees, headers={"User-Agent": AGENT, "Accept": accept})
    for essai in range(6):
        try:
            with urllib.request.urlopen(requete, timeout=90) as r:
                return r.read().decode()
        except urllib.error.HTTPError as e:
            if e.code not in (429, 502, 503, 504):
                raise
            attente = int(e.headers.get("Retry-After") or 20)
        except (TimeoutError, urllib.error.URLError):
            attente = 20
        print(f"  attente {attente} s", flush=True)
        time.sleep(attente + 10 * essai)
    raise SystemExit(f"Pas de réponse : {url}")


def sparql(requete: str) -> list[dict[str, str]]:
    time.sleep(1.5)
    texte = lire("https://query.wikidata.org/sparql", "text/csv", {"query": requete})
    return list(csv.DictReader(io.StringIO(texte)))


def memo(nom: str, calcul):
    fichier = CACHE / f"{nom}.json"
    if not fichier.exists():
        fichier.write_text(json.dumps(calcul(), ensure_ascii=False))
    return json.loads(fichier.read_text())


# « Marie-Des » et « Jean-Pierre-Fixte » ne sont pas des saints composés
PAS_COMPOSE = re.compile(r"[^-]+-(?:des?|du|d'|en|et|la|le|les|sur|sous)(?:-|$)|Jean-Pierre-Fixte", re.I)


def saint(commune: str, connus: set[str]) -> str | None:
    """« Saint-Jean-Baptiste-du-Bois » → JEAN-BAPTISTE s'il existe comme prénom, sinon JEAN."""
    trouve = re.search(r"(?:^|[- ])Sainte?-(.+)$", commune)
    if not trouve:
        return None
    mots = re.split(r"[- ]", trouve[1])
    compose = normaliser("-".join(mots[:2]))
    if len(mots) > 1 and compose in connus and not PAS_COMPOSE.match(trouve[1]):
        return compose
    simple = normaliser(mots[0])
    return simple if simple in connus else None


def communes(connus: set[str]) -> dict[str, dict]:
    """Prénom → nombre de communes « Saint-… » et les trois plus peuplées."""
    liste = memo("communes", lambda: json.loads(lire("https://geo.api.gouv.fr/communes?fields=nom,population")))
    trouvees: dict[str, list] = defaultdict(list)
    for c in liste:
        if cle := saint(c["nom"], connus):
            trouvees[cle].append((c.get("population") or 0, c["nom"]))
    return {k: {"n": len(v), "exemples": list(dict.fromkeys(nom for _, nom in sorted(v, reverse=True)))[:3]} for k, v in trouvees.items()}


def qid(url: str) -> str:
    return url.rsplit("/", 1)[1]


# Une page Wikipédia au moins : sans ce filtre, on compte des milliers de chercheurs importés en masse
CONNUE = "wikibase:sitelinks ?s. FILTER(?s > 0)"


def par_prenom(gabarit: str, lot: list[str]) -> list[dict[str, str]]:
    """Une requête pour le lot ; trop longue pour Wikidata (erreur 500), on la coupe en deux."""
    try:
        return sparql(gabarit.format(f"VALUES ?n {{ {' '.join(f'wd:{q}' for q in lot)} }}", CONNUE))
    except urllib.error.HTTPError as e:
        if e.code != 500 or len(lot) == 1:
            raise
    print(f"  lot de {len(lot)} coupé en deux", flush=True)
    milieu = len(lot) // 2
    return par_prenom(gabarit, lot[:milieu]) + par_prenom(gabarit, lot[milieu:])


def compter_fictifs(lot: list[str], fictifs: set[str]) -> dict[str, int]:
    """Personnages par prénom. Le tri des types se fait ici : trop lent côté Wikidata."""
    trouves: dict[str, set[str]] = defaultdict(set)
    for li in par_prenom("SELECT DISTINCT ?n ?p ?t WHERE {{ {} ?p wdt:P735 ?n; wdt:P31 ?t. FILTER(?t != wd:Q5) }}", lot):
        if qid(li["t"]) in fictifs:
            trouves[qid(li["n"])].add(li["p"])
    return {n: len(p) for n, p in trouves.items()}


def libelles(metiers: list[str], serie: str) -> dict[str, str]:
    out: dict[str, str] = {}
    for i in range(0, len(metiers), 200):
        valeurs = " ".join(f"wd:{q}" for q in metiers[i : i + 200])
        out |= memo(f"{serie}libelles-{i:05}", lambda v=valeurs: {qid(li["m"]): li["l"] for li in sparql(
            f'SELECT ?m ?l WHERE {{ VALUES ?m {{ {v} }} ?m rdfs:label ?l FILTER(LANG(?l) = "fr") }}')})
    return out


def sans_accent(cle: str) -> str:
    return "-".join(m.capitalize() for m in cle.split("-"))


def wikidata(cles: list[str], graphies: dict[str, str], serie: str = "") -> dict[str, dict]:
    """Prénom → personnes, métier le plus courant, personnages de fiction. `serie` : préfixe du cache."""
    voulus = set(cles)
    elements: dict[str, list[str]] = defaultdict(list)
    noms = [graphies.get(c) or sans_accent(c) for c in cles]
    for i in range(0, len(noms), 150):
        valeurs = " ".join(f'"{n}"@fr "{n}"@mul' for n in noms[i : i + 150])
        # « mul » : libellé commun à toutes les langues
        lignes = memo(f"{serie}prenoms-{i:05}", lambda v=valeurs: sparql(
            f"SELECT DISTINCT ?i ?l WHERE {{ VALUES ?l {{ {v} }} VALUES ?t {{ {TYPES} }} "
            "?i rdfs:label ?l; wdt:P31 ?t }"))
        for li in lignes:
            if (cle := normaliser(li["l"])) in voulus:
                elements[cle].append(qid(li["i"]))
    print(f"{len(elements)} prénoms dans Wikidata", flush=True)
    prenom_de = {q: cle for cle, qs in elements.items() for q in qs}
    qids = sorted(prenom_de)

    personnes: dict[str, int] = defaultdict(int)
    metiers: dict[str, dict[str, int]] = defaultdict(lambda: defaultdict(int))
    personnages: dict[str, int] = defaultdict(int)
    fictifs = set(memo("fictifs", lambda: [qid(li["t"]) for li in sparql("SELECT DISTINCT ?t WHERE { ?t wdt:P279* wd:Q95074 }")]))
    for i in range(0, len(qids), LOT):
        lot = qids[i : i + LOT]
        for li in memo(f"{serie}personnes-{i:05}", lambda lot=lot: par_prenom(
                "SELECT ?n (COUNT(DISTINCT ?p) AS ?c) WHERE {{ {} ?p wdt:P735 ?n; wdt:P31 wd:Q5; {} }} GROUP BY ?n", lot)):
            personnes[prenom_de[qid(li["n"])]] += int(li["c"])
        for li in memo(f"{serie}metiers-{i:05}", lambda lot=lot: par_prenom(
                "SELECT ?n ?m (COUNT(?p) AS ?c) WHERE {{ {} ?p wdt:P735 ?n; wdt:P31 wd:Q5; wdt:P106 ?m; {} }} "
                "GROUP BY ?n ?m HAVING(COUNT(?p) >= 5)", lot)):
            metiers[prenom_de[qid(li["n"])]][qid(li["m"])] += int(li["c"])
        for n, total in memo(f"{serie}personnages-{i:05}", lambda lot=lot: compter_fictifs(lot, fictifs)).items():
            personnages[prenom_de[n]] += total
        print(f"  {min(i + LOT, len(qids))} / {len(qids)}", flush=True)

    tetes = {cle: sorted(m, key=lambda q: (-m[q], q))[:4] for cle, m in metiers.items()}
    noms_metiers = libelles(sorted({q for t in tetes.values() for q in t}), serie)
    out = {}
    for cle in elements:
        connus = [noms_metiers[q] for q in tetes.get(cle, []) if noms_metiers.get(q, "inconnu") not in PAS_UN_METIER]
        out[cle] = {"personnes": personnes[cle], "metier": connus[0] if connus else None, "personnages": personnages[cle]}
    return out


def presente(w: dict) -> bool:
    return w.get("personnes", 0) >= PERSONNES_MIN or w.get("personnages", 0) > 0


def main() -> None:
    options = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    options.add_argument("--collecte", action="store_true", help="interroge de nouveau les sources")
    CACHE.mkdir(parents=True, exist_ok=True)
    if options.parse_args().collecte:
        for fichier in CACHE.glob("*.json"):
            fichier.unlink()
    with sqlite3.connect(f"file:{RACINE / 'data' / 'prenoms.db'}?mode=ro", uri=True) as db:
        cles = [p for (p,) in db.execute("SELECT prenom FROM naissances GROUP BY prenom ORDER BY SUM(nombre) DESC")]
    date = memo("date", lambda: datetime.date.today().isoformat())
    saints = communes(set(cles))
    graphies = json.loads((RACINE / "shared" / "graphies.json").read_text())
    wiki = wikidata(cles[:NB_PRENOMS], graphies)
    # Wikidata range Penelope Cruz à « Penelope » : quand la forme accentuée ne donne rien, on prend l'autre
    vides = [c for c in cles[:NB_PRENOMS] if graphies.get(c, sans_accent(c)) != sans_accent(c) and not presente(wiki.get(c, {}))]
    wiki |= wikidata(vides, {}, "sans-accent-")

    prenoms: dict[str, dict] = {}
    for cle in sorted(saints.keys() | wiki.keys()):
        fait: dict = {}
        if cle in saints:
            fait["communes"] = saints[cle]
        w = wiki.get(cle, {})
        if w.get("personnes", 0) >= PERSONNES_MIN:
            fait["personnes"] = {"n": w["personnes"], "metier": w["metier"]}
        if w.get("personnages"):
            fait["personnages"] = {"n": w["personnages"]}
        if fait:
            prenoms[cle] = fait
    SORTIE.write_text(json.dumps({"date": date, "prenoms": prenoms}, ensure_ascii=False, separators=(",", ":")) + "\n")
    print(f"✓ data/savoir.json : {len(prenoms)} prénoms, {SORTIE.stat().st_size // 1024} Ko")


if __name__ == "__main__":
    main()
