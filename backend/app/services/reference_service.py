"""Consultation du tarif, du dictionnaire et de la bibliothèque documentaire."""
import html
import re

from sqlalchemy import func, select, text
from sqlalchemy.orm import Session

from app.core.errors import AppError
from app.models import GlossaryTerm, HsChapter, HsCode, HsSection, LegalDocument, SourcePage, TariffVersion, TaxType
from app.models.base import PUBLIC_STATUSES, STATUS_LABELS

CODE_RE = re.compile(r"^\s*(\d[\d.\s]{1,15})\s*$")


def _mark(snip: str) -> str:
    return html.escape(snip, quote=False).replace("\x01", "<mark>").replace("\x02", "</mark>")


def _version(db: Session, code: str | None) -> TariffVersion:
    q = select(TariffVersion).where(TariffVersion.status.in_(PUBLIC_STATUSES))
    q = q.where(TariffVersion.code == code) if code else q.order_by(TariffVersion.id.desc())
    tv = db.scalar(q.limit(1))
    if tv is None:
        raise AppError(404, "tariff_not_found", "Aucun tarif disponible" if not code else f"Tarif « {code} » introuvable")
    return tv


def _version_out(tv: TariffVersion) -> dict:
    return dict(code=tv.code, title=tv.title, hs_edition=tv.hs_edition, valid_from=tv.valid_from, status=tv.status,
                status_label=STATUS_LABELS[tv.status], notes=tv.notes)


def tariff_versions(db: Session) -> list[dict]:
    rows = db.scalars(select(TariffVersion).where(TariffVersion.status.in_(PUBLIC_STATUSES)).order_by(TariffVersion.id))
    return [_version_out(tv) for tv in rows]


def tax_types(db: Session) -> list[dict]:
    return [dict(code=t.code, label=t.label, flow=t.flow, sources=t.sources, note=t.note, status=t.status,
                 status_label=STATUS_LABELS[t.status]) for t in db.scalars(select(TaxType).order_by(TaxType.sort_order))]


def chapters(db: Session, version: str | None) -> list[dict]:
    tv = _version(db, version)
    secs = {s.id: s for s in db.scalars(select(HsSection).where(HsSection.tariff_version_id == tv.id))}
    counts = dict(db.execute(select(HsCode.chapter_id, func.count()).where(HsCode.tariff_version_id == tv.id,
                                                                            HsCode.kind == "ligne").group_by(HsCode.chapter_id)).all())
    out = []
    for c in db.scalars(select(HsChapter).where(HsChapter.tariff_version_id == tv.id).order_by(HsChapter.number)):
        s = secs.get(c.section_id)
        out.append(dict(number=c.number, title=c.title, section_number=s.number if s else None,
                        section_roman=s.roman if s else None, section_title=s.title if s else None,
                        line_count=counts.get(c.id, 0), pdf_page=c.pdf_page))
    return out


def _tax_out(t) -> dict:
    return dict(code=t.tax_type.code, label=t.tax_type.label, flow=t.tax_type.flow, printed_value=t.printed_value,
                rate_percent=t.rate_percent, exempt=t.exempt, status=t.status, status_label=STATUS_LABELS[t.status], note=t.note)


def _code_out(h: HsCode, with_taxes: bool = True) -> dict:
    d = dict(code=h.code, code_digits=h.code_digits, kind=h.kind, position=h.position, level=h.level, label=h.label,
             parent_labels=h.parent_labels or [], position_label=h.position_label, unit=h.unit, category=h.category,
             pdf_page=h.pdf_page, status=h.status, status_label=STATUS_LABELS[h.status])
    if with_taxes:
        d["taxes"] = [_tax_out(t) for t in h.taxes]
    return d


def chapter_detail(db: Session, number: int, version: str | None) -> dict:
    tv = _version(db, version)
    c = db.scalar(select(HsChapter).where(HsChapter.tariff_version_id == tv.id, HsChapter.number == number))
    if c is None:
        raise AppError(404, "chapter_not_found", f"Chapitre {number} introuvable")
    s = db.get(HsSection, c.section_id) if c.section_id else None
    codes = db.scalars(select(HsCode).where(HsCode.chapter_id == c.id).order_by(HsCode.code_digits, HsCode.kind.desc())).all()
    return dict(number=c.number, title=c.title, notes=c.notes, pdf_page=c.pdf_page, tariff=_version_out(tv),
                section=dict(number=s.number, roman=s.roman, title=s.title, notes=s.notes) if s else None,
                codes=[_code_out(h) for h in codes])


