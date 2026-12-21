"""Inscription, connexion, rotation des jetons, déconnexion (décision D-007)."""
import uuid
from datetime import datetime, timedelta, timezone

from sqlalchemy import func, select, update
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.errors import AppError
from app.models import LoginAttempt, RefreshToken, Role, User
from app.security import passwords, tokens
from app.security.rbac import DEFAULT_ROLE
from app.services import audit


def _now() -> datetime:
    return datetime.now(timezone.utc)


def register(db: Session, email: str, full_name: str, password: str, ip: str) -> User:
    email = email.strip().lower()
    if db.scalar(select(User.id).where(func.lower(User.email) == email)):
        raise AppError(409, "email_taken", "Un compte existe déjà avec cette adresse")
    role = db.scalar(select(Role).where(Role.code == DEFAULT_ROLE))
    user = User(email=email, full_name=full_name.strip(), password_hash=passwords.hash_password(password), roles=[role])
    db.add(user)
    db.flush()
    audit.record(db, "auth.register", actor=user.id, entity_type="user", entity_id=str(user.id), ip=ip)
    return user


def _throttled(db: Session, email: str, ip: str) -> bool:
    s = get_settings()
    since = _now() - timedelta(seconds=s.login_window_seconds)
    by_account = db.scalar(select(func.count()).select_from(LoginAttempt).where(
        LoginAttempt.identifier == email, LoginAttempt.success.is_(False), LoginAttempt.at >= since))
    by_ip = db.scalar(select(func.count()).select_from(LoginAttempt).where(
        LoginAttempt.ip == ip, LoginAttempt.success.is_(False), LoginAttempt.at >= since))
    return by_account >= s.login_max_failures or by_ip >= s.login_max_failures_per_ip


def _issue(db: Session, user: User, family: uuid.UUID, ip: str, user_agent: str | None) -> tuple[dict, RefreshToken]:
    s = get_settings()
    access, ttl = tokens.create_access_token(user.id, [r.code for r in user.roles])
    raw, digest = tokens.new_refresh_token()
    rt = RefreshToken(user_id=user.id, family_id=family, token_hash=digest, issued_at=_now(),
                      expires_at=_now() + timedelta(days=s.refresh_token_days), ip=ip, user_agent=(user_agent or "")[:255])
    db.add(rt)
    db.flush()
    return {"access_token": access, "refresh_token": raw, "expires_in": ttl}, rt


def login(db: Session, email: str, password: str, ip: str, user_agent: str | None) -> dict:
    email = email.strip().lower()
    if _throttled(db, email, ip):
        audit.record(db, "auth.login.throttled", ip=ip, email=email)
        db.commit()  # la trace doit survivre au rejet de la requête
        raise AppError(429, "too_many_attempts", "Trop de tentatives. Réessayez plus tard.",
                       headers={"Retry-After": str(get_settings().login_window_seconds)})
    user = db.scalar(select(User).where(func.lower(User.email) == email))
    ok = passwords.verify_password(user.password_hash if user else passwords.DUMMY_HASH, password)
    ok = ok and user is not None and user.is_active
    db.add(LoginAttempt(identifier=email, ip=ip, success=ok, at=_now()))
    if not ok:
        audit.record(db, "auth.login.failed", ip=ip, email=email)
        db.commit()  # la tentative échouée doit être comptée même si la requête est rejetée
        raise AppError(401, "invalid_credentials", "Adresse ou mot de passe incorrect")
    if passwords.needs_rehash(user.password_hash):
        user.password_hash = passwords.hash_password(password)
    user.last_login_at = _now()
    out, _ = _issue(db, user, uuid.uuid4(), ip, user_agent)
    audit.record(db, "auth.login", actor=user.id, ip=ip)
    return out


def refresh(db: Session, raw: str, ip: str, user_agent: str | None) -> dict:
    digest = tokens.hash_refresh_token(raw)
    rt = db.scalar(select(RefreshToken).where(RefreshToken.token_hash == digest).with_for_update())
    if rt is None:
        raise AppError(401, "invalid_refresh_token", "Session expirée, reconnectez-vous")
    if rt.revoked_at is not None:
        # Réutilisation d'un jeton déjà tourné : vol probable, on révoque toute la famille
        db.execute(update(RefreshToken).where(RefreshToken.family_id == rt.family_id, RefreshToken.revoked_at.is_(None))
                   .values(revoked_at=_now()))
        audit.record(db, "auth.refresh.reuse_detected", actor=rt.user_id, ip=ip, family=str(rt.family_id))
        db.commit()
        raise AppError(401, "invalid_refresh_token", "Session révoquée, reconnectez-vous")
    if rt.expires_at <= _now():
        raise AppError(401, "invalid_refresh_token", "Session expirée, reconnectez-vous")
    user = db.get(User, rt.user_id)
    if user is None or not user.is_active:
        raise AppError(401, "invalid_refresh_token", "Compte désactivé")
    out, new = _issue(db, user, rt.family_id, ip, user_agent)
    rt.revoked_at = _now()
    rt.replaced_by_id = new.id
    return out


def logout(db: Session, raw: str, user: User) -> None:
    rt = db.scalar(select(RefreshToken).where(RefreshToken.token_hash == tokens.hash_refresh_token(raw)))
    if rt is not None and rt.user_id == user.id:
        db.execute(update(RefreshToken).where(RefreshToken.family_id == rt.family_id, RefreshToken.revoked_at.is_(None))
                   .values(revoked_at=_now()))
    audit.record(db, "auth.logout", actor=user.id)
