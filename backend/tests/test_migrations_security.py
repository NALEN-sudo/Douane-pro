"""Migrations (descente, remontée, cohérence avec les modèles) et contrôles de sécurité transverses."""
import pathlib
import re

import pytest
from sqlalchemy import create_engine, text


def test_models_match_migrations(migrated):
    """Aucune différence entre les modèles SQLAlchemy et le schéma produit par les migrations."""
    from alembic.autogenerate import compare_metadata
    from alembic.migration import MigrationContext
    from app.models import Base
    eng = create_engine(migrated.get_main_option("sqlalchemy.url"))
    with eng.connect() as c:
        diff = compare_metadata(MigrationContext.configure(c, opts={"compare_type": True}), Base.metadata)
    assert diff == []


def test_downgrade_then_upgrade_on_fresh_database(migrated):
    """Tests de migration sur une base séparée : base vide -> tête -> base vide -> tête."""
    from alembic import command
    from alembic.config import Config
    url = migrated.get_main_option("sqlalchemy.url")
    admin = create_engine(url.rsplit("/", 1)[0] + "/postgres", isolation_level="AUTOCOMMIT")
    with admin.connect() as c:
        c.execute(text("DROP DATABASE IF EXISTS dgp_migr"))
        c.execute(text("CREATE DATABASE dgp_migr"))
    cfg = Config(migrated.config_file_name)
    cfg.set_main_option("script_location", migrated.get_main_option("script_location"))
    cfg.set_main_option("sqlalchemy.url", url.rsplit("/", 1)[0] + "/dgp_migr")
    cfg.attributes["configure_logger"] = False
    command.upgrade(cfg, "head")
    command.downgrade(cfg, "base")
    command.upgrade(cfg, "head")
    eng = create_engine(cfg.get_main_option("sqlalchemy.url"))
    with eng.connect() as c:
        assert c.execute(text("SELECT count(*) FROM roles")).scalar() == 8
    eng.dispose()
    with admin.connect() as c:
        c.execute(text("DROP DATABASE dgp_migr"))


def test_settings_refuse_weak_secret(monkeypatch):
    from pydantic import ValidationError
    from app.core.config import Settings
    with pytest.raises(ValidationError):
        Settings(jwt_secret="court")


def test_no_secret_in_source():
    """Aucune clé ni mot de passe en dur dans le code du backend."""
    root = pathlib.Path(__file__).resolve().parents[1] / "app"
    pattern = re.compile(r"(api[_-]?key|secret|password)\s*=\s*['\"][^'\"]{8,}['\"]", re.I)
    offenders = [str(p) for p in root.rglob("*.py") if pattern.search(p.read_text())]
    assert offenders == []


def test_rate_limit_middleware():
    from fastapi import FastAPI
    from fastapi.testclient import TestClient
    from app.core.middleware import RateLimitMiddleware
    app = FastAPI()
    app.add_middleware(RateLimitMiddleware, per_minute=3)

    @app.get("/api/ping")
    def ping():
        return {"ok": True}
    c = TestClient(app)
    codes = [c.get("/api/ping").status_code for _ in range(4)]
    assert codes == [200, 200, 200, 429]


def test_reference_extraction_ignores_external_texts():
    from app.services.import_service import find_references
    assert find_references("conformément à l'article 72 de la Constitution") == []
    assert find_references("aux articles 63-1, 74-1, 89 et 108-2 ci-dessus") == [
        ("63-1", "63"), ("74-1", "74"), ("89", "89"), ("108-2", "108")]
    assert find_references("prévu à l'article 356 bis") == [("356 bis", "356 bis")]


def test_import_refuses_altered_or_missing_source(migrated, db):
    """Une source dont l'empreinte ne correspond pas au manifeste, ou absente, n'est jamais importée."""
    import json
    from app.core.errors import AppError
    from app.services.import_service import import_document
    from tests.conftest import REPO
    m = json.loads((REPO / "data/extracted/documents.json").read_text())[0]
    with pytest.raises(AppError) as e:
        import_document(db, REPO, dict(m, code="essai-empreinte", sha256="0" * 64))
    assert e.value.code == "checksum_mismatch"
    with pytest.raises(AppError) as e:
        import_document(db, REPO, dict(m, code="essai-absent", source="documents/official/absent.pdf"))
    assert e.value.code == "missing_file"
