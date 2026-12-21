"""Application FastAPI de DOUANE GUINÉE PRO. Documentation : /api/docs (Swagger) et /api/openapi.json.

Lancement : uvicorn app.main:create_app --factory
"""
import logging

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.api.v1.routes import router
from app.core import errors
from app.core.config import get_settings
from app.core.middleware import RateLimitMiddleware, RequestContextMiddleware

DESCRIPTION = """API de DOUANE GUINÉE PRO, **application non officielle** d'assistance douanière.

Les textes sont servis avec leur statut (Importé, À vérifier, Validé, Publié). Seule la version publiée
au Journal officiel de la République de Guinée fait foi.

Erreurs : `{"error": {"code": "...", "message": "...", "details": ...}}`.

© 2026 NALEN KEITA. Tous droits réservés. Contact : +224 622 26 02 00."""

AUTEUR = {"name": "NALEN KEITA"}


def create_app() -> FastAPI:
    s = get_settings()
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s %(message)s")
    app = FastAPI(title="DOUANE GUINÉE PRO", version="0.1.0", description=DESCRIPTION, contact=AUTEUR,
                  docs_url="/api/docs", redoc_url=None, openapi_url="/api/openapi.json")
    errors.install(app)
    app.add_middleware(RateLimitMiddleware, per_minute=s.rate_limit_per_minute)
    app.add_middleware(RequestContextMiddleware)
    if s.cors_origins:
        app.add_middleware(CORSMiddleware, allow_origins=s.cors_origins, allow_methods=["GET", "POST"],
                           allow_headers=["Authorization", "Content-Type"])
    app.include_router(router)
    return app


# Lancement : uvicorn app.main:create_app --factory
