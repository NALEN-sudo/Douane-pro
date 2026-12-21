"""Référentiel fiscal (module 08) et calculateur (module 09) : import, moteur, cas du §17.1, API."""
import json
from datetime import date
from decimal import Decimal

import pytest

from tests.conftest import REPO, login

CAS = json.loads((REPO / "data/fixtures/calculs/cas_reference.json").read_text())["cas"]
NC = json.loads((REPO / "data/extracted/fiscalite/nc_000001_2024.json").read_text())


# ---------------------------------------------------------------------------------------------- import
def test_import_report(fiscal_report):
    r = fiscal_report
    assert (r["regles"], r["regimes"], r["codes_additionnels"], r["regimes_fiscaux"]) == (16, 81, 125, 475)
    assert r["taux_par_ligne"] == 43 + 23 + 11 + 74
    assert r["taux_hors_tarif"] == 1  # 2710.12.50.00 (essence d'auto ordinaire) n'existe pas dans le tarif SH 2022
    assert r["statut_import"] == "termine"


def test_reimport_is_noop(fiscal_report, db):
    from app.services.fiscal_import import import_fiscal
    assert import_fiscal(db, REPO)["statut_import"] == "ignore"


def test_circular_transcription_matches_tariff(fiscal_report, db):
    """Les anciens taux des annexes 1 et 2 (« Taux DD 2023 ») sont ceux du tarif : contrôle de la transcription."""
    from sqlalchemy import select
    from app.models import HsCode, NationalTariff, TaxType
    rows = db.execute(select(HsCode.code, NationalTariff.printed_value).join(NationalTariff).join(TaxType)
                      .where(TaxType.code == "DD")).all()
    dd = dict(rows)
    for annexe in ("annexe_1", "annexe_2"):
        for l in NC[annexe]["lignes"]:
            assert dd[l["code"]] == l["taux_2023"].rstrip("%"), l


def test_rules_have_sources_and_status(fiscal_report, db):
    from sqlalchemy import select
    from app.models import FiscalRule
    rules = db.scalars(select(FiscalRule)).all()
    assert all(r.source_reference and r.status == "a_verifier" for r in rules)
    # une assiette non écrite dans un texte est toujours signalée comme interprétation
    for r in rules:
        assert r.base_reference or r.interpretation or r.base == "inconnue" or r.calc_type == "forfait_declaration", r.code
    tai = next(r for r in rules if r.code == "TAI-2024")
    assert (tai.valid_from, tai.valid_to) == (date(2024, 1, 1), date(2024, 12, 31))
    lub = {t.hs_code: t for t in tai.rates}
    assert lub["2710.19.39.10"].printed_code == "2710.19.39.00" and "libellé" in lub["2710.19.39.10"].note
    assert lub["2710.12.50.00"].in_tariff is False


# ---------------------------------------------------------------------------------------------- cas de référence
def _comparer(attendu: dict, obtenu: dict):
    assert obtenu["statut"] == attendu["statut"]
    assert len(obtenu["articles"]) == len(attendu["articles"])
    for a, o in zip(attendu["articles"], obtenu["articles"]):
        assert o["statut"] == a["statut"]
        assert o["erreurs"] == a["erreurs"]
        champs = ("sigle", "regle", "assiette_type", "assiette", "taux", "montant_unitaire", "montant", "exonere")
        assert [{k: l[k] for k in champs} for l in o["lignes"]] == a["lignes"]
        assert [(n["sigle"], n["raison"]) for n in o["non_calcules"]] == [(n["sigle"], n["raison"]) for n in a["non_calcules"]]
        assert o["total"] == a["total"]
        assert (o["valeur_douane"], o["valeur_fob"]) == (a["valeur_douane"], a["valeur_fob"])
    assert [{"sigle": r["sigle"], "regle": r["regle"], "montant": r["montant"]} for r in obtenu["redevances"]] == \
        attendu["redevances"]
    for k in ("total_droits_taxes", "valeur_totale", "cout_total_estimatif"):
        assert obtenu[k] == attendu[k], k


