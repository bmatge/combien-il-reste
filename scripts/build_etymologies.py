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
PHRASE_MAX = 400  # quand la première phrase dépasse déjà LONGUEUR_MAX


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
    """HTML du Wiktionnaire → lignes de texte brut, sans notes ni tableaux."""
    t = re.sub(r"<(style|script|table)\b.*?</\1>", "", morceau, flags=re.S)
    t = re.sub(r'<ol class="[^"]*references.*?</ol>|<sup[^>]*class="[^"]*reference.*?</sup>', "", t, flags=re.S)
    t = re.sub(r"<(?:/?(?:dl|dd|li|ul|ol|p|div)\b[^>]*|br\s*/?)>", "\n", t)
    t = html.unescape(re.sub(r"<[^>]+>", "", t))
    t = re.sub(r"[\u200b-\u200f\u2060\ufeff]", "", t)
    return re.sub(r"[ \t\u00a0\u202f]+", " ", t)


def premiere_phrase(t: str) -> str:
    """Coupe à la fin d'une phrase, sous la longueur maximale."""
    if len(t) <= LONGUEUR_MAX:
        return t
    fins = [m.end() for m in re.finditer(r"(?<=[a-zé»)\]])\.(?=\s+[A-ZÉÀ«]|$)", t)]
    courtes = [f for f in fins if f <= LONGUEUR_MAX]
    return t[: courtes[-1]] if courtes else t[: next((f for f in fins if f <= PHRASE_MAX), 0)]


# « (Date à préciser) », « (c. 1140) », « (VIe siècle – VIIe siècle) » : la date d'attestation du mot
DATE = re.compile(r"\((?=[^)]*(?:\d{3}|siècle|préciser))[^)«]*\)\s*:?\s*")
ETIQUETTE_PRENOM = re.compile(r"^\([^)]*prénom[^)]*\)\s*:?\s*(?:\(nom de famille[^)]*\)\s*:?\s*)?|"
                              r"^\((?:nom propre|mythologie|sud de la france)[^)]*\)\s*:?\s*|"
                              r"^(?:nom propre|prénom)[^:«.,(]{0,25}\s?:\s*", re.I)
RENVOI = re.compile(r"\s*(?:\((?:→ ?voir|voir|cf\.?|comparez avec|comparer)\b[^)]*\)|"
                    r"→ ?voir\b[^.;,()»]*|"
                    r"[;,] (?:voir|cf\.?|comparez avec|comparer(?: avec| à)?)\b[^.;]*)", re.I)
# Après une date : une origine, et non une attestation comme « (Vers 1100) Willalme »
ORIGINE = re.compile(r"(?:\(|Du |De |D'|Des |Dérivé|Composé|Nom |Prénom|Variante|Diminutif|Forme |Fémini|Altération|Emprunt|Issu|"
                     r"Via |Apocope|Origine|Étymologie|Apparenté|Par |Contraction|→)", re.I)
# « Constellation : », « (Nom commun) » : une autre entrée que le prénom
AUTRE_ENTREE = re.compile(r"^(?!étymologie|origine|hypothèse)[A-ZÉÈ][\w'-]+(?: [\w'-]+)?\s?: |"
                          r"^\((?!hypothèse)(?![^)]*(?:\d{3}|siècle|préciser))[^)«]*\)", re.I)
HORS_SUJET = re.compile(
    r"\b(?:communes?|villages?|(?<!nom d'une )(?<!venant de la )villes?|localités?|municipalité|bourg|lieu-dit|toponym\w*|hameau|rivière|fleuve|"
    r"bataille|désigner des lieux|fusées?|automobiles?|modèle|marque|carte|astéroïdes?|astronom\w*|constellation|planètes?|"
    r"satellite|lune|cul-de-sac|sapin|botaniste|dénomination|patronym\w*|noms? de famille(?! (?:de la gens|romain))|"
    r"prénom apparu|forme féminine date|série télévisée|Roland-Garros|montagne|territoire nommé|soldats|Rashid|En Occitanie|"
    r"Histoire des Anglais)\b|^voir\b", re.I)
PHRASES = re.compile(r"(?<=[a-zé»)\]]\.) (?=[A-ZÉÀ«])")


