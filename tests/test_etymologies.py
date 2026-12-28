import json
import sys
from pathlib import Path

import pytest

RACINE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RACINE / "scripts"))

from build_etymologies import assembler, choisir, lignes_prenom, nettoyer, renvoi, utile  # noqa: E402
from build_savoir import saint  # noqa: E402


@pytest.mark.parametrize("brut, attendu", [
    # Date, renvoi, balises et note de bas de page
    ('<dl><dd><i>(Date à préciser)</i> Du latin <i>Desiderius</i> dérivé de <i>desiderium</i> (« désir » <small>→ voir '
     '<a href="#">Désiré</a> et Désirée</small>).<sup class="reference">[1]</sup></dd></dl>',
     "Du latin Desiderius dérivé de desiderium («\u00a0désir\u00a0»)."),
    ("<dd>(Prénom) (XII<sup>e</sup> siècle) Dérivé de Adèle, avec le suffixe -ine.</dd>", "Dérivé d'Adèle, avec le suffixe -ine."),
    ("<dd>Dérivé de Yves, avec le suffixe -ette.</dd>", "Dérivé d'Yves, avec le suffixe -ette."),
    ('<dd>Prénom turc qui signifie "patience".</dd>', "Prénom turc qui signifie «\u00a0patience\u00a0»."),
    # Attestation ancienne, autre sens, nom de famille
    ("<dd>Du latin Eugenius (« bien-né »). (Vers 1100) Eugene.</dd>", "Du latin Eugenius («\u00a0bien-né\u00a0»)."),
    ("<dd>Du latin Diana, déesse de la chasse.</dd><dd>(Nom commun) Du nom de la déesse.</dd>", "Du latin Diana, déesse de la chasse."),
    ("<dd>Constellation : du latin carina (« carène »).</dd>", ""),
    ("<dd>Dérivé de Jean. Le nom de famille vient du prénom.</dd>", "Dérivé de Jean."),
    ("<dd>Du nom d'une commune du Jura.</dd>", ""),
    ("<dd>→ voir François.</dd>", ""),
])
def test_nettoyer(brut, attendu):
    assert nettoyer(brut) == attendu


@pytest.mark.parametrize("texte, titre", [
    ("De l'anglais Kevin.", "Kevin"),
    ("Du latin Daniel.", "Daniel"),
    ("De l'arabe.", "Hasan"),
    ("", "Dora"),
    ("Nom composé d'Anne et de Marie.", "Anne-Marie"),
    ("De l'allemand Bertha («\u00a0Berthe\u00a0»).", "Bertha"),
    ("Étymologie obscure : du breton Alan signifiant «\u00a0cerf\u00a0».", "Alain"),
    ("Composé de adal (« noble ».", "Adalbert"),
])
def test_creux(texte, titre):
    assert not utile(texte, titre)


@pytest.mark.parametrize("texte, titre", [
    ("Diminutif d'Anne.", "Annie"),
    ("De Jérémie.", "Jérémy"),
    ("Du latin blandus («\u00a0doux, caressant\u00a0»).", "Blandine"),
    ("Du latin Augustus, surnom du premier empereur romain.", "Auguste"),
])
def test_utile(texte, titre):
    assert utile(texte, titre)


def test_article_accentue_puis_renvoi():
    rendus = {
        "Gérard": "<dd>De gari (« lance »).</dd>", "Gerard": "<dd>Variante anglaise de Gérard.</dd>",
        "Ethan": "<dd>→ voir Éthan</dd>", "Éthan": "<dd>De l'hébreu (« fort »).</dd>",
    }
    r = assembler({"GERARD": ["Gerard", "Gérard"], "ETHAN": ["Ethan"]}, rendus, {"GERARD": "Gérard"})
    assert r["GERARD"] == {"article": "Gérard", "texte": "De gari («\u00a0lance\u00a0»)."}
    assert r["ETHAN"]["article"] == "Éthan"
    assert renvoi("<dd>→ voir chrétien</dd>") is None
    assert choisir(["X"], {}) is None


def test_lignes_prenom_ignore_le_nom_de_famille():
    sec = ":''(Nom de famille)'' Du village.\n:''(Prénom)'' De [[Jean]]."
    assert lignes_prenom(sec) == ":''(Prénom)'' De [[Jean]]."


def test_communes():
    connus = {"JEAN", "BAPTISTE", "JEAN-BAPTISTE", "MARIE", "MARIE-DES", "PIERRE", "JEAN-PIERRE"}
    assert saint("Saint-Jean-Baptiste", connus) == "JEAN-BAPTISTE"
    assert saint("Saint-Jean-de-Luz", connus) == "JEAN"
    assert saint("Sainte-Marie-des-Champs", connus) == "MARIE"
    assert saint("Le Mont-Saint-Jean", connus) == "JEAN"
    assert saint("Saint-Jean-Pierre-Fixte", connus) == "JEAN"
    assert saint("Saint-Cirq-Lapopie", connus) is None
    assert saint("Jeansagnière", connus) is None


def test_fichier_publie():
    fichier = json.loads((RACINE / "shared" / "etymologies.json").read_text())
    assert "CC BY-SA 4.0" in fichier["licence"] and "Wiktionnaire" in fichier["source"] and fichier["extraction"]
    assert "KEVIN" not in fichier["prenoms"]
    for cle, e in fichier["prenoms"].items():
        assert set(e) == {"article", "texte"}, cle
        assert utile(e["texte"], e["article"]), cle
        assert not any(x in e["texte"] for x in ("<", "[[", "{{", "→", "[1]", "Date à préciser")), cle
