"""Paquet de données hors ligne et commandes d'exploitation."""
import hashlib
import json
import sqlite3

from tests.conftest import REPO


def test_build_pack(imported, db, tmp_path):
    from app.services.datapack_service import build_pack
    m = build_pack(db, tmp_path, "2026.12.0")
    pack = tmp_path / m["pack"]
    assert m["sha256"] == hashlib.sha256(pack.read_bytes()).hexdigest() and m["size"] == pack.stat().st_size
    assert m["documents"] == {"code-douanes-2015": 467, "statut-personnel-douanes-2019": 63}
    assert json.loads((tmp_path / f"{pack.stem}.json").read_text()) == m
    con = sqlite3.connect(pack)
    assert con.execute("SELECT count(*) FROM articles").fetchone()[0] == 530
    assert con.execute("SELECT value FROM meta WHERE key='version'").fetchone()[0] == "2026.12.0"
    # FTS5 insensible aux accents : « entrepot » trouve « entrepôt »
    hits = con.execute("SELECT count(*) FROM articles_fts WHERE articles_fts MATCH 'entrepot'").fetchone()[0]
    assert hits > 10
    # L'article 59 a reçu sa version « modifiée par la LF 2017 » (phase 1 bis) : la version courante du paquet
    # est celle-là, avec son propre fichier source et sa page dans ce fichier.
    row = con.execute("SELECT number, pdf_start, printed_start, status_label, source_filename, version_count FROM articles "
                      "WHERE id IN (SELECT rowid FROM articles_fts WHERE articles_fts MATCH '\"rayon des douanes comprend\"')").fetchone()
    assert row == ("59", 20, None, "À vérifier", "code-douanes-consolide-2017.pdf", 2)
    # un article non modifié garde la page du Code d'origine
    row = con.execute("SELECT number, pdf_start, printed_start, status_label, source_filename FROM articles WHERE id IN "
                      "(SELECT rowid FROM articles_fts WHERE articles_fts MATCH '\"composantes du risque de fraude\"')").fetchone()
    assert row == ("1", 4, 7, "Importé", "code-des-douanes-guinee-2015.pdf")
    # historique des versions (schéma 3) : la version 2015 de l'article 59 puis sa version LF 2017, courante
    rows = con.execute("SELECT v.sort_order, v.version_label, v.status, v.is_current, v.source_filename "
                       "FROM article_versions v JOIN articles a ON a.id = v.article_id "
                       "WHERE a.number = '59' AND a.document_id = (SELECT id FROM documents WHERE code = 'code-douanes-2015') "
                       "ORDER BY v.sort_order").fetchall()
    assert [(r[0], r[2], r[3], r[4]) for r in rows] == [
        (1, "importe", 0, "code-des-douanes-guinee-2015.pdf"),
        (2, "a_verifier", 1, "code-douanes-consolide-2017.pdf"),
    ]
    assert con.execute("SELECT count(DISTINCT article_id) FROM article_versions").fetchone()[0] == \
        con.execute("SELECT count(*) FROM articles WHERE version_count > 1").fetchone()[0]
    assert con.execute("SELECT value FROM meta WHERE key='pack_schema'").fetchone()[0] == "4"
    # référentiel fiscal (schéma 4) : mêmes règles que le serveur, décimaux écrits en texte
    assert m["fiscalite"] == {"regles": 16, "taux_par_ligne": 151, "regimes_fiscaux": 475}
    assert con.execute("SELECT rate_percent, valid_from, priority FROM fiscal_rules WHERE code='PC'").fetchone() == \
        (None, None, 10)
    assert con.execute("SELECT rate_percent FROM fiscal_rule_rates WHERE rule_code='DD-NC-2024' "
                       "AND hs_code='1902.11.00.00'").fetchone()[0] == "35"
    assert con.execute("SELECT amount FROM fiscal_rules WHERE code='RI-2024'").fetchone()[0] == "100000"
    assert con.execute("SELECT count(*) FROM customs_regimes").fetchone()[0] == 81
    assert json.loads(con.execute("SELECT components FROM regime_tax_sets WHERE regime_code='1000' "
                                  "AND additional_code='020'").fetchone()[0])[1] == \
        {"sigle": "DFU", "montant": "50000", "unite": "GNF par tonne"}
    assert con.execute("SELECT count(*) FROM refs").fetchone()[0] >= 197
    # tarif, dictionnaire, bibliothèque
    assert m["tarif"] == {"tarif": "tec-sh2022-guinee", "codes": 6379 + 1226, "valeurs": 6379 * 7}
    assert m["dictionnaire"] == 28 and m["bibliotheque"] == {"documents": 41, "pages": 828}
    row = con.execute("SELECT h.code, v.printed_value FROM hs_codes h JOIN tariff_values v ON v.hs_code_id = h.id "
                      "WHERE h.code_digits = '0101210000' AND v.tax_code = 'DD'").fetchone()
    assert row == ("0101.21.00.00", "5")
    assert con.execute("SELECT count(*) FROM hs_codes_fts WHERE hs_codes_fts MATCH 'energisantes'").fetchone()[0] >= 1
    assert con.execute("SELECT count(*) FROM glossary_fts WHERE glossary_fts MATCH 'voyageur'").fetchone()[0] >= 1
    # publications sous droits réservés : fiche sans texte
    assert con.execute("SELECT count(*) FROM library_pages WHERE document_code = 'src-glossaire-douanier'").fetchone()[0] == 0
    assert con.execute("SELECT rights FROM library_documents WHERE code = 'src-glossaire-douanier'").fetchone()[0] == "reference_seulement"
    assert con.execute("SELECT count(*) FROM library_pages_fts WHERE library_pages_fts MATCH 'liquidations'").fetchone()[0] >= 2
    assert con.execute("PRAGMA integrity_check").fetchone()[0] == "ok"
    con.close()


def test_cli(imported, capsys, tmp_path):
    from app import cli
    assert cli.main([]) == 1
    assert cli.main(["inconnue"]) == 1
    assert "import-legal" in capsys.readouterr().out   # l'aide est affichée
    assert cli.main(["import-legal", str(REPO)]) == 0
    out = [json.loads(line) for line in capsys.readouterr().out.strip().splitlines()]
    assert [o["statut_import"] for o in out] == ["ignore", "ignore"]
    assert cli.main(["import-references", str(REPO)]) == 0
    out = [json.loads(line) for line in capsys.readouterr().out.strip().splitlines()]
    assert [o["statut_import"] for o in out] == ["ignore"] * 5  # bibliothèque, tarif, dictionnaire, versions, fiscalité
    assert cli.main(["build-pack", str(tmp_path), "test"]) == 0
    # paquet renommé en phase 1 bis : il contient désormais tarif, dictionnaire et bibliothèque
    assert (tmp_path / "douane-guinee-pro-donnees-test.sqlite").is_file()
