#!/usr/bin/env python3
"""Étymologie des prénoms, tirée du Wiktionnaire → shared/etymologies.json.

    python3 scripts/build_etymologies.py            # réutilise le cache data/wiktionnaire
    python3 scripts/build_etymologies.py --collecte # interroge de nouveau l'API

Contenu du Wiktionnaire, licence CC BY-SA 4.0 : le fichier produit reste sous cette
licence et chaque texte garde le nom de son article. L'API est interrogée en série,
toutes les trois secondes, en respectant ses demandes d'attente ; une collecte interrompue
reprend où elle s'était arrêtée. Une étymologie vide ou creuse (« De l'anglais Kevin ») n'est
pas reprise : l'app dit alors qu'aucune source fiable n'est disponible.
"""

import argparse
import datetime
import html
import json
import re
import sqlite3
import time
import unicodedata
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
CACHE = RACINE / "data" / "wiktionnaire"
SORTIE = RACINE / "shared" / "etymologies.json"
API = "https://fr.wiktionary.org/w/api.php"
CATEGORIES = [
    "Prénoms masculins en français",
    "Prénoms féminins en français",
    "Prénoms mixtes en français",
    "Prénoms en français",
]
LOT = 40
NAISSANCES_MIN = 200  # le Wiktionnaire limite le débit : on ne lui demande que l'utile
LONGUEUR_MAX = 260


def normaliser(nom: str) -> str:
    sans = unicodedata.normalize("NFD", nom.replace("œ", "oe").replace("Œ", "OE").replace("’", "'"))
    return "".join(c for c in sans if not unicodedata.combining(c)).upper()


# --- Collecte ---------------------------------------------------------------


def api(**params: object) -> dict:
    params |= {"format": "json", "formatversion": 2, "maxlag": 5}
    requete = urllib.request.Request(
        API,
        data=urllib.parse.urlencode(params).encode(),
        headers={"User-Agent": "build-etymologies/1.0 (script de construction, faible cadence)"},
    )
    for essai in range(12):
        time.sleep(3)
        try:
            with urllib.request.urlopen(requete, timeout=60) as r:
                reponse = json.load(r)
            if "error" not in reponse:
                return reponse
            attente = 5
        except urllib.error.HTTPError as e:
            if e.code not in (429, 503):
                raise
            attente = int(e.headers.get("Retry-After") or 30)
            if attente > 600:
                raise SystemExit(f"Le Wiktionnaire demande d'attendre {attente} s : réessayer plus tard.") from e
        except (TimeoutError, urllib.error.URLError):
            attente = 5
        print(f"  attente {attente} s", flush=True)
        time.sleep(attente + 5 * essai)
    raise SystemExit("Le Wiktionnaire ne répond pas : réessayer plus tard.")


def articles() -> dict[str, list[str]]:
    """Clé Insee → titres d'articles de prénoms français."""
    titres: dict[str, set[str]] = {}
    for categorie in CATEGORIES:
        suite: dict = {}
        while True:
            r = api(
                action="query", list="categorymembers", cmtitle=f"Catégorie:{categorie}",
                cmlimit=500, cmnamespace=0, **suite,
            )
            for m in r["query"]["categorymembers"]:
                titres.setdefault(normaliser(m["title"]), set()).add(m["title"])
            if "continue" not in r:
                break
            suite = {"cmcontinue": r["continue"]["cmcontinue"]}
    return {k: sorted(v) for k, v in titres.items()}


def section(wikitexte: str) -> str:
    """Section « étymologie » de la partie française."""
    partie = re.search(r"==\s*\{\{langue\|fr\}\}\s*==(.*?)(?=\n==\s*\{\{langue\||\Z)", wikitexte, re.S)
    trouve = partie and re.search(r"\{\{S\|(?:étymologie|étym)[^}]*\}\}\s*=+[^\n]*\n(.*?)(?=\n==|\Z)", partie[1], re.S)
    return trouve[1].strip() if trouve else ""


# Étiquettes de tête de ligne, « (Nom de famille) » : seules celles du prénom nous intéressent
ETIQUETTE = re.compile(r"^:+\s*(?:'{2,3})?\s*(?:\{\{(?:laé|lien-ancre-étym|term|terme|ébauche-étym-nom-scientifique)\|([^}]*)\}\}|\(\s*(?:\[\[[^|\]]*\|)?([^)\]]*)\]*\))", re.I)


