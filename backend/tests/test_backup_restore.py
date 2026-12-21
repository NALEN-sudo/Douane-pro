"""Sauvegarde chiffrée puis restauration dans une base distincte (§17 : tests de restauration)."""
import glob
import pathlib
import shutil
import subprocess

import pytest
from sqlalchemy import create_engine, text

from tests.conftest import REPO


def _bin(name):
    return shutil.which(name) or next(iter(sorted(glob.glob(f"/usr/lib/postgresql/*/bin/{name}"), reverse=True)), None)


@pytest.mark.skipif(not (_bin("pg_dump") and shutil.which("openssl")), reason="pg_dump ou openssl absent")
def test_backup_and_restore(imported, migrated, tmp_path):
    url = migrated.get_main_option("sqlalchemy.url")
    libpq = url.replace("postgresql+psycopg://", "postgresql://")
    target = libpq.rsplit("/", 1)[0] + "/dgp_restore"
    admin = create_engine(url.rsplit("/", 1)[0] + "/postgres", isolation_level="AUTOCOMMIT")
    with admin.connect() as c:
        c.execute(text("DROP DATABASE IF EXISTS dgp_restore"))
        c.execute(text("CREATE DATABASE dgp_restore"))
    passfile = tmp_path / "pass"
    passfile.write_text("phrase-de-passe-de-test-suffisamment-longue")
    env = {"PATH": "/usr/bin:/bin", "DATABASE_URL": libpq, "BACKUP_DIR": str(tmp_path / "sauv"),
           "PASSPHRASE_FILE": str(passfile), "PG_DUMP": _bin("pg_dump"), "PG_RESTORE": _bin("pg_restore")}
    out = subprocess.run([str(REPO / "scripts/backup/sauvegarder.sh")], env=env, check=True, capture_output=True, text=True)
    dump = pathlib.Path(out.stdout.strip().splitlines()[-1])
    assert dump.is_file() and dump.with_name(dump.name + ".sha256").is_file()
    assert b"PGDMP" not in dump.read_bytes()[:64]   # le fichier est chiffré, pas un dump en clair
    subprocess.run([str(REPO / "scripts/backup/restaurer.sh"), str(dump)], env=dict(env, TARGET_URL=target),
                   check=True, capture_output=True, text=True)
    src = create_engine(url)
    dst = create_engine(url.rsplit("/", 1)[0] + "/dgp_restore")
    q = "SELECT (SELECT count(*) FROM legal_articles), (SELECT count(*) FROM legal_versions), (SELECT count(*) FROM roles)"
    with src.connect() as a, dst.connect() as b:
        assert a.execute(text(q)).one() == b.execute(text(q)).one()
        assert b.execute(text("SELECT count(*) FROM legal_versions WHERE search_vector @@ "
                              "websearch_to_tsquery('fr_unaccent', 'entrepot')")).scalar() > 10
    # Une empreinte falsifiée bloque la restauration
    dump.with_name(dump.name + ".sha256").write_text("0" * 64 + "  " + dump.name + "\n")
    r = subprocess.run([str(REPO / "scripts/backup/restaurer.sh"), str(dump)], env=dict(env, TARGET_URL=target),
                       capture_output=True, text=True)
    assert r.returncode == 3
    src.dispose(); dst.dispose()
    with admin.connect() as c:
        c.execute(text("DROP DATABASE dgp_restore"))
