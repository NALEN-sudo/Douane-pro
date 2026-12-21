"""Dépendances FastAPI : utilisateur courant et contrôle des permissions côté serveur."""
import uuid

import jwt
from fastapi import Depends, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from app.core.database import get_session
from app.core.errors import AppError
from app.models import User
from app.security.rbac import ROLES

_bearer = HTTPBearer(auto_error=False)
VISITOR_PERMISSIONS = set(ROLES["visiteur"][2])


def client_ip(request: Request) -> str:
    return request.client.host if request.client else "inconnu"


def current_user_optional(creds: HTTPAuthorizationCredentials | None = Depends(_bearer),
                          db: Session = Depends(get_session)) -> User | None:
    if creds is None:
        return None
    try:
        data = jwt_payload(creds.credentials)
        user = db.get(User, uuid.UUID(data["sub"]))
    except (jwt.PyJWTError, ValueError, KeyError):
        raise AppError(401, "invalid_token", "Jeton invalide ou expiré", headers={"WWW-Authenticate": "Bearer"})
    if user is None or not user.is_active:
        raise AppError(401, "invalid_token", "Compte introuvable ou désactivé", headers={"WWW-Authenticate": "Bearer"})
    return user


def jwt_payload(token: str) -> dict:
    from app.security.tokens import decode_access_token
    return decode_access_token(token)


def current_user(user: User | None = Depends(current_user_optional)) -> User:
    if user is None:
        raise AppError(401, "authentication_required", "Authentification requise", headers={"WWW-Authenticate": "Bearer"})
    return user


def require_permission(code: str):
    """Exige une permission. Les visiteurs anonymes ont les permissions du rôle « visiteur »."""
    def checker(user: User | None = Depends(current_user_optional)) -> User | None:
        perms = user.permission_codes if user else VISITOR_PERMISSIONS
        if code not in perms:
            if user is None:
                raise AppError(401, "authentication_required", "Authentification requise", headers={"WWW-Authenticate": "Bearer"})
            raise AppError(403, "forbidden", "Permission insuffisante", details={"permission": code})
        return user
    return checker
