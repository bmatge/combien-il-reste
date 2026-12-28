"""Prénoms lus dans les noms de rues (scripts/build_annuaires.py)."""

import sys
from collections import Counter
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))
pytest.importorskip("duckdb")
from build_annuaires import joli, personnes  # noqa: E402

NAISSANCES = dict.fromkeys(
    ["VICTOR", "PAUL", "PIERRE", "MARIE", "JEAN", "JEAN-PIERRE", "MARTIN", "ROSE", "GERARD", "JACQUES", "LOU"], 5000)


@pytest.mark.parametrize("voie, attendu", [
    ("Rue Victor Hugo", ["VICTOR"]),
    ("Avenue du Docteur Paul Gachet", ["PAUL"]),
    ("Rue Pierre et Marie Curie", ["PIERRE", "MARIE"]),
    ("rue Jean Pierre Timbaud", ["JEAN-PIERRE"]),
    ("Rue Paul Jacques Bonzon", ["PAUL"]),
    ("Rue Gérard de Nerval", ["GERARD"]),
    ("Chemin de Saint-Martin", ["MARTIN"]),
    ("Rue Martin Luther King", ["MARTIN"]),
    ("Rue du Martin Pêcheur", []),
    ("Rue de la Rose Blanche", []),
    ("Chemin Pierre Levée", []),
    ("Rue Lou Cantou", []),
    ("Rue Victor", []),
    ("Rue du Moulin", []),
    ("Pierre Blanche", []),
])
def test_personnes(voie: str, attendu: list[str]) -> None:
    assert personnes(voie, NAISSANCES)[0] == attendu


def test_joli() -> None:
    assert joli(Counter({"LEO FERRE": 3, "Leo Ferre": 5, "Léo Ferré": 4}), "LEO") == "Léo Ferré"
    assert joli(Counter({"Odilon Redon": 20, "Odilon Rédon": 1}), "ODILON") == "Odilon Redon"
    assert joli(Counter({"Jean pierre Timbaud": 1}), "JEAN-PIERRE") == "Jean-Pierre Timbaud"
    assert joli(Counter({"Jeanne D' Arc": 1}), "JEANNE") == "Jeanne d'Arc"
    assert joli(Counter({"Napoléon Iii": 1}), "NAPOLEON") == "Napoléon III"
