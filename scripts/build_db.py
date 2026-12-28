#!/usr/bin/env python3
"""
build_db.py — Construit la base SQLite prenoms.db à partir des 4 sources.

Usage: python scripts/build_db.py

Tables créées:
  - naissances (prenom, sexe, annee, nombre)
  - mortalite (annee, sexe, age, quotient)
  - deces_par_an (prenom, annee_deces, nombre, somme_ages)
  - deces_par_age (prenom, age_deces, nombre)
  - deces_tous (prenom, annee_deces, nombre) : nés en France ou ailleurs, depuis 2020
  - elus (prenom, niveau, nombre) : mandats, par niveau
  - elus_personnes (prenom, nombre) : personnes, quel que soit leur nombre de mandats
  - regions (prenom, taux, departement, rapport)
  - celebrites (prenom, nom_complet, categorie, annee_naissance, annee_deces, age_deces, image)
"""

import glob
import os
import sys
import sqlite3
from collections import Counter
from concurrent.futures import ProcessPoolExecutor
import pandas as pd
import numpy as np
from pathlib import Path

import regions
from deces import lire_deces, ne_en_france, normalize_prenom

DATA_DIR = Path(__file__).resolve().parent.parent / "data"
DB_PATH = Path(__file__).resolve().parent.parent / "data" / "prenoms.db"
CURRENT_YEAR = 2026
DEBUT_DECES_TOUS = 2020


def create_tables(conn):
    """Create all tables with indexes."""
    conn.executescript("""
        DROP TABLE IF EXISTS naissances;
        DROP TABLE IF EXISTS mortalite;
        DROP TABLE IF EXISTS deces_par_an;
        DROP TABLE IF EXISTS deces_par_age;
        DROP TABLE IF EXISTS deces_tous;
        DROP TABLE IF EXISTS elus;
        DROP TABLE IF EXISTS elus_personnes;
        DROP TABLE IF EXISTS regions;
        DROP TABLE IF EXISTS meta;

        CREATE TABLE naissances (
            prenom TEXT NOT NULL,
            sexe TEXT NOT NULL,
            annee INTEGER NOT NULL,
            nombre INTEGER NOT NULL
        );

        CREATE TABLE mortalite (
            annee INTEGER NOT NULL,
            sexe TEXT NOT NULL,
            age INTEGER NOT NULL,
            quotient REAL NOT NULL
        );

        CREATE TABLE deces_par_an (
            prenom TEXT NOT NULL,
            annee_deces INTEGER NOT NULL,
            nombre INTEGER NOT NULL,
            somme_ages REAL NOT NULL
        );

        CREATE TABLE regions (
            prenom TEXT PRIMARY KEY,
            taux INTEGER NOT NULL,
            departement TEXT NOT NULL,
            rapport REAL NOT NULL
        );

        CREATE TABLE deces_tous (
            prenom TEXT NOT NULL,
            annee_deces INTEGER NOT NULL,
            nombre INTEGER NOT NULL
        );

        CREATE TABLE deces_par_age (
            prenom TEXT NOT NULL,
            age_deces INTEGER NOT NULL,
            nombre INTEGER NOT NULL
        );

        CREATE TABLE elus (
            prenom TEXT NOT NULL,
            niveau TEXT NOT NULL,
            nombre INTEGER NOT NULL
        );

        CREATE TABLE elus_personnes (
            prenom TEXT PRIMARY KEY,
            nombre INTEGER NOT NULL
        );

        CREATE TABLE celebrites (
            prenom TEXT NOT NULL,
            nom_complet TEXT NOT NULL,
            categorie TEXT,
            annee_naissance INTEGER,
            annee_deces INTEGER,
            age_deces INTEGER,
            image TEXT
        );

        CREATE TABLE meta (
            key TEXT PRIMARY KEY,
            value TEXT
        );
    """)