def _normalize_code(q: str) -> str | None:
    m = CODE_RE.match(q)
    if not m:
        return None
    digits = re.sub(r"\D", "", m.group(1))
    return digits if 2 <= len(digits) <= 10 else None


def code_detail(db: Session, code: str, version: str | None) -> dict:
    tv = _version(db, version)
    digits = _normalize_code(code)
    if digits is None:
        raise AppError(422, "invalid_code", "Code tarifaire invalide : 4 à 10 chiffres, points facultatifs")
    h = db.scalar(select(HsCode).where(HsCode.tariff_version_id == tv.id, HsCode.code_digits == digits)
                  .order_by(HsCode.kind.desc()).limit(1))
    if h is None:
        raise AppError(404, "code_not_found", f"Code « {code} » absent du tarif {tv.code}")
    ch = db.get(HsChapter, h.chapter_id)
    out = _code_out(h)
    out.update(tariff=_version_out(tv), chapter=dict(number=ch.number, title=ch.title),
               source_reference=f"{tv.title}, page {h.pdf_page} du PDF" if h.pdf_page else tv.title)
    return out


TARIFF_SEARCH = text("""
SELECT h.id, ts_rank_cd(h.search_vector, q) AS rank,
       ts_headline('fr_unaccent', h.label, q, 'StartSel=' || chr(1) || ', StopSel=' || chr(2) || ', HighlightAll=true') AS snip,
       count(*) OVER () AS total
FROM hs_codes h, websearch_to_tsquery('fr_unaccent', :q) q
WHERE h.tariff_version_id = :tv AND h.search_vector @@ q AND (CAST(:kind AS text) IS NULL OR h.kind = :kind)
ORDER BY rank DESC, h.code_digits
LIMIT :size OFFSET :offset
""")


def search_tariff(db: Session, q: str, version: str | None, kind: str | None, offset: int, size: int) -> tuple[list[dict], int]:
    q = q.strip()
    if len(q) < 2:
        raise AppError(422, "query_too_short", "La recherche doit contenir au moins 2 caractères")
    tv = _version(db, version)
    digits = _normalize_code(q)
    if digits:  # recherche par code : préfixe
        base = select(HsCode).where(HsCode.tariff_version_id == tv.id, HsCode.code_digits.startswith(digits))
        if kind:
            base = base.where(HsCode.kind == kind)
        total = db.scalar(select(func.count()).select_from(base.subquery()))
        rows = db.scalars(base.order_by(HsCode.code_digits, HsCode.kind.desc()).offset(offset).limit(size)).all()
        return [dict(match="code", snippet=html.escape(h.label, quote=False), **_code_out(h)) for h in rows], total
    rows = db.execute(TARIFF_SEARCH, dict(q=q, tv=tv.id, kind=kind, size=size, offset=offset)).all()
    codes = {h.id: h for h in db.scalars(select(HsCode).where(HsCode.id.in_([r.id for r in rows])))}
    return [dict(match="texte", snippet=_mark(r.snip), **_code_out(codes[r.id])) for r in rows], (rows[0].total if rows else 0)


# ---------------------------------------------------------------------------------------------- dictionnaire
def glossary(db: Session, q: str | None, offset: int, size: int) -> tuple[list[dict], int]:
    base = select(GlossaryTerm).where(GlossaryTerm.status.in_(PUBLIC_STATUSES))
    if q and q.strip():
        tsq = func.websearch_to_tsquery("fr_unaccent", q.strip())
        base = base.where(GlossaryTerm.search_vector.op("@@")(tsq))
    total = db.scalar(select(func.count()).select_from(base.subquery()))
    rows = db.scalars(base.order_by(GlossaryTerm.term).offset(offset).limit(size)).all()
    docs = {d.code: d for d in db.scalars(select(LegalDocument).where(LegalDocument.code.in_({r.document_code for r in rows})))}
    out = []
    for t in rows:
        d = docs.get(t.document_code)
        ref = (f"{d.reference}, article {t.article_number}" + (f", {t.item_number}°" if t.item_number else "")) if d else None
        out.append(dict(term=t.term, definition=t.definition, document_code=t.document_code, article_number=t.article_number,
                        item_number=t.item_number, pdf_page=t.pdf_page, status=t.status, status_label=STATUS_LABELS[t.status],
                        source_reference=ref))
    return out, total


