"""Bibliothèque juridique : import, intégrité, traçabilité, consultation, recherche."""
import json

from sqlalchemy import func, select

from tests.conftest import REPO

CODE, STATUT = "code-douanes-2015", "statut-personnel-douanes-2019"


def _article(client, doc, number):
    r = client.get("/api/v1/legal/articles", params={"document": doc, "number": number})
    assert r.status_code == 200 and r.json()["total"] == 1, r.text
    return client.get(f"/api/v1/legal/articles/{r.json()['items'][0]['id']}").json()


def test_import_reports(imported):
    by = {r["document"]: r for r in imported}
    assert by[CODE]["articles"] == 467 and by[STATUT]["articles"] == 63
    assert by[CODE]["noeuds"] == 13 + 57 + 90 + 4 + 67 + 24
    assert by[CODE]["avertissements"] == [] and by[STATUT]["avertissements"] == []
    # Renvois internes : 197 couples distincts (article, renvoi) comptés indépendamment sur les données extraites,
    # tous résolus vers un article existant
    assert by[CODE]["renvois"] == 197 and by[CODE]["renvois_non_resolus"] == 0


def test_reimport_same_source_is_noop(imported, db):
    from app.services.import_service import import_all
    from app.models import LegalArticle
    before = db.scalar(select(func.count()).select_from(LegalArticle))
    assert all(r["statut_import"] == "ignore" for r in import_all(db, REPO))
    db.flush()
    assert db.scalar(select(func.count()).select_from(LegalArticle)) == before


def test_text_in_database_matches_extracted_data(imported, db):
    """Concordance intégrale : chaque article en base = texte extrait (lui-même contrôlé contre le PDF)."""
    import html, re
    from app.models import LegalArticle, LegalDocument, LegalVersion
    tree = json.load(open(REPO / "data/extracted/code_douanes.json"))
    src = {}
    def walk(n):
        for c in n:
            if c["k"] == "h":
                walk(c["children"])
            else:
                src[c["n"].lower()] = "\n".join(html.unescape(re.sub("<[^>]+>", "", h)) for _, h in c["p"])
    walk(tree)
    # versions tirées du PDF d'origine (les versions « LF 2017 » ajoutées en phase 1 bis ont leur propre source)
    rows = db.execute(select(LegalArticle.number, LegalVersion.content_text).join(LegalVersion)
                      .join(LegalDocument).where(LegalDocument.code == CODE,
                                                 LegalVersion.source_file_id == LegalDocument.source_file_id)).all()
    assert len(rows) == len(src) == 467
    assert all(src[n] == t for n, t in rows)
    others = db.execute(select(LegalArticle.number, LegalVersion.status).join(LegalVersion).join(LegalDocument)
                        .where(LegalDocument.code == CODE, LegalVersion.source_file_id != LegalDocument.source_file_id)).all()
    assert sorted(others) == [("59", "a_verifier"), ("75", "a_verifier")]


def test_documents_endpoint_exposes_status_and_source(client):
    docs = {d["code"]: d for d in client.get("/api/v1/legal/documents").json()}
    assert docs[CODE]["status_label"] == "Importé" and docs[STATUT]["status_label"] == "À vérifier"
    assert docs[CODE]["article_count"] == 467
    assert docs[CODE]["source"]["sha256"].startswith("35d3ace9")
    assert docs[STATUT]["source"]["kind"] == "pdf_scan"
    assert docs[CODE]["entry_into_force"] is None  # date inconnue : jamais devinée


def test_structure_matches_table_of_contents(client):
    tree = client.get(f"/api/v1/legal/documents/{CODE}/structure").json()
    assert len(tree) == 13 and sum(t["article_count"] for t in tree) == 467
    assert tree[0]["label"] == "TITRE PREMIER" and tree[0]["title"] == "Principes généraux"
    st = client.get(f"/api/v1/legal/documents/{STATUT}/structure").json()
    assert [c["label"] for c in st] == [f"CHAPITRE {r}" for r in "I II III IV V VI VII VIII IX".split()]
    assert client.get("/api/v1/legal/documents/inconnu/structure").status_code == 404