def create_indexes(conn):
    """Create indexes after bulk insert for performance."""
    print("📊 Création des index...")
    conn.executescript("""
        CREATE INDEX idx_naissances_prenom ON naissances(prenom);
        CREATE INDEX idx_deces_par_an_prenom ON deces_par_an(prenom);
        CREATE INDEX idx_deces_par_age_prenom ON deces_par_age(prenom);
        CREATE INDEX idx_elus_prenom ON elus(prenom);
        CREATE INDEX idx_celebrites_prenom ON celebrites(prenom);
    """)


def load_naissances(conn):
    """Source A — Prénoms depuis 1900."""
    print("📊 [A] Chargement des naissances...")
    path = max(DATA_DIR.glob("prenoms-*-nat.csv"))  # dernière édition téléchargée
    print(f"   {path.name}")

    # « NA » est un prénom, pas une valeur manquante
    df = pd.read_csv(path, sep=";", dtype=str, keep_default_na=False)
    df.columns = [c.strip().lower() for c in df.columns]
    col_map = {
        "preusuel": "prenom", "prenom": "prenom",
        "sexe": "sexe",
        "annais": "annee", "periode": "annee",
        "nombre": "nombre", "valeur": "nombre",
    }
    df = df.rename(columns={k: v for k, v in col_map.items() if k in df.columns})

    df = df[df["prenom"] != "_PRENOMS_RARES_"]
    df = df[df["annee"] != "XXXX"]
    df["nombre"] = pd.to_numeric(df["nombre"], errors="coerce").fillna(0).astype(int)
    df["annee"] = df["annee"].astype(int)
    df["prenom"] = df["prenom"].apply(normalize_prenom)
    df["sexe"] = df["sexe"].astype(str).str.strip()

    # Aggregate duplicates after normalization (e.g. GÉRARD + GERARD)
    df = df.groupby(["prenom", "sexe", "annee"])["nombre"].sum().reset_index()

    rows = list(df[["prenom", "sexe", "annee", "nombre"]].itertuples(index=False, name=None))
    conn.executemany("INSERT INTO naissances VALUES (?,?,?,?)", rows)

    n_prenoms = df["prenom"].nunique()
    print(f"   {len(rows)} lignes, {n_prenoms} prénoms")
    return set(df["prenom"].unique())


def lire_quotients(path: Path) -> dict[str, pd.DataFrame]:
    """Quotients de mortalité par sexe : une ligne par année, une colonne par âge (0 à 100).

    L'âge est celui atteint dans l'année : la génération née en B a l'âge A en B + A.
    France entière depuis 1994, métropole avant. Les années non publiées (guerres,
    1938) et les âges 99 et 100 des années 1930 sont interpolés entre années voisines.
    """
    out = {}
    for sexe, nom in (("1", "Hommes"), ("2", "Femmes")):
        annees = {}
        # La plus précise en dernier : elle remplace la précédente
        for feuille in (f"FM-{nom}-Histo", f"FM-{nom}", f"FR-{nom}"):
            df = pd.read_excel(path, sheet_name=feuille, header=None)
            for ligne in df.itertuples(index=False):
                annee = str(ligne[0])[:4]  # « 2025 (p) » : provisoire
                if annee.isdigit():
                    annees[int(annee)] = pd.to_numeric(pd.Series(ligne[1:102]), errors="coerce") / 100_000
        table = pd.DataFrame(annees).T.sort_index()
        table = table.reindex(range(table.index.min(), table.index.max() + 1))
        table = table.interpolate(limit_direction="both")
        if table.shape[1] != 101 or table.isna().any().any() or table.index.max() != CURRENT_YEAR - 1:
            raise ValueError(f"Quotients de mortalité inattendus ({nom}) : {table.shape}, {table.index.max()}")
        out[sexe] = table
    return out


def load_mortalite(conn):
    """Source C — Quotients de mortalité par sexe et âge, 1901-2025 (Insee)."""
    print("📊 [C] Chargement des quotients de mortalité...")
    rows = [
        (int(annee), sexe, int(age), float(q))
        for sexe, table in lire_quotients(DATA_DIR / "quotients_mortalite.xlsx").items()
        for annee, ligne in table.iterrows()
        for age, q in ligne.items()
    ]
    conn.executemany("INSERT INTO mortalite VALUES (?,?,?,?)", rows)
    print(f"   {len(rows)} quotients")