@pytest.mark.parametrize("cas", CAS, ids=[c["nom"] for c in CAS])
def test_reference_case(cas, fiscal_report, db):
    from app.fiscal_engine.moteur import calculer
    from app.services.fiscal_service import ReferentielSQL
    resultat = calculer(cas["entree"], ReferentielSQL(db))
    _comparer(cas["attendu"], resultat)
    assert resultat["estimation"] is True and resultat["estimation_non_validee"] is True


def test_reference_cases_cover_section_17_1():
    couvertes = {e for c in CAS for e in c["exigence"]}
    attendues = {"Marchandise avec droit de douane nul", "Marchandise avec plusieurs taxes", "TVA avec assiette composée",
                 "Taxe spécifique par poids", "Exonération totale", "Exonération partielle", "Régime préférentiel",
                 "Plusieurs marchandises", "Plusieurs devises", "Taux de change manquant", "Code SH inconnu",
                 "Règle expirée", "Arrondis", "Recalcul d'une simulation ancienne"}
    assert attendues <= couvertes
    # « Taxe spécifique par quantité » et « Règles contradictoires » : aucune source réelle ; règles de
    # démonstration étiquetées ci-dessous (test_demo_*).


# ---------------------------------------------------------------------------------------------- moteur (démonstration)
def _demo(regles_sup=(), lignes_sup=(), regimes_sup=()):
    from app.fiscal_engine.referentiel import Ligne, Regle, RegimeFiscal, ReferentielMemoire

    def regle(code, sigle, **kw):
        base = dict(libelle=sigle, sens="entree", type="ad_valorem", taux_source="regle", taux=None, montant=None,
                    assiette="valeur_douane", ordre=10, debut=None, fin=None, priorite=10, statut="valide",
                    source="DÉMONSTRATION")
        base.update(kw)
        return Regle(code=code, sigle=sigle, **base)

    lignes = [Ligne("0000.00.00.01", "Marchandise de démonstration", "u", {"DD": "10", "TVA": "18%"}), *lignes_sup]
    regles = [regle("DEMO-DD", "DD", taux_source="tarif"),
              regle("DEMO-TVA", "TVA", taux_source="tarif", assiette="valeur_douane_plus_droits", ordre=90),
              *regles_sup]
    regimes = [RegimeFiscal("4000", "000", "Droit commun (démonstration)", "TTC", "droit_commun", statut="valide"),
               *regimes_sup]
    return ReferentielMemoire("démonstration", lignes, regles, {}, regimes)


def _entree(**art):
    a = {"code": "0000.00.00.01", "fob": "1000"}
    a.update(art)
    return {"date": "2026-01-15", "articles": [a]}


def test_demo_validated_rules_complete():
    from app.fiscal_engine.moteur import calculer
    r = calculer(_entree(), _demo())
    assert r["statut"] == "complet" and r["estimation_non_validee"] is False
    assert [(l["sigle"], l["montant"]) for l in r["articles"][0]["lignes"]] == [("DD", "100"), ("TVA", "198")]
    assert r["total_droits_taxes"] == "298"


def test_demo_specific_tax_by_quantity():
    """Règle de démonstration (aucune taxe par quantité trouvée dans les sources)."""
    from app.fiscal_engine.moteur import calculer
    from app.fiscal_engine.referentiel import RegimeFiscal, Regle
    taxe = Regle(code="DEMO-QTE", sigle="TSQ", libelle="Taxe par unité (démonstration)", sens="entree",
                 type="specifique_quantite", taux_source="regle", taux=None, montant=Decimal("250.5"),
                 assiette="quantite", ordre=50, debut=None, fin=None, priorite=10, statut="valide", source="DÉMONSTRATION")
    regime = RegimeFiscal("4000", "999", "Démonstration", "TSQ", "liste", [{"sigle": "TSQ"}], statut="valide")
    ref = _demo([taxe], regimes_sup=[regime])
    r = calculer(_entree(code_additionnel="999", quantite="12"), ref)
    assert [(l["sigle"], l["assiette"], l["montant_unitaire"], l["montant"]) for l in r["articles"][0]["lignes"]] == \
        [("TSQ", "12", "250.5", "3006")]
    r = calculer(_entree(code_additionnel="999"), ref)
    assert r["statut"] == "incomplet" and r["articles"][0]["non_calcules"][0]["raison"] == "quantite_manquante"


