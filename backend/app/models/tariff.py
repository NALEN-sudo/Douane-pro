"""Nomenclature et tarif (phase 3 du cahier des charges, noms du DATABASE_SCHEMA).

Règles : codes tarifaires en texte (jamais en nombre) ; taux en numeric ; chaque valeur garde le texte
imprimé dans la source, la page et un statut. Une valeur dont l'unité n'est pas précisée par la source
(ex. accise « 334 ») reste en texte, sans taux numérique.
"""
from decimal import Decimal

from sqlalchemy import (CheckConstraint, Computed, Date, ForeignKey, Index, Integer, Numeric, String, Text,
                        UniqueConstraint)
from sqlalchemy.dialects.postgresql import JSONB, TSVECTOR
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base, CreatedAt
from app.models.legal import STATUS_CHECK


class TariffVersion(CreatedAt, Base):
    """Version du tarif (ex. TEC CEDEAO SH 2022, version Guinée)."""
    __tablename__ = "tariff_versions"
    id: Mapped[int] = mapped_column(primary_key=True)
    code: Mapped[str] = mapped_column(String(64), unique=True)
    title: Mapped[str] = mapped_column(String(255))
    hs_edition: Mapped[str] = mapped_column(String(16))
    valid_from = mapped_column(Date, nullable=True)
    status: Mapped[str] = mapped_column(String(16))
    source_file_id: Mapped[int | None] = mapped_column(ForeignKey("source_files.id"), nullable=True)
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    __table_args__ = (CheckConstraint(STATUS_CHECK, name="status"),)


class HsSection(Base):
    __tablename__ = "hs_sections"
    id: Mapped[int] = mapped_column(primary_key=True)
    tariff_version_id: Mapped[int] = mapped_column(ForeignKey("tariff_versions.id", ondelete="CASCADE"), index=True)
    number: Mapped[int] = mapped_column(Integer)
    roman: Mapped[str] = mapped_column(String(8))
    title: Mapped[str] = mapped_column(Text)
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    pdf_page: Mapped[int | None] = mapped_column(Integer, nullable=True)
    __table_args__ = (UniqueConstraint("tariff_version_id", "number"),)


class HsChapter(Base):
    __tablename__ = "hs_chapters"
    id: Mapped[int] = mapped_column(primary_key=True)
    tariff_version_id: Mapped[int] = mapped_column(ForeignKey("tariff_versions.id", ondelete="CASCADE"), index=True)
    section_id: Mapped[int | None] = mapped_column(ForeignKey("hs_sections.id", ondelete="CASCADE"), nullable=True)
    number: Mapped[int] = mapped_column(Integer)
    title: Mapped[str] = mapped_column(Text)
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    pdf_page: Mapped[int | None] = mapped_column(Integer, nullable=True)
    __table_args__ = (UniqueConstraint("tariff_version_id", "number"),)


class HsCode(Base):
    """Position (« 01.01 ») ou ligne tarifaire (« 0101.21.00.00 »)."""
    __tablename__ = "hs_codes"
    id: Mapped[int] = mapped_column(primary_key=True)
    tariff_version_id: Mapped[int] = mapped_column(ForeignKey("tariff_versions.id", ondelete="CASCADE"), index=True)
    chapter_id: Mapped[int] = mapped_column(ForeignKey("hs_chapters.id", ondelete="CASCADE"), index=True)
    kind: Mapped[str] = mapped_column(String(8))  # position | ligne
    code: Mapped[str] = mapped_column(String(16))
    code_digits: Mapped[str] = mapped_column(String(10), index=True)
    position: Mapped[str] = mapped_column(String(5))
    level: Mapped[int] = mapped_column(Integer, default=0)
    label: Mapped[str] = mapped_column(Text)
    parent_labels: Mapped[list] = mapped_column(JSONB, default=list)
    position_label: Mapped[str | None] = mapped_column(Text, nullable=True)
    unit: Mapped[str | None] = mapped_column(String(16), nullable=True)
    category: Mapped[str | None] = mapped_column(String(4), nullable=True)
    pdf_page: Mapped[int | None] = mapped_column(Integer, nullable=True)
    status: Mapped[str] = mapped_column(String(16))
    search_text: Mapped[str] = mapped_column(Text)
    search_vector = mapped_column(TSVECTOR, Computed("to_tsvector('fr_unaccent'::regconfig, search_text)", persisted=True))
    taxes: Mapped[list["NationalTariff"]] = relationship(lazy="selectin", order_by="NationalTariff.sort_order")
    __table_args__ = (
        UniqueConstraint("tariff_version_id", "code"),
        CheckConstraint("kind IN ('position','ligne')", name="kind"),
        CheckConstraint(STATUS_CHECK, name="status"),
        Index("ix_hs_codes_search", "search_vector", postgresql_using="gin"),
    )