def compter_deces(path: str) -> tuple[dict, dict, dict, int]:
    """Agrège un fichier annuel : décès par (prénom, année), par (prénom, âge), total.

    `tous` compte aussi les personnes nées à l'étranger : il sert à dire ce que les
    autres chiffres ne couvrent pas.
    """
    par_an = {}   # (prenom, annee_deces) -> (nombre, somme_ages)
    par_age = {}  # (prenom, age) -> nombre
    tous = {}     # (prenom, annee_deces) -> nombre
    total = 0
    with open(path, "r", encoding="utf-8", errors="replace") as f:
        for line in f:
            rec = lire_deces(line)
            if rec is None:
                continue
            prenom, annee_nais, annee_deces = rec.prenom, rec.annee_naissance, rec.annee_deces
            age = annee_deces - annee_nais
            if age < 0 or age > 130:
                continue
            if annee_deces >= DEBUT_DECES_TOUS:
                tous[(prenom, annee_deces)] = tous.get((prenom, annee_deces), 0) + 1
            # Même champ que les naissances : les personnes nées en France
            if not ne_en_france(rec.lieu_naissance):
                continue
            total += 1
            n, s = par_an.get((prenom, annee_deces), (0, 0))
            par_an[(prenom, annee_deces)] = (n + 1, s + age)
            par_age[(prenom, age)] = par_age.get((prenom, age), 0) + 1
    return par_an, par_age, tous, total


def load_deces(conn):
    """Source B — Fichier des personnes décédées (1970-2025), nées en France."""
    print("📊 [B] Chargement des décès...")
    # Fichiers annuels seulement (deces-AAAA.txt), pas les mensuels ni trimestriels
    files = [
        p for p in sorted(glob.glob(str(DATA_DIR / "deces" / "deces-*.txt")))
        if Path(p).stem.removeprefix("deces-").isdigit()
    ]
    if not files:
        print("   ⚠️  Aucun fichier trouvé")
        return

    deces_par_an = {}
    deces_par_age = {}
    deces_tous = {}
    total_records = 0
    # Un fichier par processus, en laissant deux cœurs libres
    workers = max(1, (os.cpu_count() or 1) - 2)
    with ProcessPoolExecutor(max_workers=workers) as pool:
        for path, (par_an, par_age, tous, total) in zip(files, pool.map(compter_deces, files)):
            print(f"   {os.path.basename(path)} : {total:,}")
            total_records += total
            for k, (n, s) in par_an.items():
                n0, s0 = deces_par_an.get(k, (0, 0))
                deces_par_an[k] = (n0 + n, s0 + s)
            for k, n in par_age.items():
                deces_par_age[k] = deces_par_age.get(k, 0) + n
            for k, n in tous.items():
                deces_tous[k] = deces_tous.get(k, 0) + n

    print(f"   {total_records:,} décès traités")

    rows_an = [(k[0], k[1], v[0], v[1]) for k, v in deces_par_an.items()]
    conn.executemany("INSERT INTO deces_par_an VALUES (?,?,?,?)", rows_an)
    print(f"   {len(rows_an):,} lignes dans deces_par_an")

    conn.executemany("INSERT INTO deces_tous VALUES (?,?,?)", [(*k, n) for k, n in deces_tous.items()])
    print(f"   {len(deces_tous):,} lignes dans deces_tous")

    rows_age = [(k[0], k[1], v) for k, v in deces_par_age.items()]
    conn.executemany("INSERT INTO deces_par_age VALUES (?,?,?)", rows_age)
    print(f"   {len(rows_age):,} lignes dans deces_par_age")


RNE_FICHIERS = {
    "municipal": ["cm.csv", "maires.csv"],
    "intercommunal": ["epci.csv"],
    "departemental": ["cd.csv"],
    "regional": ["cr.csv"],
    "national": ["deputes.csv", "senateurs.csv"],
    "europeen": ["europeens.csv"],
}


