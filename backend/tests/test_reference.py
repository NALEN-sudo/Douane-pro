"""Tarif (TEC SH 2022), dictionnaire, bibliothèque documentaire et versions du Code (LF 2017)."""
import json
from decimal import Decimal

import pytest

from tests.conftest import REPO

TEC = json.loads((REPO / "data/extracted/tec_sh2022.json").read_text())
LIB = json.loads((REPO / "data/extracted/bibliotheque.json").read_text())["documents"]


# ---------------------------------------------------------------------------------------------- import
def test_import_reports(reference_reports):
    imported = reference_reports
    lib = next(r for r in imported if "documents_ajoutes" in r)
    assert lib["documents_ajoutes"] == 41 and lib["references_sans_texte"] == 4
    assert lib["pages_indexees"] == sum(d["pages"] for d in LIB if d["texte_inclus"]) == 828
    tar = next(r for r in imported if "lignes" in r)
    assert (tar["sections"], tar["chapitres"], tar["positions"], tar["lignes"]) == (21, 97, 1226, 6379)
    assert tar["valeurs"] == 6379 * 7
    assert tar["categorie_dd_discordants"] == 23
    glo = next(r for r in imported if "termes_ajoutes" in r)
    assert glo["termes_ajoutes"] == glo["termes_source"] == 28
    ver = next(r for r in imported if "nouvelles_versions" in r)
    assert ver["nouvelles_versions"] == 2 and ver["notes_ajoutees"] == 19  # 18 articles divergents + l'article 330 absent


def test_reimport_is_noop(imported, db):
    from app.services.reference_import import import_references
    reports = import_references(db, REPO)
    assert [r["statut_import"] for r in reports] == ["ignore"] * 4


def test_tariff_extraction_matches_json(imported, db):
    from sqlalchemy import func, select
    from app.models import HsCode, NationalTariff
    assert db.scalar(select(func.count()).select_from(HsCode).where(HsCode.kind == "ligne")) == len(TEC["lignes"])
    assert db.scalar(select(func.count()).select_from(NationalTariff)) == 7 * len(TEC["lignes"])
    # aucun code tarifaire n'est stocké comme nombre : les zéros de tête sont conservés
    assert db.scalar(select(HsCode.code).where(HsCode.code_digits == "0101210000")) == "0101.21.00.00"


# ---------------------------------------------------------------------------------------------- tarif
@pytest.mark.parametrize("code", ["0101.21.00.00", "0101210000", "0101 21 00 00"])
def test_tariff_code_detail(client, code):
    r = client.get(f"/api/v1/tarif/codes/{code}")
    assert r.status_code == 200, r.text
    d = r.json()
    assert d["code"] == "0101.21.00.00" and d["kind"] == "ligne" and d["label"] == "Reproducteurs de race pure"
    assert d["parent_labels"] == ["Chevaux :"] and d["position_label"] == "Chevaux, ânes, mulets et bardots, vivants."
    assert d["category"] == "1" and d["unit"] == "u" and d["status_label"] == "À vérifier"
    taxes = {t["code"]: t for t in d["taxes"]}
    assert list(taxes) == ["DD", "RTL", "AC", "TVA", "PC", "CA", "DFE"]
    assert taxes["DD"]["printed_value"] == "5" and Decimal(taxes["DD"]["rate_percent"]) == Decimal("5")
    assert taxes["TVA"]["exempt"] is True and taxes["TVA"]["rate_percent"] is None
    assert Decimal(taxes["PC"]["rate_percent"]) == Decimal("0.5") and Decimal(taxes["CA"]["rate_percent"]) == Decimal("0.25")
    assert taxes["DFE"]["flow"] == "sortie" and taxes["DFE"]["printed_value"] == "2%"
    assert d["chapter"] == {"number": 1, "title": "Animaux vivants"} and "page 13" in d["source_reference"]