def lignes_prenom(sec: str) -> str:
    lignes = [li for li in sec.split("\n") if li.startswith(":") and "ébauche-étym" not in li]
    marquees = []
    for li in lignes:
        m = ETIQUETTE.match(li)
        etiquette = ((m[1] or m[2] or "") if m else "").lower()
        if "prénom" in etiquette or "prén" in etiquette:
            marquees.append((0, li))
        elif re.search(r"\bnom|famille|patronym|commun|toponym|localité|commune|ville|adjectif|verbe|rivière|\|s\|", etiquette):
            continue
        else:
            marquees.append((1, li))
    if not marquees:
        return ""
    rang = min(r for r, _ in marquees)
    return "\n".join(li for r, li in marquees if r == rang)[:3000]


def memo(nom: str, calcul):
    """Résultat gardé dans le cache : la collecte peut reprendre après une interruption."""
    fichier = CACHE / f"{nom}.json"
    if not fichier.exists():
        fichier.write_text(json.dumps(calcul(), ensure_ascii=False))
    return json.loads(fichier.read_text())


def lire_sources(lot: list[str]) -> dict[str, str]:
    r = api(action="query", prop="revisions", rvprop="content", rvslots="main", titles="|".join(lot))
    pages = [p for p in r["query"]["pages"] if "revisions" in p]
    textes = {p["title"]: lignes_prenom(section(p["revisions"][0]["slots"]["main"]["content"])) for p in pages}
    return {t: x for t, x in textes.items() if x}


def collecter() -> None:
    CACHE.mkdir(parents=True, exist_ok=True)
    with sqlite3.connect(f"file:{RACINE / 'data' / 'prenoms.db'}?mode=ro", uri=True) as db:
        connus = {p for (p,) in db.execute("SELECT prenom FROM naissances GROUP BY prenom HAVING SUM(nombre) >= ?", (NAISSANCES_MIN,))}
    titres = {k: v for k, v in memo("articles", articles).items() if k in connus}
    print(f"{len(titres)} prénoms ont un article", flush=True)
    a_lire = sorted({t for v in titres.values() for t in v})
    sources: dict[str, str] = {}
    for i in range(0, len(a_lire), 50):
        sources |= memo(f"sources-{i:05}", lambda i=i: lire_sources(a_lire[i : i + 50]))
        print(f"  lus : {min(i + 50, len(a_lire))} / {len(a_lire)}", flush=True)
    print(f"{len(sources)} étymologies à mettre en forme", flush=True)

    # Le Wiktionnaire développe lui-même ses modèles : on lit son texte, pas son code
    rendus: dict[str, str] = {}
    cles = sorted(sources)
    for i in range(0, len(cles), LOT):
        lot = cles[i : i + LOT]
        texte = "\n\n".join(f'<div class="etym-{k}">\n{sources[t]}\n</div>' for k, t in enumerate(lot))
        r = memo(f"rendus-{i:05}", lambda texte=texte: api(
            action="parse", text=texte, contentmodel="wikitext", prop="text", disablelimitreport=1, disableeditsection=1,
        ))
        morceaux = re.split(r'<div class="etym-(\d+)">', r["parse"]["text"])
        for k, morceau in zip(morceaux[1::2], morceaux[2::2]):
            rendus[lot[int(k)]] = morceau
        print(f"  {min(i + LOT, len(cles))} / {len(cles)}", flush=True)

    cache = {"date": datetime.date.today().isoformat(), "titres": titres, "sources": sources, "rendus": rendus}
    (CACHE / "etymologies.json").write_text(json.dumps(cache, ensure_ascii=False))


# --- Mise en forme ----------------------------------------------------------


def en_texte(morceau: str) -> str:
    """HTML du Wiktionnaire → lignes de texte brut."""
    t = re.sub(r"<(style|script|sup|table)\b.*?</\1>", "", morceau, flags=re.S)
    t = re.sub(r"<(?:/?(?:dl|dd|li|ul|p|div)\b[^>]*|br\s*/?)>", "\n", t)
    t = html.unescape(re.sub(r"<[^>]+>", "", t))
    return re.sub(r"[ \t\u00a0\u202f]+", " ", t)