def test_demo_contradictory_rules():
    from app.fiscal_engine.moteur import calculer
    from app.fiscal_engine.referentiel import Regle
    contraire = Regle(code="DEMO-DD-BIS", sigle="DD", libelle="DD", sens="entree", type="ad_valorem",
                      taux_source="regle", taux=Decimal("15"), montant=None, assiette="valeur_douane", ordre=10,
                      debut=date(2026, 1, 1), fin=None, priorite=10, statut="valide", source="DÉMONSTRATION")
    r = calculer(_entree(), _demo([contraire]))
    a = r["articles"][0]
    assert r["statut"] == "incomplet"
    assert [(n["sigle"], n["raison"], n["regles"]) for n in a["non_calcules"]] == \
        [("DD", "regles_contradictoires", ["DEMO-DD", "DEMO-DD-BIS"])]
    # avant le 1er janvier 2026, la seconde règle n'est pas en vigueur : plus de contradiction
    r = calculer(dict(_entree(), date="2025-12-31"), _demo([contraire]))
    assert r["statut"] == "complet"
    # une priorité plus haute tranche
    prioritaire = Regle(**{**contraire.__dict__, "code": "DEMO-DD-TER", "priorite": 20, "taux": Decimal("12")})
    r = calculer(_entree(), _demo([contraire, prioritaire]))
    assert r["articles"][0]["lignes"][0]["regle"] == "DEMO-DD-TER" and r["articles"][0]["lignes"][0]["montant"] == "120"


@pytest.mark.parametrize("entree,code", [
    ({"date": "2026-13-40", "articles": [{"code": "0000.00.00.01", "fob": "1"}]}, "date_invalide"),
    ({"date": "2026-01-15", "articles": []}, "aucun_article"),
])
def test_demo_global_errors(entree, code):
    from app.fiscal_engine.moteur import calculer
    r = calculer(entree, _demo())
    assert r["statut"] == "bloque" and code in r["erreurs"] and r["total_droits_taxes"] is None


@pytest.mark.parametrize("art,code", [
    ({"fob": "-5"}, "montant_invalide"), ({"fob": "abc"}, "montant_invalide"), ({"fob": None}, "montant_invalide"),
    ({"code_additionnel": "123"}, "regime_fiscal_inconnu"), ({"code": "12"}, "code_inconnu"),
    ({"devise": "XOF"}, "taux_de_change_manquant"),
])
def test_demo_article_errors(art, code):
    from app.fiscal_engine.moteur import calculer
    r = calculer(_entree(**art), _demo())
    assert r["statut"] == "bloque" and code in r["articles"][0]["erreurs"]


def test_demo_incoterm_and_simplified_value_warnings():
    from app.fiscal_engine.moteur import calculer
    r = calculer(_entree(incoterm="CIF", fret="10"), _demo())
    assert {"valeur_simplifiee", "incoterm_a_verifier"} <= {w["code"] for w in r["avertissements"]}


def test_decimal_format_and_floor():
    from app.fiscal_engine.moteur import fmt, plancher
    assert [fmt(Decimal(x)) for x in ("1.2300", "100", "100.0", "0.000", "1E+3", "0.5")] == \
        ["1.23", "100", "100", "0", "1000", "0.5"]
    assert plancher(Decimal("19999.98")) == 19999 and plancher(Decimal("5")) == 5


