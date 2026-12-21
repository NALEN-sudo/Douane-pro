"""Journalisation des actions sensibles (§13)."""
import uuid

from sqlalchemy.orm import Session

from app.models import AuditLog


def record(db: Session, action: str, *, actor: uuid.UUID | None = None, entity_type: str | None = None,
           entity_id: str | None = None, ip: str | None = None, **details) -> None:
    db.add(AuditLog(action=action, actor_user_id=actor, entity_type=entity_type, entity_id=entity_id,
                    ip=ip, details=details))