class TaxType(Base):
    """Droit ou taxe d'une colonne du tarif (DD, RTL, AC, TVA, PC, CA, DFE)."""
    __tablename__ = "tax_types"
    id: Mapped[int] = mapped_column(primary_key=True)
    code: Mapped[str] = mapped_column(String(8), unique=True)
    label: Mapped[str] = mapped_column(String(120))
    flow: Mapped[str] = mapped_column(String(8))  # entree | sortie
    sort_order: Mapped[int] = mapped_column(Integer)
    sources: Mapped[list] = mapped_column(JSONB, default=list)
    note: Mapped[str | None] = mapped_column(Text, nullable=True)
    status: Mapped[str] = mapped_column(String(16))
    __table_args__ = (CheckConstraint(STATUS_CHECK, name="status"), CheckConstraint("flow IN ('entree','sortie')", name="flow"))


class NationalTariff(Base):
    """Valeur d'un droit ou d'une taxe pour une ligne tarifaire, telle qu'imprimée dans la source."""
    __tablename__ = "national_tariffs"
    id: Mapped[int] = mapped_column(primary_key=True)
    hs_code_id: Mapped[int] = mapped_column(ForeignKey("hs_codes.id", ondelete="CASCADE"), index=True)
    tax_type_id: Mapped[int] = mapped_column(ForeignKey("tax_types.id"), index=True)
    sort_order: Mapped[int] = mapped_column(Integer)
    printed_value: Mapped[str] = mapped_column(String(16))
    rate_percent: Mapped[Decimal | None] = mapped_column(Numeric(9, 4), nullable=True)
    exempt: Mapped[bool] = mapped_column(default=False)
    status: Mapped[str] = mapped_column(String(16))
    note: Mapped[str | None] = mapped_column(Text, nullable=True)
    tax_type: Mapped[TaxType] = relationship(lazy="joined")
    __table_args__ = (
        UniqueConstraint("hs_code_id", "tax_type_id"),
        CheckConstraint(STATUS_CHECK, name="status"),
        CheckConstraint("rate_percent IS NULL OR (rate_percent >= 0 AND rate_percent <= 1000)", name="taux"),
    )


class GlossaryTerm(CreatedAt, Base):
    """Terme du dictionnaire douanier, toujours rattaché à sa source."""
    __tablename__ = "glossary"
    id: Mapped[int] = mapped_column(primary_key=True)
    term: Mapped[str] = mapped_column(String(160))
    definition: Mapped[str] = mapped_column(Text)
    document_code: Mapped[str] = mapped_column(String(64))
    article_number: Mapped[str | None] = mapped_column(String(16), nullable=True)
    item_number: Mapped[int | None] = mapped_column(Integer, nullable=True)
    pdf_page: Mapped[int | None] = mapped_column(Integer, nullable=True)
    status: Mapped[str] = mapped_column(String(16))
    search_vector = mapped_column(TSVECTOR, Computed("to_tsvector('fr_unaccent'::regconfig, term || ' ' || definition)",
                                                     persisted=True))
    __table_args__ = (
        UniqueConstraint("document_code", "term"),
        CheckConstraint(STATUS_CHECK, name="status"),
        Index("ix_glossary_search", "search_vector", postgresql_using="gin"),
    )
