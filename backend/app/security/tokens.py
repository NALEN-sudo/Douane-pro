"""Jetons d'accès JWT et jetons de rafraîchissement opaques (décision D-007)."""
import hashlib
import secrets
import uuid
from datetime import datetime, timedelta, timezone

import jwt

from app.core.config import get_settings


def create_access_token(user_id: uuid.UUID, roles: list[str]) -> tuple[str, int]:
    s = get_settings()
    now = datetime.now(timezone.utc)
    exp = now + timedelta(minutes=s.access_token_minutes)
    payload = {"sub": str(user_id), "roles": roles, "iat": now, "exp": exp, "iss": s.jwt_issuer, "typ": "access"}
    return jwt.encode(payload, s.jwt_secret, algorithm=s.jwt_algorithm), s.access_token_minutes * 60


def decode_access_token(token: str) -> dict:
    s = get_settings()
    data = jwt.decode(token, s.jwt_secret, algorithms=[s.jwt_algorithm], issuer=s.jwt_issuer,
                      options={"require": ["exp", "iat", "sub", "iss"]})
    if data.get("typ") != "access":
        raise jwt.InvalidTokenError("type de jeton inattendu")
    return data


def new_refresh_token() -> tuple[str, str]:
    """Renvoie (jeton à remettre au client, empreinte à stocker)."""
    raw = secrets.token_urlsafe(48)
    return raw, hash_refresh_token(raw)


def hash_refresh_token(raw: str) -> str:
    return hashlib.sha256(raw.encode()).hexdigest()
