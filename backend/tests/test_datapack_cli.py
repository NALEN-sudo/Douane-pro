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
    row = con.execute("SELECT number, pdf_start, printed_start, status_label FROM articles WHERE id IN "
                      "(SELECT rowid FROM articles_fts WHERE articles_fts MATCH '\"rayon des douanes comprend\"')").fetchone()
    assert row == ("59", 36, 39, "Importé")
    assert con.execute("SELECT count(*) FROM refs").fetchone()[0] >= 197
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
    assert cli.main(["build-pack", str(tmp_path), "test"]) == 0
    assert (tmp_path / "douane-guinee-pro-juridique-test.sqlite").is_file()