def nettoyer(morceau: str) -> str:
    """Le texte du prénom, tel quel : on retire des morceaux, on n'en réécrit aucun."""
    lignes = []
    # « … (Vers 1140) Adrian. » : l'attestation commence une nouvelle ligne
    brut = re.sub(rf"(?<=\.) (?={DATE.pattern})", "\n", en_texte(morceau).replace("’", "'"))
    brut = re.sub(r"(?m)^\s*1\) |^\s*[2-9]\) .*$", "", brut)  # sens numérotés : le premier est le prénom
    for ligne in brut.split("\n"):
        li = re.sub(r"\s*\[[\d*]+\]", "", ligne.strip())
        if DATE.match(li) and len(reste := DATE.sub("", li, count=1)) < 60 and not ORIGINE.match(reste):
            continue
        for _ in range(3):  # « (Prénom) (Date à préciser) … », dans un ordre ou dans l'autre
            li = ETIQUETTE_PRENOM.sub("", re.sub(rf"^{DATE.pattern}", "", li))
        li = re.sub(r"\((?:Date|Siècle) à préciser\)\s*:?\s*", "", li)
        li = re.sub(rf"(?<=: ){DATE.pattern}", "", li)
        li = re.sub(r"\s*\([^)]*(?:@|ũ|3[aiu])[^)]*\)", "", li)  # transcription technique de l'arabe
        li = re.sub(r" \([a-z]{2}\)", "", li)  # code de langue
        li = RENVOI.sub("", li).strip(" ;,")
        if AUTRE_ENTREE.match(li):
            continue
        if li := " ".join(p for p in PHRASES.split(li) if not HORS_SUJET.search(p)).strip(" .;,"):
            lignes.append(li)
    t = " ".join(li if li[-1] in "!?:" else li + "." for li in lignes)
    t = re.sub(r"\s+([,.)])", r"\1", re.sub(r"\(\s+", "(", t))
    t = re.sub(r"\(\s*\)", "", t).replace(", (", " (").replace("..", ".")
    t = premiere_phrase(re.sub(r"\s{2,}", " ", t).strip())
    t = re.sub(r"\b(en|dès|vers) \((\d{4})\)", r"\1 \2", t)
    # Élision que les modèles du Wiktionnaire ne font pas, et guillemets insécables
    t = re.sub(r"\b([dD])e (?=[AEIOUÉÈÊÎÔ]|Y[^aeiouaeéè]|H[ée]l[éeè]n)", r"\1'", t)
    t = re.sub(r'"([^"]+)"', r"«\1»", t).replace("….", "…")
    t = re.sub(r"«\s*", "«\u00a0", re.sub(r"\s*»", "\u00a0»", t))
    return t[:1].upper() + t[1:]


VIDE = re.compile(r"étymologie (?:manquante|incomplète|inconnue)|vous pouvez partager|erreur|modèle:|\{\{|\[\[|"
                  r"référence nécessaire|à vérifier|^étymologie obscure|(?:origine|étymologie) (?:discutée|incertaine|controversée)|Wikip|^voir |→|↑|<|>|ISBN|&|\\\\|:$|sujet à débat", re.I)
LIEN = re.compile(r"\b(?:variante|diminutif|dérivée?|doublet|composée?|contraction|féminin|féminisation|masculin|francisation|abréviation|"
                  r"apocope|aphérèse|hypocoristique|suffixe|pluriel|raccourcie?|référence|anagramme|équivalente?|croisement|forme (?:féminine|masculine|courte|savante|raccourcie|abrégée|populaire|ancienne|régionale))\b", re.I)


PORTEUR = re.compile(r"\b(?<!notamment le )(?:nom|surnom|prénom) (?:porté|cité|du |de la |de l'|d'une? )", re.I)


def renvoi(morceau: str) -> str | None:
    """« → voir François », et rien d'autre : l'article auquel le Wiktionnaire renvoie."""
    seul = re.fullmatch(r"(?:\([^)]*\)\s*)*(?:→ ?)?voir ([^\W\d_][^\s,.;()]*)\s*\.?", " ".join(en_texte(morceau).split()), re.I)
    return seul[1] if seul and seul[1][0].isupper() else None


