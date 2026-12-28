"""Lecture des fichiers bruts : décès (scripts/deces.py), élus et naissances (scripts/build_db.py)."""

import sqlite3
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))

import build_db  # noqa: E402
from deces import extract_deces  # noqa: E402


def ligne(prenoms: str, naissance: str = "19400512", deces: str = "20241103") -> str:
    """Construit une ligne à largeur fixe avec un nom fictif."""
    debut = f"DUPONT*{prenoms}/".ljust(80) + "1" + naissance + "75056"
    return debut.ljust(154) + deces + "75056" + "1".ljust(9)


@pytest.mark.parametrize(
    ("prenoms", "attendu"),
    [
        ("JEAN PIERRE", "JEAN"),  # deux prénoms distincts : ne pas recoller (#9)
        ("MARIE LOUISE JEANNE", "MARIE"),
        ("JEAN-PIERRE MARIE", "JEAN-PIERRE"),
        ("GÉRARD", "GERARD"),
        ("MARIE-FRANCE-ANNE", "MARIE-FRANCE-ANNE"),
    ],
)
def test_premier_prenom_tel_qu_ecrit(prenoms: str, attendu: str) -> None:
    assert extract_deces(ligne(prenoms)) == (attendu, 1940, 2024)


def test_date_partielle_acceptee() -> None:
    assert extract_deces(ligne("YVETTE", naissance="19400000")) == ("YVETTE", 1940, 2024)


@pytest.mark.parametrize(
    "brute",
    ["", "DUPONT*JEAN/", ligne(""), ligne("JEAN", naissance="00000000"), ligne("J3AN")],
)
def test_lignes_rejetees(brute: str) -> None:
    assert extract_deces(brute) is None


ENTETE_RNE = "Nom de l'élu;Prénom de l'élu;Date de naissance\n"


def test_un_elu_compte_une_fois_par_niveau(tmp_path: Path) -> None:
    (tmp_path / "cm.csv").write_text(
        ENTETE_RNE + "DUPONT;Gérard;01/02/1950\nDUPONT;Gérard;03/04/1960\nMARTIN;Na;05/06/1970\n", encoding="utf-8"
    )
    (tmp_path / "maires.csv").write_text(ENTETE_RNE + "DUPONT;Gérard;01/02/1950\n", encoding="utf-8")
    mandats, personnes = build_db.compter_elus(tmp_path)
    assert mandats[("GERARD", "municipal")] == 2, "le maire est aussi conseiller"
    assert personnes == {"GERARD": 2, "NA": 1}


def test_na_est_un_prenom(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    (tmp_path / "prenoms-2025-nat.csv").write_text(
        "sexe;preusuel;annais;nombre\n2;NA;2003;5\n2;YVETTE;1930;10\n", encoding="utf-8"
    )
    monkeypatch.setattr(build_db, "DATA_DIR", tmp_path)
    conn = sqlite3.connect(":memory:")
    build_db.create_tables(conn)
    build_db.load_naissances(conn)
    assert conn.execute("SELECT nombre FROM naissances WHERE prenom = 'NA'").fetchall() == [(5,)]