def test_tariff_position_and_errors(client):
    r = client.get("/api/v1/tarif/codes/01.01")
    assert r.status_code == 200 and r.json()["kind"] == "position" and r.json()["taxes"] == []
    assert client.get("/api/v1/tarif/codes/abc").json()["error"]["code"] == "invalid_code"
    r = client.get("/api/v1/tarif/codes/9999.99.99.99")
    assert r.status_code == 404 and r.json()["error"]["code"] == "code_not_found"


def test_specific_amount_is_not_a_rate(client):
    """Accise imprimée « 334 » sans unité : gardée en texte, sans taux inventé."""
    taxes = {t["code"]: t for t in client.get("/api/v1/tarif/codes/2710.12.40.00").json()["taxes"]}
    assert taxes["AC"]["printed_value"] == "334" and taxes["AC"]["rate_percent"] is None
    assert "sans unité" in taxes["AC"]["note"]


def test_category_mismatch_is_flagged(client):
    dd = {t["code"]: t for t in client.get("/api/v1/tarif/codes/1802.00.00.00").json()["taxes"]}["DD"]
    assert dd["printed_value"] == "10" and "ne concordent pas" in dd["note"]


def test_tariff_search_by_code_prefix(client):
    r = client.get("/api/v1/tarif/recherche", params={"q": "0101", "size": 50}).json()
    assert r["total"] == 6  # la position 01.01 et ses 5 lignes
    assert r["items"][0]["code"] == "01.01" and all(i["code_digits"].startswith("0101") for i in r["items"])
    r = client.get("/api/v1/tarif/recherche", params={"q": "0101", "kind": "ligne"}).json()
    assert r["total"] == 5


def test_tariff_search_by_text_accent_insensitive(client):
    r = client.get("/api/v1/tarif/recherche", params={"q": "boissons energisantes"}).json()
    assert any(i["code"] == "2202.99.10.00" for i in r["items"])
    assert all("<mark>" in i["snippet"] or i["match"] == "texte" for i in r["items"])
    r = client.get("/api/v1/tarif/recherche", params={"q": "chevaux reproducteurs", "kind": "ligne"}).json()
    assert r["items"][0]["code"] == "0101.21.00.00"
    assert client.get("/api/v1/tarif/recherche", params={"q": "x"}).json()["error"]["code"] == "query_too_short"


def test_chapters(client):
    chapters = client.get("/api/v1/tarif/chapitres").json()
    assert len(chapters) == 97 and sum(c["line_count"] for c in chapters) == 6379
    c1 = client.get("/api/v1/tarif/chapitres/1").json()
    assert c1["title"] == "Animaux vivants" and c1["section"]["roman"] == "I"
    assert "Le présent Chapitre comprend tous les animaux vivants" in c1["notes"]
    assert [c["code"] for c in c1["codes"][:3]] == ["01.01", "0101.21.00.00", "0101.29.00.00"]
    assert client.get("/api/v1/tarif/chapitres/150").status_code == 404


def test_tax_types_have_sources(client):
    taxes = {t["code"]: t for t in client.get("/api/v1/tarif/taxes").json()}
    assert taxes["RTL"]["label"] == "Redevance pour le traitement des liquidations"
    assert any("arrete-application-tec" in s for s in taxes["DD"]["sources"])
    assert taxes["AC"]["status"] == "a_verifier" and "à vérifier" in taxes["AC"]["note"]


# ---------------------------------------------------------------------------------------------- dictionnaire
def test_glossary(client):
    r = client.get("/api/v1/dictionnaire", params={"size": 100}).json()
    assert r["total"] == 28
    r = client.get("/api/v1/dictionnaire", params={"q": "voyageur"}).json()
    v = next(i for i in r["items"] if i["term"] == "Voyageur")
    assert v["source_reference"].endswith("article 1, 26°") and v["definition"].startswith("1. Toute personne")
    r = client.get("/api/v1/dictionnaire", params={"q": "entrepot"}).json()  # sans accent
    assert r["total"] >= 1


