"""Agrégation mensuelle (scripts/build_veille.py), sans réseau."""

import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))

import build_veille as v  # noqa: E402

CONNUS = {"GERARD", "LOUISE", "JEAN", "ABD'ALLAH"}


def ligne(prenoms: str, sexe: str = "1", lieu: str = "75056", acte: str = "12", deces: str = "20261003") -> str:
    debut = f"DUPONT*{prenoms}/".ljust(80) + sexe + "19400512" + lieu
    return (debut.ljust(154) + deces + "69123" + acte.ljust(9)).ljust(198)


@pytest.mark.parametrize(
    ("code", "attendu"),
    [
        ("75056", True), ("2A004", True), ("97411", True), ("97608", True),
        ("99352", False), ("91352", False), ("91345", True), ("98514", False), ("98735", False), ("97502", False), ("97801", False), ("", False),
    ],
)
def test_champ_du_fichier_des_prenoms(code: str, attendu: bool) -> None:
    assert v.ne_en_france(code) is attendu


def test_chaque_ligne_est_classee_une_fois() -> None:
    lignes = [
        ligne("GÉRARD PAUL"), ligne("GERARD"), ligne("LOUISE", "2"), ligne("JEAN PIERRE"), ligne("ABD'ALLAH"),
        ligne("GERARD", lieu="99350"), ligne("GERARD", acte="777"), ligne("ZORGLUB"), ligne(""), "tronquée",
    ]
    b = v.compter(lignes, CONNUS, {("20261003", "69123", "777")})
    assert b.deces == {("GERARD", "1"): 2, ("LOUISE", "2"): 1, ("JEAN", "1"): 1, ("ABD'ALLAH", "1"): 1}
    assert (b.hors_champ, b.oppositions, b.hors_liste, b.rejetes) == (1, 1, 1, 2)
    assert b.retenus + b.hors_champ + b.oppositions + b.hors_liste + b.rejetes == b.lignes == 10


def test_estimation_et_prenom_absent_de_la_derniere_annee() -> None:
    b = v.compter([ligne("GERARD")] * 3, CONNUS, set())
    p = v.Prenoms(CONNUS, {2024: {("GERARD", "1"): 5}, 2025: {("LOUISE", "2"): 1200}})
    r = v.assembler("2026-10", b, p, {"2026-10": 50_000}, {2024: 660_000, 2025: 600_000}, True)
    assert r["annee_prenoms"] == 2025
    assert r["prenoms"] == {"GERARD": {"1": [3, None]}, "LOUISE": {"2": [0, 100.0]}}


def test_annee_publiee_remplace_l_estimation() -> None:
    p = v.Prenoms(CONNUS, {2024: {("GERARD", "1"): 12}, 2025: {}})
    r = v.assembler("2024-03", v.Bilan(), p, {"2024-03": 50}, {2024: 600, 2025: 500}, False)
    assert (r["annee_prenoms"], r["prenoms"]) == (2024, {"GERARD": {"1": [0, 1.0]}})


@pytest.mark.parametrize(("precedent", "ok"), [(None, True), (100, True), (72, True), (71, False), (167, False)])
def test_ecart_avec_le_mois_precedent(precedent: int | None, ok: bool) -> None:
    b = v.compter([ligne("GERARD")] * 100, CONNUS, set())
    if ok:
        v.verifier("2026-10", b, precedent)
    else:
        with pytest.raises(v.Anomalie):
            v.verifier("2026-10", b, precedent)


def test_format_modifie_bloque_la_publication() -> None:
    with pytest.raises(v.Anomalie):
        v.verifier("2026-10", v.compter(["illisible"] * 10, CONNUS, set()), None)


def test_mois_precedent() -> None:
    assert v.mois_precedent("2026-01") == "2025-12"
    assert v.mois_precedent("2026-10") == "2026-09"