def compter_elus(dossier: Path) -> tuple[Counter, Counter]:
    """Élus par (prénom, niveau), et personnes par prénom.

    Une personne peut figurer dans plusieurs fichiers : presque tous les maires sont
    aussi dans celui des conseillers municipaux. Nom, prénom et date de naissance l'identifient.
    """
    mandats: Counter = Counter()
    personnes: set[tuple[str, str, str]] = set()
    for niveau, fichiers in RNE_FICHIERS.items():
        deja: set[tuple[str, str, str]] = set()  # un maire est aussi conseiller municipal
        for nom_fichier in fichiers:
            path = dossier / nom_fichier
            if not path.exists():
                print(f"   ⚠️  {nom_fichier} non trouvé")
                continue
            df = pd.read_csv(path, sep=";", dtype=str, encoding="utf-8", on_bad_lines="skip", keep_default_na=False)
            colonnes = df[["Nom de l'élu", "Prénom de l'élu", "Date de naissance"]]
            for nom, prenom_brut, naissance in colonnes.itertuples(index=False, name=None):
                prenom = normalize_prenom(prenom_brut)
                if prenom:
                    personne = (normalize_prenom(nom), prenom, naissance.strip())
                    mandats[(prenom, niveau)] += personne not in deja
                    deja.add(personne)
            personnes |= deja
            print(f"   {nom_fichier}: {len(df)} mandats")
    return mandats, Counter(prenom for _, prenom, _ in personnes)


def load_elus(conn):
    """Source D — Répertoire national des élus."""
    print("📊 [D] Chargement du RNE...")
    mandats, personnes = compter_elus(DATA_DIR / "rne")
    conn.executemany("INSERT INTO elus VALUES (?,?,?)", [(*cle, n) for cle, n in mandats.items()])
    conn.executemany("INSERT INTO elus_personnes VALUES (?,?)", personnes.items())
    total = sum(personnes.values())
    print(f"   {total:,} élus, {sum(mandats.values()):,} mandats")
    conn.execute("INSERT OR REPLACE INTO meta VALUES ('total_elus', ?)", (str(total),))