def utile(texte: str, titre: str) -> bool:
    """Un sens, un lien avec un autre prénom, ou une vraie explication. « Du latin Blasius » n'apprend rien."""
    if VIDE.search(texte) or any(texte.count(o) != texte.count(f) for o, f in ("()", "[]", "«»")):
        return False
    if m := re.fullmatch(r"D(?:e |')([^\W\d_][\w-]+)\.", texte):  # « De Théodora. »
        return m[1][0].isupper() and normaliser(m[1]) != normaliser(titre)
    if len(texte) < 12:
        return False
    if re.search(r"signifi|«[^»]*\b[a-zà-ÿ]{2,}[^»]*»", texte):
        return True
    connus = {normaliser(titre), *re.split(r"[- ]", normaliser(titre))}
    autres = {normaliser(m) for m in re.findall(r"[^\W\d_]{3,}", re.sub(r"(^|[.:] )\w+'?", r"\1", texte)) if m[0].isupper()} - connus
    if "-" in titre and re.search(r"\bcomposé", texte, re.I):
        return False  # « Composé de Anne et de Marie »
    return bool(autres) and bool(LIEN.search(texte) or PORTEUR.search(texte)
                                or (len(texte.split()) >= 12 and not re.match(r"(?:pré)?nom ", texte, re.I)))


def choisir(titres: list[str], textes: dict[str, str]) -> tuple[str, str] | None:
    """Entre « Gérard » et « Gerard » : un sens d'abord, puis l'article accentué, puis le plus complet."""
    candidats = [(t, textes[t]) for t in titres if t in textes]
    if not candidats:
        return None
    return max(candidats, key=lambda c: ("«" in c[1], sum(ord(x) > 127 for x in c[0]), len(c[1])))


# Relecture à la main : lignes étrangères au prénom, et articles trop douteux pour être cités
RETRAITS = {
    "Adama": " Prénom mixte apparu en France dans la fin des années 1970, début 1980 avec la vague d'immigration africaine.",
    "Élisabeth": "(«\u00a0Élie\u00a0») et בית, beth («\u00a0maison\u00a0»)",
    "Félix": "Du latin felis («\u00a0chat\u00a0»).",
    "Ladislas": " ; pour la finale en -s",
    "Martial": ", fondamentalement, a le même sens",
    "Maximilien": " avec dissimilation des deux \\n\\ ;",
    "Salomé": ", à Salomon ; pour le sens",
    "Tancrède": ", formé des éléments germaniques danc («\u00a0pensée\u00a0»)(«\u00a0conseil\u00a0»)",
    "Tatiana": " qui donne régulièrement Tatienne en français, Fabienne",
}
ECARTES = {"Aiko", "Anaé", "Aurèle", "Auréle", "Aylan", "Bélinda", "Cédric", "Léa", "Lucas", "Madie", "Marie-Madeleine", "Marjolaine", "Maïly", "Ombeline", "Rebecca", "Rébecca", "Rémi", "Rémy", "Sam",
           "Sofia", "Xavier", "Ève"}


def assembler(titres: dict[str, list[str]], rendus: dict[str, str], graphies: dict[str, str]) -> dict[str, dict]:
    textes = {t: x for t, m in rendus.items()
              if t not in ECARTES and utile(x := nettoyer(m).replace(RETRAITS.get(t, "\0"), "").strip(), t)}
    prenoms = {}
    for cle, noms in sorted(titres.items()):
        # « Clément » a son article : celui de « Clement » parle du prénom anglais
        graphie = graphies.get(cle) or "-".join(m.capitalize() for m in cle.split("-"))
        noms = [graphie] if graphie in textes else noms
        # À défaut, un article qui dit seulement « voir François » : le texte et le nom de l'article cité
        cites = [c for t in noms if t in rendus and t not in ECARTES and (c := renvoi(rendus[t]))]
        if choix := choisir(noms, textes) or choisir(cites, textes):
            prenoms[cle] = {"article": choix[0], "texte": choix[1]}
    return prenoms


def main() -> None:
    options = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    options.add_argument("--collecte", action="store_true", help="interroge de nouveau l'API")
    if options.parse_args().collecte:
        for fichier in CACHE.glob("*.json"):
            fichier.unlink()
    if not (CACHE / "etymologies.json").exists():
        collecter()
    cache = json.loads((CACHE / "etymologies.json").read_text())

    graphies = json.loads((RACINE / "shared" / "graphies.json").read_text())
    prenoms = assembler(cache["titres"], cache["rendus"], graphies)
    SORTIE.write_text(json.dumps({
        "source": "Wiktionnaire, https://fr.wiktionary.org",
        "licence": "CC BY-SA 4.0, https://creativecommons.org/licenses/by-sa/4.0/deed.fr",
        "modifications": "Extraits de la section Étymologie : dates d'attestation, notes et renvois retirés.",
        "extraction": cache["date"],
        "prenoms": prenoms,
    }, ensure_ascii=False, indent=0) + "\n")
    print(f"✓ shared/etymologies.json : {len(prenoms)} prénoms, {SORTIE.stat().st_size // 1024} Ko")


if __name__ == "__main__":
    main()
