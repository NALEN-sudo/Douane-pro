"""Bibliothèque juridique versionnée (décision D-004)."""
from datetime import date, datetime

from sqlalchemy import CheckConstraint, Computed, Date, DateTime, ForeignKey, Index, Integer, Numeric, String, Text, UniqueConstraint
from sqlalchemy.dialects.postgresql import TSVECTOR
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base, CreatedAt

STATUS_CHECK = "status IN ('brouillon','importe','a_verifier','valide','publie','abroge','archive')"


class SourceFile(CreatedAt, Base):
    """Document original (fichier versé dans documents/official)."""
    __tablename__ = "source_files"
    id: Mapped[int] = mapped_column(primary_key=True)
    filename: Mapped[str] = mapped_column(String(255))
    sha256: Mapped[str] = mapped_column(String(64), unique=True)
    page_count: Mapped[int] = mapped_column(Integer)
    kind: Mapped[str] = mapped_column(String(16))  # pdf_texte | pdf_scan
    printed_page_offset: Mapped[int] = mapped_column(Integer, default=0)


class SourcePage(Base):
    __tablename__ = "source_pages"
    id: Mapped[int] = mapped_column(primary_key=True)
    source_file_id: Mapped[int] = mapped_column(ForeignKey("source_files.id", ondelete="CASCADE"))
    pdf_page: Mapped[int] = mapped_column(Integer)
    printed_page: Mapped[int | None] = mapped_column(Integer, nullable=True)
    ocr: Mapped[bool] = mapped_column(default=False)
    # Texte de la page (bibliothèque documentaire) ; vide pour les pages dont le texte est servi par article
    text: Mapped[str | None] = mapped_column(Text, nullable=True)
    ocr_confidence: Mapped[float | None] = mapped_column(Numeric(5, 1), nullable=True)
    search_vector = mapped_column(TSVECTOR, Computed("to_tsvector('fr_unaccent'::regconfig, coalesce(text, ''))", persisted=True))
    __table_args__ = (UniqueConstraint("source_file_id", "pdf_page"),
                      Index("ix_source_pages_search", "search_vector", postgresql_using="gin"))


class LegalDocument(CreatedAt, Base):
    __tablename__ = "legal_documents"
    id: Mapped[int] = mapped_column(primary_key=True)
    code: Mapped[str] = mapped_column(String(64), unique=True)
    title: Mapped[str] = mapped_column(String(255))
    short_title: Mapped[str] = mapped_column(String(80))
    reference: Mapped[str] = mapped_column(String(255))
    doc_type: Mapped[str] = mapped_column(String(32))
    document_date: Mapped[date | None] = mapped_column(Date, nullable=True)
    publication_date: Mapped[date | None] = mapped_column(Date, nullable=True)
    entry_into_force: Mapped[date | None] = mapped_column(Date, nullable=True)
    status: Mapped[str] = mapped_column(String(16))
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    source_file_id: Mapped[int | None] = mapped_column(ForeignKey("source_files.id"), nullable=True)
    # texte_officiel | texte_juridique_international | reference_seulement (publication sous droits réservés)
    rights: Mapped[str] = mapped_column(String(32), default="texte_officiel", server_default="texte_officiel")
    source_url: Mapped[str | None] = mapped_column(Text, nullable=True)
    category: Mapped[str] = mapped_column(String(16), default="texte", server_default="texte")  # texte | bibliotheque
    source_file: Mapped[SourceFile | None] = relationship(lazy="joined")
    __table_args__ = (CheckConstraint(STATUS_CHECK, name="status"),
                      CheckConstraint("rights IN ('texte_officiel','texte_juridique_international','reference_seulement')",
                                      name="rights"),
                      CheckConstraint("category IN ('texte','bibliotheque')", name="category"))