def load_celebrites(conn):
    """Personnalités françaises décédées."""
    print("📊 [E] Chargement des célébrités...")
    import csv

    # Mapping pluriel → (masculin singulier, féminin singulier)
    CATEGORIE_MAP = {
        "Acteurs":                      ("Acteur", "Actrice"),
        "Chanteurs":                    ("Chanteur", "Chanteuse"),
        "Responsables politiques":      ("Homme politique", "Femme politique"),
        "Sportifs":                     ("Sportif", "Sportive"),
        "Écrivains":                    ("Écrivain", "Écrivaine"),
        "Réalisateurs":                 ("Réalisateur", "Réalisatrice"),
        "Journalistes":                 ("Journaliste", "Journaliste"),
        "Animateurs":                   ("Animateur", "Animatrice"),
        "Personnalités d'affaires":     ("Homme d'affaires", "Femme d'affaires"),
        "Dessinateurs":                 ("Dessinateur", "Dessinatrice"),
        "Musiciens":                    ("Musicien", "Musicienne"),
        "Compositeurs":                 ("Compositeur", "Compositrice"),
        "Humoristes":                   ("Humoriste", "Humoriste"),
        "Producteurs":                  ("Producteur", "Productrice"),
        "Créateurs de mode":            ("Créateur de mode", "Créatrice de mode"),
        "Scientifiques":                ("Scientifique", "Scientifique"),
        "Cuisiniers":                   ("Cuisinier", "Cuisinière"),
        "Religieux":                    ("Religieux", "Religieuse"),
        "Éditeurs":                     ("Éditeur", "Éditrice"),
        "Danseurs":                     ("Danseur", "Danseuse"),
        "Noblesse et royautés":         ("Noble", "Noble"),
        "Médecins":                     ("Médecin", "Médecin"),
        "Ingénieurs":                   ("Ingénieur", "Ingénieure"),
        "Criminels":                    ("Criminel", "Criminelle"),
        "Avocats":                      ("Avocat", "Avocate"),
        "Astronautes":                  ("Astronaute", "Astronaute"),
        "Syndicalistes":                ("Syndicaliste", "Syndicaliste"),
        "Premières dames":              ("Première dame", "Première dame"),
        "Chefs d'orchestre":            ("Chef d'orchestre", "Cheffe d'orchestre"),
        "Architectes":                  ("Architecte", "Architecte"),
        "Photographes":                 ("Photographe", "Photographe"),
        "Militaires":                   ("Militaire", "Militaire"),
        "Inventeurs":                   ("Inventeur", "Inventrice"),
        "Scénaristes":                  ("Scénariste", "Scénariste"),
        "Sculpteurs":                   ("Sculpteur", "Sculptrice"),
        "Philosophes":                  ("Philosophe", "Philosophe"),
        "Peintres":                     ("Peintre", "Peintre"),
        "Mannequins":                   ("Mannequin", "Mannequin"),
        "Economistes":                  ("Économiste", "Économiste"),
        "Personnalités des réseaux sociaux": ("Influenceur", "Influenceuse"),
        "Milliardaires":                ("Milliardaire", "Milliardaire"),
        "Metteurs en scène":            ("Metteur en scène", "Metteuse en scène"),
        "Marques de fondateurs":        ("Fondateur", "Fondatrice"),
        "Magiciens":                    ("Magicien", "Magicienne"),
        "Joueurs d'échecs":             ("Joueur d'échecs", "Joueuse d'échecs"),
        "Historiens":                   ("Historien", "Historienne"),
        "Développeurs":                 ("Développeur", "Développeuse"),
        "Aviateurs":                    ("Aviateur", "Aviatrice"),
        "Divers":                       ("Personnalité", "Personnalité"),
    }

    # Build sex lookup from naissances table
    sexe_par_prenom = {}
    if table_exists(conn, "naissances"):
        rows_sex = conn.execute(
            "SELECT prenom, sexe, SUM(nombre) as n FROM naissances GROUP BY prenom, sexe"
        ).fetchall()
        prenom_sex_counts = {}
        for prenom, sexe, n in rows_sex:
            if prenom not in prenom_sex_counts:
                prenom_sex_counts[prenom] = {}
            prenom_sex_counts[prenom][sexe] = n
        for prenom, counts in prenom_sex_counts.items():
            h = counts.get("1", 0)
            f = counts.get("2", 0)
            sexe_par_prenom[prenom] = "F" if f > h else "M"

    path = DATA_DIR / "celebrities" / "personnalites_francaises_decedees_2000_2026.csv"
    if not path.exists():
        print("   ⚠️  Fichier célébrités non trouvé")
        return

    rows = []
    with open(path, encoding="utf-8-sig") as f:
        reader = csv.DictReader(f, delimiter=";")
        for row in reader:
            prenom_raw = row.get("Prénom", "").strip()
            nom = row.get("Nom", "").strip()
            if not prenom_raw or not nom:
                continue

            prenom = normalize_prenom(prenom_raw)
            nom_complet = f"{prenom_raw} {nom}"
            cat_pluriel = row.get("Catégorie", "").strip()
            image = row.get("Fichier image", "").strip() or None

            # Resolve gendered singular category
            sexe = sexe_par_prenom.get(prenom, "M")
            cat_pair = CATEGORIE_MAP.get(cat_pluriel)
            if cat_pair:
                categorie = cat_pair[1] if sexe == "F" else cat_pair[0]
            else:
                categorie = cat_pluriel  # fallback

            try:
                annee_naissance = int(row.get("Année de naissance", 0))
            except (ValueError, TypeError):
                annee_naissance = None
            try:
                age = int(row.get("Âge", 0))
            except (ValueError, TypeError):
                age = None

            date_deces = row.get("Date de décès", "")
            try:
                parts = date_deces.split("/")
                annee_deces = int(parts[2]) if len(parts) == 3 else None
            except (ValueError, TypeError, IndexError):
                annee_deces = None

            rows.append((prenom, nom_complet, categorie, annee_naissance, annee_deces, age, image))

    conn.executemany("INSERT INTO celebrites VALUES (?,?,?,?,?,?,?)", rows)
    print(f"   {len(rows)} personnalités chargées")


