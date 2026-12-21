"""Référentiel fiscal (module 08) et simulations du calculateur (module 09).

Règles : chaque règle fiscale cite sa source et, quand l'assiette n'est pas écrite dans un texte,
l'interprétation retenue ; les dates de début et de fin sont celles des textes (vide = inconnue ou
ouverte) ; aucune règle n'est supprimée, une règle remplacée reçoit une date de fin (§10).
Montants et taux en numeric (décision D-012).
"""
import uuid
from datetime import date, datetime
from decimal import Decimal

from sqlalchemy import (CheckConstraint, Date, DateTime, ForeignKey, Integer, Numeric, String, Text,
                        UniqueConstraint)
from sqlalchemy.dialects.postgresql import JSONB, UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base, CreatedAt
from app.models.legal import STATUS_CHECK

FLOWS = ("entree", "sortie", "declaration")
CALC_TYPES = ("ad_valorem", "specifique_poids", "specifique_quantite", "forfait_declaration")
RATE_SOURCES = ("tarif", "liste", "regle", "regime_fiscal")
BASES = ("valeur_douane", "valeur_douane_plus_droits", "fob", "poids_net_tonnes", "quantite", "declaration", "inconnue")
NATURES = ("droit_commun", "franchise", "liste", "particulier", "inconnue")


def _in(col: str, values: tuple[str, ...]) -> str:
    return f"{col} IN (" + ",".join(f"'{v}'" for v in values) + ")"


class FiscalTax(Base):
    """Sigle d'un droit, d'une taxe ou d'une redevance (arrêté A/2020/517, art. 2, et tarif)."""
    __tablename__ = "fiscal_taxes"
    id: Mapped[int] = mapped_column(primary_key=True)
    code: Mapped[str] = mapped_column(String(8), unique=True)
    label: Mapped[str] = mapped_column(String(160))
    rate_text: Mapped[str | None] = mapped_column(String(32), nullable=True)
    source_reference: Mapped[str] = mapped_column(Text)


class FiscalRule(CreatedAt, Base):
    """Règle fiscale datée : taux (ou origine du taux), assiette, ordre, période, priorité, source, statut."""
    __tablename__ = "fiscal_rules"
    id: Mapped[int] = mapped_column(primary_key=True)
    code: Mapped[str] = mapped_column(String(32), unique=True)
    tax_code: Mapped[str] = mapped_column(String(8), index=True)
    label: Mapped[str] = mapped_column(String(160))
    flow: Mapped[str] = mapped_column(String(12))
    calc_type: Mapped[str] = mapped_column(String(24))
    rate_source: Mapped[str] = mapped_column(String(16))
    rate_percent: Mapped[Decimal | None] = mapped_column(Numeric(9, 4), nullable=True)
    amount: Mapped[Decimal | None] = mapped_column(Numeric(18, 2), nullable=True)
    unit: Mapped[str | None] = mapped_column(String(32), nullable=True)
    base: Mapped[str] = mapped_column(String(32))
    calc_order: Mapped[int] = mapped_column(Integer)
    valid_from: Mapped[date | None] = mapped_column(Date, nullable=True)
    valid_to: Mapped[date | None] = mapped_column(Date, nullable=True)
    priority: Mapped[int] = mapped_column(Integer)
    status: Mapped[str] = mapped_column(String(16))
    source_document: Mapped[str] = mapped_column(String(64))
    source_reference: Mapped[str] = mapped_column(Text)
    source_page: Mapped[int | None] = mapped_column(Integer, nullable=True)
    base_reference: Mapped[str | None] = mapped_column(Text, nullable=True)
    interpretation: Mapped[str | None] = mapped_column(Text, nullable=True)
    note: Mapped[str | None] = mapped_column(Text, nullable=True)
    validated_by: Mapped[str | None] = mapped_column(String(120), nullable=True)
    validated_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    rates: Mapped[list["FiscalRuleRate"]] = relationship(back_populates="rule", lazy="selectin",
                                                         order_by="FiscalRuleRate.hs_code")
    __table_args__ = (
        CheckConstraint(STATUS_CHECK, name="status"),
        CheckConstraint(_in("flow", FLOWS), name="flow"),
        CheckConstraint(_in("calc_type", CALC_TYPES), name="calc_type"),
        CheckConstraint(_in("rate_source", RATE_SOURCES), name="rate_source"),
        CheckConstraint(_in("base", BASES), name="base"),
        CheckConstraint("valid_to IS NULL OR valid_from IS NULL OR valid_to >= valid_from", name="periode"),
        CheckConstraint("rate_percent IS NULL OR (rate_percent >= 0 AND rate_percent <= 1000)", name="taux"),
        CheckConstraint("amount IS NULL OR amount >= 0", name="montant"),
    )