def premiere_phrase(t: str) -> str:
    """Coupe à la fin d'une phrase, sous la longueur maximale."""
    if len(t) <= LONGUEUR_MAX:
        return t
    fins = [m.end() for m in re.finditer(r"(?<=[a-zé»)\]])\.(?=\s+[A-ZÉÀ«])", t) if m.end() <= LONGUEUR_MAX]
    return t[: fins[-1]] if fins else ""


def nettoyer(morceau: str) -> str:
    lignes = []
    for ligne in en_texte(morceau).split("\n"):
        li = ligne.strip()
        li = re.sub(r"^\((?:Date à préciser|Siècle à préciser|Prénom[^)]*)\)\s*:?\s*", "", li, flags=re.I)
        li = re.sub(r"^\((?:Prénom[^)]*)\)\s*:?\s*", "", li, flags=re.I)
        if li:
            lignes.append(li)
    t = " ".join(li if li[-1] in ".!?;:," else li + "." for li in lignes)
    t = re.sub(r"\s+([,.)])", r"\1", re.sub(r"\(\s+", "(", t)).replace("..", ".").strip()
    t = premiere_phrase(t)
    # « lance » et l'apostrophe typographique, comme les autres textes de l'app
    t = re.sub(r"«\s*", "«\u00a0", re.sub(r"\s*»", "\u00a0»", t)).replace("’", "'")
    return t[:1].upper() + t[1:]


VIDE = re.compile(r"étymologie (?:manquante|incomplète|inconnue)|vous pouvez partager|erreur|modèle:|\{\{|\[\[|→ voir|^voir ", re.I)
LIEN = re.compile(r"\b(?:variante|diminutif|dérivée?|composée?|contraction|féminin|masculin|forme|francisation|abréviation|"
                  r"apocope|aphérèse|hypocoristique|suffixe|pluriel|tiré|issue?|vient|provient|référence|anagramme|traduction|équivalent)\b", re.I)


def utile(texte: str, titre: str) -> bool:
    """Un sens, ou un lien avec un autre mot que le prénom lui-même."""
    if len(texte) < 12 or VIDE.search(texte):
        return False
    if "«" in texte:
        return True
    autres = [m for m in re.findall(r"[^\W\d_]{3,}", texte) if m[0].isupper() and normaliser(m) != normaliser(titre)]
    return bool(LIEN.search(texte)) and len(autres) >= 2


def choisir(titres: list[str], textes: dict[str, str]) -> tuple[str, str] | None:
    """Entre « Gérard » et « Gerard » : l'article accentué, puis le plus complet."""
    candidats = [(t, textes[t]) for t in titres if t in textes]
    if not candidats:
        return None
    return max(candidats, key=lambda c: ("«" in c[1], sum(ord(x) > 127 for x in c[0]), len(c[1])))


def main() -> None:
    options = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    options.add_argument("--collecte", action="store_true", help="interroge de nouveau l'API")
    if options.parse_args().collecte:
        for fichier in CACHE.glob("*.json"):
            fichier.unlink()
    if not (CACHE / "etymologies.json").exists():
        collecter()
    cache = json.loads((CACHE / "etymologies.json").read_text())

    textes = {t: x for t, m in cache["rendus"].items() if utile(x := nettoyer(m), t)}
    prenoms = {}
    for cle, titres in sorted(cache["titres"].items()):
        if choix := choisir(titres, textes):
            prenoms[cle] = {"article": choix[0], "texte": choix[1]}
    SORTIE.write_text(json.dumps({
        "source": "Wiktionnaire, https://fr.wiktionary.org",
        "licence": "CC BY-SA 4.0, https://creativecommons.org/licenses/by-sa/4.0/deed.fr",
        "extraction": cache["date"],
        "prenoms": prenoms,
    }, ensure_ascii=False, indent=0) + "\n")
    print(f"✓ shared/etymologies.json : {len(prenoms)} prénoms, {SORTIE.stat().st_size // 1024} Ko")


if __name__ == "__main__":
    main()
