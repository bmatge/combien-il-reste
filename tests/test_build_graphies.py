import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))

from build_graphies import choisir, titre  # noqa: E402

CALENDRIER = {"ETIENNE": "Étienne", "GERARD": "Gèrard"}


def test_graphie_la_plus_donnee():
    assert choisir([("GÉRARD", 90), ("GERARD", 10)], CALENDRIER) == {"GERARD": "Gérard"}


def test_sans_accent_majoritaire_on_n_ajoute_rien():
    assert choisir([("KEVIN", 90), ("KÉVIN", 10)], CALENDRIER) == {}


def test_le_calendrier_complete_la_premiere_lettre():
    assert choisir([("ETIENNE", 90), ("JEAN-ETIENNE", 5)], CALENDRIER) == {
        "ETIENNE": "Étienne",
        "JEAN-ETIENNE": "Jean-Étienne",
    }


def test_titre():
    assert titre("JEAN-FRANÇOIS") == "Jean-François"
    assert titre("ÉLODIE") == "Élodie"