class FiscalRuleRate(Base):
    """Taux d'une règle par ligne tarifaire (listes des notes circulaires), tel qu'imprimé."""
    __tablename__ = "fiscal_rule_rates"
    id: Mapped[int] = mapped_column(primary_key=True)
    rule_id: Mapped[int] = mapped_column(ForeignKey("fiscal_rules.id", ondelete="CASCADE"), index=True)
    hs_code: Mapped[str] = mapped_column(String(16), index=True)
    rate_percent: Mapped[Decimal] = mapped_column(Numeric(9, 4))
    printed_value: Mapped[str] = mapped_column(String(32))
    printed_code: Mapped[str] = mapped_column(String(16))
    designation: Mapped[str] = mapped_column(Text)
    list_name: Mapped[str] = mapped_column(String(32))
    list_number: Mapped[int] = mapped_column(Integer)
    pdf_page: Mapped[int | None] = mapped_column(Integer, nullable=True)
    in_tariff: Mapped[bool] = mapped_column(default=True)
    note: Mapped[str | None] = mapped_column(Text, nullable=True)
    status: Mapped[str] = mapped_column(String(16))
    rule: Mapped[FiscalRule] = relationship(back_populates="rates")
    __table_args__ = (
        UniqueConstraint("rule_id", "hs_code"),
        CheckConstraint(STATUS_CHECK, name="status"),
        CheckConstraint("rate_percent >= 0 AND rate_percent <= 1000", name="taux"),
    )


class CustomsRegime(Base):
    """Régime douanier (arrêté A/2020/517, annexe A)."""
    __tablename__ = "customs_regimes"
    id: Mapped[int] = mapped_column(primary_key=True)
    code: Mapped[str] = mapped_column(String(4), unique=True)
    label: Mapped[str] = mapped_column(Text)
    group_label: Mapped[str | None] = mapped_column(String(160), nullable=True)
    legal_basis: Mapped[str | None] = mapped_column(Text, nullable=True)
    status: Mapped[str] = mapped_column(String(16))
    __table_args__ = (CheckConstraint(STATUS_CHECK, name="status"),)


class AdditionalCode(Base):
    """Code additionnel (arrêté A/2020/517, annexe B)."""
    __tablename__ = "additional_codes"
    id: Mapped[int] = mapped_column(primary_key=True)
    code: Mapped[str] = mapped_column(String(3), unique=True)
    label: Mapped[str] = mapped_column(Text)
    group_label: Mapped[str | None] = mapped_column(String(160), nullable=True)
    legal_basis: Mapped[str | None] = mapped_column(Text, nullable=True)
    status: Mapped[str] = mapped_column(String(16))
    __table_args__ = (CheckConstraint(STATUS_CHECK, name="status"),)


class RegimeTaxSet(Base):
    """Droits et taxes dus pour un régime et un code additionnel (arrêté A/2020/517, annexe C)."""
    __tablename__ = "regime_tax_sets"
    id: Mapped[int] = mapped_column(primary_key=True)
    regime_code: Mapped[str] = mapped_column(String(4))
    additional_code: Mapped[str] = mapped_column(String(3))
    label: Mapped[str] = mapped_column(Text)
    taxes_text: Mapped[str | None] = mapped_column(Text, nullable=True)
    nature: Mapped[str] = mapped_column(String(16))
    components: Mapped[list] = mapped_column(JSONB, default=list)
    legal_basis: Mapped[str | None] = mapped_column(Text, nullable=True)
    source_document: Mapped[str] = mapped_column(String(64))
    status: Mapped[str] = mapped_column(String(16))
    __table_args__ = (
        UniqueConstraint("regime_code", "additional_code"),
        CheckConstraint(STATUS_CHECK, name="status"),
        CheckConstraint(_in("nature", NATURES), name="nature"),
    )


class Calculation(CreatedAt, Base):
    """Simulation enregistrée : données saisies, résultat, version des règles (recalcul possible)."""
    __tablename__ = "calculations"
    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), index=True)
    declaration_date: Mapped[date] = mapped_column(Date)
    input: Mapped[dict] = mapped_column(JSONB)
    result: Mapped[dict] = mapped_column(JSONB)
    status: Mapped[str] = mapped_column(String(16))
    referential: Mapped[str] = mapped_column(String(64))
    __table_args__ = (CheckConstraint("status IN ('complet','incomplet','bloque')", name="status"),)
