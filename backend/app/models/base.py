import enum
from datetime import datetime, timezone

from sqlalchemy import DateTime, MetaData
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column

NAMING = {
    "ix": "ix_%(column_0_label)s",
    "uq": "uq_%(table_name)s_%(column_0_name)s",
    "ck": "ck_%(table_name)s_%(constraint_name)s",
    "fk": "fk_%(table_name)s_%(column_0_name)s_%(referred_table_name)s",
    "pk": "pk_%(table_name)s",
}


class Base(DeclarativeBase):
    metadata = MetaData(naming_convention=NAMING)


def utcnow() -> datetime:
    return datetime.now(timezone.utc)


class Status(str, enum.Enum):
    """Statuts des données réglementaires (§10 du cahier des charges)."""
    brouillon = "brouillon"
    importe = "importe"
    a_verifier = "a_verifier"
    valide = "valide"
    publie = "publie"
    abroge = "abroge"
    archive = "archive"


STATUS_LABELS = {
    "brouillon": "Brouillon", "importe": "Importé", "a_verifier": "À vérifier", "valide": "Validé",
    "publie": "Publié", "abroge": "Abrogé", "archive": "Archivé",
}

# Statuts servis par l'API publique (décision D-005)
PUBLIC_STATUSES = ("importe", "a_verifier", "valide", "publie", "abroge")


class CreatedAt:
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, nullable=False)
