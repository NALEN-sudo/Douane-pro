"""Fixtures : base PostgreSQL réelle (temporaire ou DGP_TEST_DATABASE_URL), migrations, import des textes."""
import os
import pathlib
import uuid

import pytest

REPO = pathlib.Path(__file__).resolve().parents[2]
_cluster = None
_url = os.environ.get("DGP_TEST_DATABASE_URL")
if not _url:
    from tests.pgtemp import TempCluster
    _cluster = TempCluster()
    _url = _cluster.start()

os.environ.update({
    "DGP_ENV": "test",
    "DGP_DATABASE_URL": _url,
    "DGP_JWT_SECRET": "test-" + "s" * 40,
    "DGP_RATE_LIMIT_PER_MINUTE": "0",
    "DGP_LOGIN_MAX_FAILURES": "5",
    "DGP_LOGIN_MAX_FAILURES_PER_IP": "1000",
})


def pytest_sessionfinish(session, exitstatus):
    if _cluster is not None:
        _cluster.stop()


@pytest.fixture(scope="session")
def alembic_cfg():
    from alembic.config import Config
    cfg = Config(str(REPO / "backend" / "alembic.ini"))
    cfg.set_main_option("script_location", str(REPO / "backend" / "migrations"))
    cfg.set_main_option("sqlalchemy.url", _url)
    cfg.attributes["configure_logger"] = False
    return cfg


@pytest.fixture(scope="session")
def migrated(alembic_cfg):
    from alembic import command
    command.upgrade(alembic_cfg, "head")
    return alembic_cfg


@pytest.fixture(scope="session")
def import_reports(migrated):
    """Import complet : textes structurés, données de référence (bibliothèque, tarif, dictionnaire, versions),
    puis référentiel fiscal (règles datées, régimes)."""
    from app.core.database import session_scope
    from app.services.fiscal_import import import_fiscal
    from app.services.import_service import import_all
    from app.services.reference_import import import_references
    db = session_scope()
    legal = import_all(db, REPO)
    db.commit()
    refs = import_references(db, REPO)
    db.commit()
    fiscal = import_fiscal(db, REPO)
    db.commit()
    db.close()
    return legal, refs, fiscal


@pytest.fixture(scope="session")
def imported(import_reports):
    """Rapports de l'import des textes structurés."""
    return import_reports[0]


@pytest.fixture(scope="session")
def reference_reports(import_reports):
    """Rapports de l'import des données de référence."""
    return import_reports[1]


@pytest.fixture(scope="session")
def fiscal_report(import_reports):
    """Rapport de l'import du référentiel fiscal."""
    return import_reports[2]


@pytest.fixture(scope="session")
def client(imported):
    from fastapi.testclient import TestClient
    from app.main import create_app
    with TestClient(create_app()) as c:
        yield c


@pytest.fixture
def db(migrated):
    from app.core.database import session_scope
    s = session_scope()
    yield s
    s.rollback()
    s.close()


@pytest.fixture
def new_user(client):
    """Crée un compte unique et renvoie (email, mot de passe)."""
    email = f"agent-{uuid.uuid4().hex[:10]}@exemple.gn"
    pw = "MotDePasse2026"
    r = client.post("/api/v1/auth/register", json={"email": email, "full_name": "Agent Test", "password": pw})
    assert r.status_code == 201, r.text
    return email, pw


def login(client, email, pw):
    r = client.post("/api/v1/auth/login", json={"email": email, "password": pw})
    assert r.status_code == 200, r.text
    return r.json()


def grant(email: str, role_code: str) -> None:
    from sqlalchemy import select
    from app.core.database import session_scope
    from app.models import Role, User
    s = session_scope()
    u = s.scalar(select(User).where(User.email == email))
    u.roles.append(s.scalar(select(Role).where(Role.code == role_code)))
    s.commit()
    s.close()