def store_meta(conn):
    """Store metadata."""
    conn.execute("INSERT OR REPLACE INTO meta VALUES ('current_year', ?)", (str(CURRENT_YEAR),))
    conn.execute("INSERT OR REPLACE INTO meta VALUES ('build_date', datetime('now'))")


def load_regions(conn):
    """Naissances par département (Insee) : taux de régionalité. Après les naissances."""
    print("🗺️  Régionalité...")
    fichiers = sorted(DATA_DIR.glob("prenoms-*-dpt.zip"))
    if not fichiers:
        print("   ⚠️  Aucun fichier trouvé")
        return
    nationales = dict(conn.execute("SELECT prenom, SUM(nombre) FROM naissances GROUP BY prenom"))
    lignes = regions.calculer(regions.lire(fichiers[-1]), nationales)
    conn.executemany("INSERT INTO regions VALUES (?,?,?,?)", lignes)
    print(f"   {len(lignes):,} prénoms")


ALL_STEPS = ["naissances", "mortalite", "deces", "elus", "celebrites", "regions"]


def table_exists(conn, name):
    r = conn.execute("SELECT COUNT(*) FROM sqlite_master WHERE type='table' AND name=?", (name,)).fetchone()
    return r[0] > 0


def rebuild_table(conn, table_name):
    """Drop and recreate a single table."""
    # Map table names to their CREATE statements
    creates = {
        "naissances": """CREATE TABLE IF NOT EXISTS naissances (
            prenom TEXT NOT NULL, sexe TEXT NOT NULL, annee INTEGER NOT NULL, nombre INTEGER NOT NULL)""",
        "mortalite": """CREATE TABLE IF NOT EXISTS mortalite (
            annee INTEGER NOT NULL, sexe TEXT NOT NULL, age INTEGER NOT NULL, quotient REAL NOT NULL)""",
        "deces_par_an": """CREATE TABLE IF NOT EXISTS deces_par_an (
            prenom TEXT NOT NULL, annee_deces INTEGER NOT NULL, nombre INTEGER NOT NULL, somme_ages REAL NOT NULL)""",
        "deces_par_age": """CREATE TABLE IF NOT EXISTS deces_par_age (
            prenom TEXT NOT NULL, age_deces INTEGER NOT NULL, nombre INTEGER NOT NULL)""",
        "deces_tous": """CREATE TABLE IF NOT EXISTS deces_tous (
            prenom TEXT NOT NULL, annee_deces INTEGER NOT NULL, nombre INTEGER NOT NULL)""",
        "regions": """CREATE TABLE IF NOT EXISTS regions (
            prenom TEXT PRIMARY KEY, taux INTEGER NOT NULL, departement TEXT NOT NULL, rapport REAL NOT NULL)""",
        "elus": """CREATE TABLE IF NOT EXISTS elus (
            prenom TEXT NOT NULL, niveau TEXT NOT NULL, nombre INTEGER NOT NULL)""",
        "elus_personnes": """CREATE TABLE IF NOT EXISTS elus_personnes (
            prenom TEXT PRIMARY KEY, nombre INTEGER NOT NULL)""",
        "celebrites": """CREATE TABLE IF NOT EXISTS celebrites (
            prenom TEXT NOT NULL, nom_complet TEXT NOT NULL, categorie TEXT,
            annee_naissance INTEGER, annee_deces INTEGER, age_deces INTEGER, image TEXT)""",
        "meta": """CREATE TABLE IF NOT EXISTS meta (key TEXT PRIMARY KEY, value TEXT)""",
    }

    # Which tables to drop per step
    step_tables = {
        "naissances": ["naissances"],
        "mortalite": ["mortalite"],
        "deces": ["deces_par_an", "deces_par_age", "deces_tous"],
        "elus": ["elus", "elus_personnes"],
        "celebrites": ["celebrites"],
        "regions": ["regions"],
    }

    for t in step_tables.get(table_name, [table_name]):
        conn.execute(f"DROP TABLE IF EXISTS {t}")
        if t in creates:
            conn.execute(creates[t])

    # Ensure meta table always exists
    conn.execute(creates["meta"])