def test_article_traceability(client):
    current = _article(client, CODE, "59")
    # L'article 59 a reçu en phase 1 bis une version « LF 2017 » (voir tests/test_reference.py) ; la traçabilité
    # de la version d'origine se vérifie en la demandant dans l'historique.
    original = current["history"][0]
    assert original["status"] == "importe"
    a = client.get(f"/api/v1/legal/articles/{current['id']}", params={"version": original["id"]}).json()
    v = a["version"]
    assert a["label"] == "Article 59" and v["status"] == "importe"
    assert v["pages"] == {"pdf_start": 36, "pdf_end": 37, "printed_start": 39, "printed_end": 40}
    assert v["effective_date_known"] is False
    assert a["source_reference"] == "Loi L/2015/007/1 du 25 mai 2015, Article 59, p. 39-40"
    assert [p["label"] for p in a["path"]] == ["TITRE II", "CHAPITRE I"]
    assert a["previous"]["number"] == "58" and a["next"]["number"] == "60"
    assert v["content_text"].startswith("1. Le rayon des douanes comprend")


def test_article_bis_and_first(client):
    assert _article(client, CODE, "356 bis")["label"] == "Article 356 bis"
    assert _article(client, CODE, "1")["label"] == "Article 1er"


def test_statut_article_marked_to_verify_with_editorial_note(client):
    a = _article(client, STATUT, "8")
    assert a["version"]["status_label"] == "À vérifier"
    assert "article 2" in a["version"]["editorial_note"]
    assert a["version"]["pages"]["pdf_start"] == 3


def test_cross_references(client):
    a = _article(client, CODE, "25")
    assert [r["number"] for r in a["references_out"]] == ["48"]
    target = _article(client, CODE, "48")
    assert "25" in [r["number"] for r in target["references_in"]]


def test_version_at_date(client):
    a = _article(client, CODE, "59")
    r = client.get(f"/api/v1/legal/articles/{a['id']}", params={"at": "2020-01-01"})
    assert r.status_code == 200 and r.json()["version"]["id"] == a["version"]["id"]
    assert client.get(f"/api/v1/legal/articles/{a['id']}", params={"at": "pas-une-date"}).status_code == 422
    assert client.get("/api/v1/legal/articles/999999").status_code == 404


def test_pagination_and_cap(client):
    r = client.get("/api/v1/legal/articles", params={"document": CODE, "page": 2, "size": 500}).json()
    assert r["size"] == 100 and r["page"] == 2 and r["total"] == 467 and r["items"][0]["number"] == "101"


def test_search_accent_insensitive_with_highlight(client):
    r = client.get("/api/v1/search", params={"q": "entrepot prive", "document": CODE}).json()
    assert r["total"] > 0
    assert "<mark>" in r["items"][0]["snippet"]


def test_search_phrase_ranks_valuation_article(client):
    r = client.get("/api/v1/search", params={"q": '"valeur transactionnelle"', "document": CODE}).json()
    numbers = [h["article"]["number"] for h in r["items"][:5]]
    assert "30" in numbers


def test_search_article_number_and_both_documents(client):
    items = client.get("/api/v1/search", params={"q": "art. 59"}).json()["items"]
    direct = [(h["article"]["document_code"], h["article"]["number"]) for h in items if h["kind"] == "numero"]
    assert direct == [(CODE, "59"), (STATUT, "59")]


def test_search_statut_primes(client):
    r = client.get("/api/v1/search", params={"q": "prime de risque", "document": STATUT}).json()
    assert {"34", "35"} <= {h["article"]["number"] for h in r["items"]}


def test_search_validation(client):
    r = client.get("/api/v1/search", params={"q": "a"})
    assert r.status_code == 422 and r.json()["error"]["code"] == "query_too_short"
    assert client.get("/api/v1/search", params={"q": "zzzzqqqq"}).json()["total"] == 0


def test_health_and_openapi(client):
    assert client.get("/api/v1/health").json() == {"status": "ok", "database": "ok"}
    spec = client.get("/api/openapi.json").json()
    assert "/api/v1/legal/articles/{article_id}" in spec["paths"] and "/api/v1/search" in spec["paths"]
    assert spec["info"]["contact"] == {"name": "NALEN KEITA"}
    assert "© 2026 NALEN KEITA" in spec["info"]["description"]
    r = client.get("/api/v1/health")
    assert "X-Request-ID" in r.headers and r.headers["X-Content-Type-Options"] == "nosniff"