class LegalNode(Base):
    """Élément de structure : titre, chapitre, section, sous-section, paragraphe, subdivision."""
    __tablename__ = "legal_nodes"
    id: Mapped[int] = mapped_column(primary_key=True)
    document_id: Mapped[int] = mapped_column(ForeignKey("legal_documents.id", ondelete="CASCADE"), index=True)
    parent_id: Mapped[int | None] = mapped_column(ForeignKey("legal_nodes.id", ondelete="CASCADE"), nullable=True, index=True)
    level: Mapped[int] = mapped_column(Integer)
    kind: Mapped[str] = mapped_column(String(16))
    label: Mapped[str] = mapped_column(String(64))
    title: Mapped[str] = mapped_column(Text)
    sort_order: Mapped[int] = mapped_column(Integer)


class LegalArticle(CreatedAt, Base):
    __tablename__ = "legal_articles"
    id: Mapped[int] = mapped_column(primary_key=True)
    document_id: Mapped[int] = mapped_column(ForeignKey("legal_documents.id", ondelete="CASCADE"), index=True)
    node_id: Mapped[int | None] = mapped_column(ForeignKey("legal_nodes.id"), nullable=True, index=True)
    number: Mapped[str] = mapped_column(String(16))        # « 356 bis » : toujours une chaîne
    number_base: Mapped[int] = mapped_column(Integer)
    label: Mapped[str] = mapped_column(String(32))
    sort_order: Mapped[int] = mapped_column(Integer)
    document: Mapped[LegalDocument] = relationship(lazy="joined")
    versions: Mapped[list["LegalVersion"]] = relationship(back_populates="article", order_by="LegalVersion.id", lazy="selectin")
    __table_args__ = (UniqueConstraint("document_id", "number"),)


class LegalVersion(CreatedAt, Base):
    __tablename__ = "legal_versions"
    id: Mapped[int] = mapped_column(primary_key=True)
    article_id: Mapped[int] = mapped_column(ForeignKey("legal_articles.id", ondelete="CASCADE"), index=True)
    version_label: Mapped[str] = mapped_column(String(64))
    content_html: Mapped[str] = mapped_column(Text)
    content_text: Mapped[str] = mapped_column(Text)
    valid_from: Mapped[date | None] = mapped_column(Date, nullable=True)
    valid_to: Mapped[date | None] = mapped_column(Date, nullable=True)
    status: Mapped[str] = mapped_column(String(16))
    pdf_page_start: Mapped[int | None] = mapped_column(Integer, nullable=True)
    pdf_page_end: Mapped[int | None] = mapped_column(Integer, nullable=True)
    printed_page_start: Mapped[int | None] = mapped_column(Integer, nullable=True)
    printed_page_end: Mapped[int | None] = mapped_column(Integer, nullable=True)
    source_file_id: Mapped[int | None] = mapped_column(ForeignKey("source_files.id"), nullable=True)
    editorial_note: Mapped[str | None] = mapped_column(Text, nullable=True)
    is_current: Mapped[bool] = mapped_column(default=True)
    validated_by: Mapped[str | None] = mapped_column(String(120), nullable=True)
    validated_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    search_vector = mapped_column(TSVECTOR, Computed("to_tsvector('fr_unaccent'::regconfig, content_text)", persisted=True))
    article: Mapped[LegalArticle] = relationship(back_populates="versions")
    source_file: Mapped[SourceFile | None] = relationship(lazy="joined")
    __table_args__ = (
        CheckConstraint(STATUS_CHECK, name="status"),
        CheckConstraint("valid_to IS NULL OR valid_from IS NULL OR valid_to > valid_from", name="periode"),
        Index("ix_legal_versions_search", "search_vector", postgresql_using="gin"),
    )


class LegalReference(Base):
    """Renvoi d'un article vers un autre article du même texte."""
    __tablename__ = "legal_references"
    id: Mapped[int] = mapped_column(primary_key=True)
    from_article_id: Mapped[int] = mapped_column(ForeignKey("legal_articles.id", ondelete="CASCADE"), index=True)
    to_article_id: Mapped[int] = mapped_column(ForeignKey("legal_articles.id", ondelete="CASCADE"), index=True)
    raw_text: Mapped[str] = mapped_column(String(32))
    __table_args__ = (UniqueConstraint("from_article_id", "to_article_id", "raw_text"),)