# ---------------------------------------------------------------------------------------------- bibliothèque
def _library_doc_out(d: LegalDocument, pages_indexed: int) -> dict:
    sf = d.source_file
    return dict(code=d.code, title=d.title, short_title=d.short_title, reference=d.reference, doc_type=d.doc_type,
                document_date=d.document_date, status=d.status, status_label=STATUS_LABELS[d.status], rights=d.rights,
                text_available=pages_indexed > 0, pages_indexed=pages_indexed, notes=d.notes, source_url=d.source_url,
                source=dict(filename=sf.filename, sha256=sf.sha256, page_count=sf.page_count, kind=sf.kind) if sf else None)


def library_documents(db: Session, doc_type: str | None) -> list[dict]:
    q = select(LegalDocument).where(LegalDocument.category == "bibliotheque", LegalDocument.status.in_(PUBLIC_STATUSES))
    if doc_type:
        q = q.where(LegalDocument.doc_type == doc_type)
    docs = db.scalars(q.order_by(LegalDocument.doc_type, LegalDocument.title)).all()
    counts = dict(db.execute(select(SourcePage.source_file_id, func.count()).where(SourcePage.text.is_not(None))
                             .group_by(SourcePage.source_file_id)).all())
    return [_library_doc_out(d, counts.get(d.source_file_id, 0)) for d in docs]


def library_page(db: Session, code: str, page: int) -> dict:
    d = db.scalar(select(LegalDocument).where(LegalDocument.code == code, LegalDocument.category == "bibliotheque",
                                              LegalDocument.status.in_(PUBLIC_STATUSES)))
    if d is None:
        raise AppError(404, "document_not_found", f"Document « {code} » introuvable")
    if d.rights == "reference_seulement":
        raise AppError(403, "reproduction_reserved", "Document sous droits réservés : seul le lien vers la source est disponible",
                       details={"source_url": d.source_url})
    p = db.scalar(select(SourcePage).where(SourcePage.source_file_id == d.source_file_id, SourcePage.pdf_page == page))
    if p is None or p.text is None:
        raise AppError(404, "page_not_found", f"Page {page} indisponible")
    return dict(document_code=d.code, reference=d.reference, page=p.pdf_page, ocr=p.ocr, ocr_confidence=p.ocr_confidence,
                text=p.text, status=d.status, status_label=STATUS_LABELS[d.status],
                notice="Texte lu par OCR, non relu : se reporter au PDF." if p.ocr else None)


LIBRARY_SEARCH = text("""
SELECT p.id, d.code, ts_rank_cd(p.search_vector, q) AS rank,
       ts_headline('fr_unaccent', p.text, q,
                   'StartSel=' || chr(1) || ', StopSel=' || chr(2) || ', MaxWords=35, MinWords=15, MaxFragments=2, FragmentDelimiter=" … "') AS snip,
       count(*) OVER () AS total
FROM source_pages p
JOIN legal_documents d ON d.source_file_id = p.source_file_id AND d.category = 'bibliotheque',
     websearch_to_tsquery('fr_unaccent', :q) q
WHERE p.text IS NOT NULL AND d.status = ANY(:statuses) AND d.rights <> 'reference_seulement'
  AND p.search_vector @@ q AND (CAST(:doc AS text) IS NULL OR d.code = :doc)
ORDER BY rank DESC, d.code, p.pdf_page
LIMIT :size OFFSET :offset
""")


def search_library(db: Session, q: str, code: str | None, offset: int, size: int) -> tuple[list[dict], int]:
    q = q.strip()
    if len(q) < 2:
        raise AppError(422, "query_too_short", "La recherche doit contenir au moins 2 caractères")
    rows = db.execute(LIBRARY_SEARCH, dict(q=q, doc=code, statuses=list(PUBLIC_STATUSES), size=size, offset=offset)).all()
    pages = {p.id: p for p in db.scalars(select(SourcePage).where(SourcePage.id.in_([r.id for r in rows])))}
    docs = {d.code: d for d in db.scalars(select(LegalDocument).where(LegalDocument.code.in_({r.code for r in rows})))}
    out = []
    for r in rows:
        p, d = pages[r.id], docs[r.code]
        out.append(dict(document_code=d.code, reference=d.reference, doc_type=d.doc_type, page=p.pdf_page, ocr=p.ocr,
                        status=d.status, status_label=STATUS_LABELS[d.status], snippet=_mark(r.snip), rank=float(r.rank)))
    return out, (rows[0].total if rows else 0)