# ---------------------------------------------------------------------------------------------- bibliothèque
def test_library_documents_and_rights(client):
    docs = {d["code"]: d for d in client.get("/api/v1/bibliotheque/documents").json()}
    assert len(docs) == 41
    omd = [d for d in docs.values() if d["rights"] == "reference_seulement"]
    assert sorted(d["code"] for d in omd) == ["src-controle-a-posteriori", "src-glossaire-douanier", "src-mainlevee",
                                              "src-manuel-transit"]
    assert all(not d["text_available"] and d["source_url"].startswith("https://dgd.gov.gn/") for d in omd)
    lfi = docs["src-lfi-2026"]
    assert lfi["document_date"] == "2026-03-31" and lfi["status"] == "a_verifier" and lfi["pages_indexed"] == 28
    assert "OCR" in lfi["notes"]
    # les documents de la bibliothèque ne se mêlent pas aux textes structurés
    assert {d["code"] for d in client.get("/api/v1/legal/documents").json()} == {"code-douanes-2015",
                                                                               "statut-personnel-douanes-2019"}


def test_library_page_and_reserved_rights(client):
    r = client.get("/api/v1/bibliotheque/documents/src-bareme-transactionnel/pages/1")
    assert r.status_code == 200 and r.json()["ocr"] is True and r.json()["notice"]
    assert "Contravention" in r.json()["text"]
    r = client.get("/api/v1/bibliotheque/documents/src-glossaire-douanier/pages/1")
    assert r.status_code == 403 and r.json()["error"]["code"] == "reproduction_reserved"
    assert client.get("/api/v1/bibliotheque/documents/src-lfi-2026/pages/99").status_code == 404


def test_library_search(client):
    r = client.get("/api/v1/bibliotheque/recherche", params={"q": "prime de performance"}).json()
    hit = next(i for i in r["items"] if i["document_code"] == "src-lfi-2026")
    assert hit["page"] == 18 and "<mark>" in hit["snippet"]
    r = client.get("/api/v1/bibliotheque/recherche", params={"q": "redevance traitement liquidations"}).json()
    assert {"src-arrete-application-tec", "src-arrete-517-2020-regimes"} <= {i["document_code"] for i in r["items"]}
    r = client.get("/api/v1/bibliotheque/recherche", params={"q": "contravention", "document": "src-bareme-transactionnel"}).json()
    assert r["total"] >= 1 and all(i["document_code"] == "src-bareme-transactionnel" for i in r["items"])


# ---------------------------------------------------------------------------------------------- versions du Code
def _article(client, number):
    r = client.get("/api/v1/legal/articles", params={"document": "code-douanes-2015", "number": number}).json()
    return client.get(f"/api/v1/legal/articles/{r['items'][0]['id']}").json()


def test_lf2017_version_of_article_59(client):
    a = _article(client, "59")
    v = a["version"]
    assert v["version_label"] == "Modifiée par la loi de finances 2017 (consolidation)"
    assert v["status_label"] == "À vérifier" and v["effective_date_known"] is False
    assert v["source"]["filename"] == "code-douanes-consolide-2017.pdf" and v["pages"]["pdf_start"] == 20
    assert "rayon des douanes comprend" in v["content_text"] and "(L.F.2017)" not in v["content_text"]
    assert "loi de finances 2017" in v["editorial_note"]
    assert [h["status"] for h in a["history"]] == ["importe", "a_verifier"]
    assert "code-douanes-consolide-2017.pdf, page 20 du PDF" in a["source_reference"]


def test_divergent_article_gets_a_note_not_a_new_version(client):
    a = _article(client, "23")
    assert len(a["history"]) == 1 and a["version"]["status"] == "importe"
    assert "Note de vérification (consolidation LF 2017)" in a["version"]["editorial_note"]


def test_unknown_version_id(client):
    a = _article(client, "59")
    r = client.get(f"/api/v1/legal/articles/{a['id']}", params={"version": 999999})
    assert r.status_code == 404 and r.json()["error"]["code"] == "version_not_found"