# ---------------------------------------------------------------------------------------------- API
def test_api_rules_and_regimes(client):
    r = client.get("/api/v1/fiscalite/regles")
    assert r.status_code == 200 and len(r.json()) == 16
    en_2023 = {x["code"] for x in client.get("/api/v1/fiscalite/regles", params={"date": "2023-06-01"}).json()}
    assert "DD-NC-2024" not in en_2023 and "RI-AVANT-2024-05" in en_2023 and "RI-2024" not in en_2023
    d = client.get("/api/v1/fiscalite/regles/DD-NC-2024").json()
    assert d["nombre_taux"] == 66 and d["statut_libelle"] == "À vérifier" and d["debut"] == "2024-01-01"
    assert next(t for t in d["taux_par_ligne"] if t["code"] == "1902.11.00.00")["valeur_imprimee"] == "35%"
    assert client.get("/api/v1/fiscalite/regles/INCONNUE").status_code == 404
    assert len(client.get("/api/v1/fiscalite/regimes").json()) == 81
    assert len(client.get("/api/v1/fiscalite/codes-additionnels").json()) == 125
    mac = client.get("/api/v1/fiscalite/regimes-fiscaux", params={"regime": "4000"}).json()
    assert next(j for j in mac if j["code_additionnel"] == "000")["nature"] == "droit_commun"


def test_api_dated_rates_for_a_line(client):
    d = client.get("/api/v1/tarif/codes/1902110000/regles", params={"date": "2026-01-01"}).json()
    dd = {x["regle"]: x for x in d["regles"] if x["sigle"] == "DD"}
    assert dd["DD-TEC"]["valeur"] == "20" and dd["DD-NC-2024"]["valeur"] == "35%"
    assert dd["DD-NC-2024"]["en_vigueur"] and dd["DD-NC-2024"]["priorite"] > dd["DD-TEC"]["priorite"]
    assert client.get("/api/v1/tarif/codes/9999999999/regles").status_code == 404


def test_api_calculation_anonymous_is_not_stored(client):
    cas = next(c for c in CAS if c["nom"] == "pates_2026_usd")
    r = client.post("/api/v1/calculations", json=cas["entree"])
    assert r.status_code == 200, r.text
    assert r.json()["total_droits_taxes"] == cas["attendu"]["total_droits_taxes"] and "id" not in r.json()
    assert client.post("/api/v1/calculations", json={"date": "2026-01-01", "articles": []}).status_code == 422
    assert client.post("/api/v1/calculations", json={"date": "2026-01-01", "articles": [
        {"code": "1902.11.00.00", "fob": -1}]}).status_code == 422


def test_api_calculation_stored_and_recomputed(client, new_user):
    email, pw = new_user
    h = {"Authorization": f"Bearer {login(client, email, pw)['access_token']}"}
    cas = next(c for c in CAS if c["nom"] == "pates_2023_simulation_ancienne")
    r = client.post("/api/v1/calculations", json=cas["entree"], headers=h)
    assert r.status_code == 200, r.text
    calc_id = r.json()["id"]
    g = client.get(f"/api/v1/calculations/{calc_id}", headers=h).json()
    assert g["entree"]["date"] == "2023-06-01" and g["total_droits_taxes"] == "56009463"
    # recalcul d'une simulation ancienne : mêmes données, même date, mêmes règles datées → même résultat
    rc = client.post(f"/api/v1/calculations/{calc_id}/recalcul", headers=h).json()
    assert rc["recalcul_de"] == calc_id and rc["id"] != calc_id and rc["total_droits_taxes"] == "56009463"
    # une autre personne ne voit pas la simulation
    other = client.post("/api/v1/auth/register", json={"email": "autre-" + email, "full_name": "Autre",
                                                       "password": "MotDePasse2026"})
    assert other.status_code == 201
    h2 = {"Authorization": f"Bearer {login(client, 'autre-' + email, 'MotDePasse2026')['access_token']}"}
    assert client.get(f"/api/v1/calculations/{calc_id}", headers=h2).status_code == 404
    assert client.get(f"/api/v1/calculations/{calc_id}").status_code == 401

