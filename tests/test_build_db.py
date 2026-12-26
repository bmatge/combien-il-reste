"""Lecture d'une ligne du fichier des personnes décédées (scripts/build_db.py)."""

import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))

from build_db import extract_deces  # noqa: E402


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
