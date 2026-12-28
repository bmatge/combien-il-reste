"""Taux de régionalité : cas construits à la main."""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))

from regions import calculer  # noqa: E402

DEPS = ("29", "59", "75", "13")


def base() -> dict:
    # Fond : 100 000 naissances par département et par an
    return {"FOND": {(a, d): 100_000 for a in (1990, 2000) for d in DEPS}}


def test_national_local_et_ecartes() -> None:
    n = base()
    n["PARTOUT"] = {(1990, d): 500 for d in DEPS}
    n["BRETON"] = {(1990, "29"): 2000}
    n["RARE"] = {(1990, "29"): 400}
    n["TROUE"] = {(1990, "29"): 2000}
    n["PRESQUE"] = {(1990, "29"): 1790}
    n["PUBLIE"] = {(1990, "29"): 1800}
    nationales = {"PARTOUT": 2000, "BRETON": 2000, "RARE": 400, "TROUE": 5000, "PRESQUE": 2000, "PUBLIE": 2000}
    r = {x.prenom: x for x in calculer(n, nationales)}

    assert r["PARTOUT"].taux == 0
    # Tout dans un département qui pèse un quart : trois quarts à déplacer
    assert 73 <= r["BRETON"].taux <= 76
    assert r["BRETON"].departement == "29"
    assert 3.8 <= r["BRETON"].rapport <= 4.0
    assert "RARE" not in r, "sous l'effectif minimal"
    assert "TROUE" not in r, "trop de naissances non publiées"
    assert "PRESQUE" not in r, "sous 90 % de naissances publiées"
    assert "PUBLIE" in r


def test_suit_la_population_des_annees_du_prenom() -> None:
    """Un prénom donné quand le Nord pesait plus n'est pas pour autant du Nord."""
    n = {"FOND": {(1900, "59"): 90_000, (1900, "75"): 10_000, (2000, "59"): 10_000, (2000, "75"): 90_000}}
    n["ANCIEN"] = {(1900, "59"): 9_000, (1900, "75"): 1_000}
    (ancien,) = [x for x in calculer(n, {"ANCIEN": 10_000}) if x.prenom == "ANCIEN"]
    assert ancien.taux == 0