def main():
    import argparse
    parser = argparse.ArgumentParser(description="Build prenoms.db")
    parser.add_argument("steps", nargs="*", default=[],
                        help=f"Steps to rebuild: {', '.join(ALL_STEPS)} (default: all, or only missing)")
    parser.add_argument("--full", action="store_true", help="Full rebuild from scratch")
    args = parser.parse_args()

    print("=" * 60)
    print("🏗️  build_db.py — Construction de prenoms.db")
    print("=" * 60)

    if args.full and DB_PATH.exists():
        DB_PATH.unlink()
        print("   Full rebuild demandé, base supprimée")

    conn = sqlite3.connect(str(DB_PATH))
    conn.execute("PRAGMA journal_mode=WAL")
    conn.execute("PRAGMA synchronous=OFF")

    # Determine what to build
    if args.steps:
        steps = args.steps
        print(f"   Rebuild partiel : {', '.join(steps)}")
    elif not DB_PATH.exists() or args.full:
        steps = ALL_STEPS
        print("   Full build")
    else:
        # Only build missing tables
        check = {
            "naissances": "naissances",
            "mortalite": "mortalite",
            "deces": "deces_par_an",
            "elus": "elus",
            "celebrites": "celebrites",
            "regions": "regions",
        }
        steps = [s for s, t in check.items() if not table_exists(conn, t)]
        if not steps:
            print("   Toutes les tables existent déjà. Utilisez --full ou spécifiez des étapes.")
            conn.close()
            return
        print(f"   Tables manquantes : {', '.join(steps)}")

    # Execute requested steps
    if "naissances" in steps:
        rebuild_table(conn, "naissances")
        load_naissances(conn)
        conn.commit()

    if "mortalite" in steps:
        rebuild_table(conn, "mortalite")
        load_mortalite(conn)
        conn.commit()

    if "deces" in steps:
        rebuild_table(conn, "deces")
        load_deces(conn)
        conn.commit()

    if "elus" in steps:
        rebuild_table(conn, "elus")
        load_elus(conn)
        conn.commit()

    if "celebrites" in steps:
        rebuild_table(conn, "celebrites")
        load_celebrites(conn)
        conn.commit()

    if "regions" in steps:
        rebuild_table(conn, "regions")
        load_regions(conn)
        conn.commit()

    store_meta(conn)

    # Recreate indexes for rebuilt tables
    index_map = {
        "naissances": "CREATE INDEX IF NOT EXISTS idx_naissances_prenom ON naissances(prenom)",
        "deces": "CREATE INDEX IF NOT EXISTS idx_deces_par_an_prenom ON deces_par_an(prenom); CREATE INDEX IF NOT EXISTS idx_deces_par_age_prenom ON deces_par_age(prenom)",
        "elus": "CREATE INDEX IF NOT EXISTS idx_elus_prenom ON elus(prenom)",
        "celebrites": "CREATE INDEX IF NOT EXISTS idx_celebrites_prenom ON celebrites(prenom)",
    }
    for step in steps:
        if step in index_map:
            conn.executescript(index_map[step])

    conn.execute("ANALYZE")
    conn.commit()

    # Switch out of WAL mode so the DB is a single file (no -shm/-wal)
    try:
        conn.execute("PRAGMA journal_mode=DELETE")
        conn.execute("VACUUM")
        conn.commit()
    except sqlite3.OperationalError as e:
        print(f"   ⚠️  VACUUM skippé ({e}) — relancer sans l'API pour compacter")

    conn.close()

    size_mb = DB_PATH.stat().st_size / (1024 * 1024)
    print(f"\n✅ Base : {DB_PATH} ({size_mb:.1f} MB)")


if __name__ == "__main__":
    main()
