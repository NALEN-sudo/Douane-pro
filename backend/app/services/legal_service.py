"""Consultation de la bibliothèque juridique : documents, structure, articles, versions, recherche."""
import html
import re
from collections import defaultdict
from datetime import date

from sqlalchemy import func, select, text
from sqlalchemy.orm import Session

from app.core.errors import AppError
from app.models import LegalArticle, LegalDocument, LegalNode, LegalReference, LegalVersion
from app.models.base import PUBLIC_STATUSES, STATUS_LABELS

NUM_RE = re.compile(r"^(?:art(?:icle)?s?\.?\s*)?(\d{1,4})(?:\s*(bis|ter|quater|er))?$", re.I)


def _doc_out(doc: LegalDocument, count: int) -> dict:
    sf = doc.source_file
    return dict(id=doc.id, code=doc.code, title=doc.title, short_title=doc.short_title, reference=doc.reference,
                doc_type=doc.doc_type, document_date=doc.document_date, publication_date=doc.publication_date,
                entry_into_force=doc.entry_into_force, status=doc.status, status_label=STATUS_LABELS[doc.status],
                notes=doc.notes, article_count=count,
                source=dict(filename=sf.filename, sha256=sf.sha256, page_count=sf.page_count, kind=sf.kind) if sf else None)


def _counts(db: Session) -> dict[int, int]:
    return dict(db.execute(select(LegalArticle.document_id, func.count()).group_by(LegalArticle.document_id)).all())


def list_documents(db: Session) -> list[dict]:
    counts = _counts(db)
    docs = db.scalars(select(LegalDocument).where(LegalDocument.status.in_(PUBLIC_STATUSES), LegalDocument.category == "texte")
                      .order_by(LegalDocument.id))
    return [_doc_out(d, counts.get(d.id, 0)) for d in docs]


def get_document(db: Session, code: str) -> LegalDocument:
    doc = db.scalar(select(LegalDocument).where(LegalDocument.code == code, LegalDocument.status.in_(PUBLIC_STATUSES)))
    if doc is None:
        raise AppError(404, "document_not_found", f"Document « {code} » introuvable")
    return doc


def structure(db: Session, code: str) -> list[dict]:
    doc = get_document(db, code)
    nodes = db.scalars(select(LegalNode).where(LegalNode.document_id == doc.id).order_by(LegalNode.sort_order)).all()
    arts = db.scalars(select(LegalArticle).where(LegalArticle.document_id == doc.id).order_by(LegalArticle.sort_order)).all()
    by_parent, arts_by_node = defaultdict(list), defaultdict(list)
    for n in nodes:
        by_parent[n.parent_id].append(n)
    for a in arts:
        arts_by_node[a.node_id].append(dict(id=a.id, number=a.number, label=a.label))

    def build(n: LegalNode) -> dict:
        kids = [build(c) for c in by_parent[n.id]]
        own = arts_by_node[n.id]
        return dict(id=n.id, level=n.level, kind=n.kind, label=n.label, title=n.title, children=kids, articles=own,
                    article_count=len(own) + sum(k["article_count"] for k in kids))
    return [build(n) for n in by_parent[None]]


def _summary(a: LegalArticle, v: LegalVersion) -> dict:
    return dict(id=a.id, number=a.number, label=a.label, document_code=a.document.code, status=v.status,
                status_label=STATUS_LABELS[v.status], incipit=v.content_text[:160])


def list_articles(db: Session, code: str, number: str | None, node_id: int | None, offset: int, size: int) -> tuple[list[dict], int]:
    doc = get_document(db, code)
    q = (select(LegalArticle, LegalVersion).join(LegalVersion, LegalVersion.article_id == LegalArticle.id)
         .where(LegalArticle.document_id == doc.id, LegalVersion.is_current.is_(True), LegalVersion.status.in_(PUBLIC_STATUSES)))
    if number:
        q = q.where(LegalArticle.number == number.strip().lower())
    if node_id:
        q = q.where(LegalArticle.node_id == node_id)
    total = db.scalar(select(func.count()).select_from(q.subquery()))
    rows = db.execute(q.order_by(LegalArticle.sort_order).offset(offset).limit(size)).all()
    return [_summary(a, v) for a, v in rows], total


def _pick_version(versions: list[LegalVersion], at: date | None) -> LegalVersion | None:
    public = [v for v in versions if v.status in PUBLIC_STATUSES]
    if at is None:
        cur = [v for v in public if v.is_current]
        return cur[-1] if cur else None
    ok = [v for v in public if (v.valid_from is None or v.valid_from <= at) and (v.valid_to is None or v.valid_to > at)]
    # Préférer une version dont la date d'effet est connue ; sinon la plus récente
    ok.sort(key=lambda v: (v.valid_from is not None, v.valid_from or date.min, v.id))
    return ok[-1] if ok else None


def _version_out(v: LegalVersion) -> dict:
    sf = v.source_file
    return dict(id=v.id, version_label=v.version_label, content_html=v.content_html, content_text=v.content_text,
                source=dict(filename=sf.filename, sha256=sf.sha256, page_count=sf.page_count, kind=sf.kind) if sf else None,
                valid_from=v.valid_from, valid_to=v.valid_to, effective_date_known=v.valid_from is not None,
                status=v.status, status_label=STATUS_LABELS[v.status], editorial_note=v.editorial_note,
                pages=dict(pdf_start=v.pdf_page_start, pdf_end=v.pdf_page_end,
                           printed_start=v.printed_page_start, printed_end=v.printed_page_end),
                validated_by=v.validated_by)


def get_article(db: Session, article_id: int, at: date | None, version_id: int | None = None) -> dict:
    a = db.get(LegalArticle, article_id)
    if a is None or a.document.status not in PUBLIC_STATUSES:
        raise AppError(404, "article_not_found", "Article introuvable")
    if version_id is not None:
        # version précise, choisie dans l'historique de l'article
        v = next((x for x in a.versions if x.id == version_id and x.status in PUBLIC_STATUSES), None)
        if v is None:
            raise AppError(404, "version_not_found", "Cette version n'existe pas pour cet article")
    else:
        v = _pick_version(a.versions, at)
    if v is None:
        raise AppError(404, "version_not_found", "Aucune version de cet article n'est applicable à cette date"
                       if at else "Aucune version publique de cet article")
    path, nid = [], a.node_id
    while nid:
        n = db.get(LegalNode, nid)
        path.insert(0, dict(id=n.id, level=n.level, kind=n.kind, label=n.label, title=n.title))
        nid = n.parent_id
    ref = lambda x: dict(id=x.id, number=x.number, label=x.label)
    outs = db.scalars(select(LegalArticle).join(LegalReference, LegalReference.to_article_id == LegalArticle.id)
                      .where(LegalReference.from_article_id == a.id).distinct().order_by(LegalArticle.sort_order)).all()
    ins = db.scalars(select(LegalArticle).join(LegalReference, LegalReference.from_article_id == LegalArticle.id)
                     .where(LegalReference.to_article_id == a.id).distinct().order_by(LegalArticle.sort_order)).all()
    prev = db.scalar(select(LegalArticle).where(LegalArticle.document_id == a.document_id, LegalArticle.sort_order < a.sort_order)
                     .order_by(LegalArticle.sort_order.desc()).limit(1))
    nxt = db.scalar(select(LegalArticle).where(LegalArticle.document_id == a.document_id, LegalArticle.sort_order > a.sort_order)
                    .order_by(LegalArticle.sort_order).limit(1))
    pages = ""
    if v.printed_page_start:
        pages = f", p. {v.printed_page_start}" + (f"-{v.printed_page_end}" if v.printed_page_end and v.printed_page_end != v.printed_page_start else "")
    elif v.source_file is not None and v.source_file_id != a.document.source_file_id:
        # version tirée d'un autre fichier que le texte d'origine : on cite ce fichier et sa page
        pages = f" ({v.version_label}, {v.source_file.filename}" + (f", page {v.pdf_page_start} du PDF" if v.pdf_page_start else "") + ")"
    counts = _counts(db)
    return dict(id=a.id, number=a.number, label=a.label, document=_doc_out(a.document, counts.get(a.document_id, 0)),
                path=path, version=_version_out(v),
                history=[dict(id=x.id, version_label=x.version_label, valid_from=x.valid_from, valid_to=x.valid_to,
                              status=x.status, status_label=STATUS_LABELS[x.status]) for x in a.versions],
                references_out=[ref(x) for x in outs], references_in=[ref(x) for x in ins],
                previous=ref(prev) if prev else None, next=ref(nxt) if nxt else None,
                source_reference=f"{a.document.reference}, {a.label}{pages}")


def find_by_number(db: Session, q: str, code: str | None) -> list[tuple[LegalArticle, LegalVersion]]:
    m = NUM_RE.match(q.strip())
    if not m:
        return []
    number = m.group(1) + (f" {m.group(2).lower()}" if m.group(2) and m.group(2).lower() != "er" else "")
    stmt = (select(LegalArticle, LegalVersion).join(LegalVersion, LegalVersion.article_id == LegalArticle.id)
            .join(LegalDocument, LegalDocument.id == LegalArticle.document_id)
            .where(LegalArticle.number == number, LegalVersion.is_current.is_(True), LegalVersion.status.in_(PUBLIC_STATUSES)))
    if code:
        stmt = stmt.where(LegalDocument.code == code)
    return db.execute(stmt.order_by(LegalDocument.id)).all()


SEARCH_SQL = text("""
SELECT v.id AS vid, ts_rank_cd(v.search_vector, q) AS rank,
       ts_headline('fr_unaccent', v.content_text, q,
                   'StartSel=' || chr(1) || ', StopSel=' || chr(2) || ', MaxWords=40, MinWords=18, MaxFragments=2, FragmentDelimiter=" … "') AS snip,
       count(*) OVER () AS total
FROM legal_versions v
JOIN legal_articles a ON a.id = v.article_id
JOIN legal_documents d ON d.id = a.document_id,
     websearch_to_tsquery('fr_unaccent', :q) q
WHERE v.is_current AND v.status = ANY(:statuses) AND d.status = ANY(:statuses)
  AND v.search_vector @@ q AND (CAST(:doc AS text) IS NULL OR d.code = :doc)
ORDER BY rank DESC, d.id, a.sort_order
LIMIT :size OFFSET :offset
""")


def _mark(snip: str) -> str:
    return html.escape(snip, quote=False).replace("\x01", "<mark>").replace("\x02", "</mark>")


def search(db: Session, q: str, code: str | None, offset: int, size: int) -> tuple[list[dict], int]:
    q = q.strip()
    if len(q) < 2:
        raise AppError(422, "query_too_short", "La recherche doit contenir au moins 2 caractères")
    if code:
        get_document(db, code)
    hits = []
    if offset == 0:
        for a, v in find_by_number(db, q, code):
            hits.append(dict(kind="numero", article=_summary(a, v), snippet=html.escape(v.content_text[:220], quote=False), rank=1e6))
    rows = db.execute(SEARCH_SQL, dict(q=q, doc=code, statuses=list(PUBLIC_STATUSES), size=size, offset=offset)).all()
    total = rows[0].total if rows else 0
    versions = {v.id: v for v in db.scalars(select(LegalVersion).where(LegalVersion.id.in_([r.vid for r in rows])))}
    for r in rows:
        v = versions[r.vid]
        hits.append(dict(kind="texte", article=_summary(v.article, v), snippet=_mark(r.snip), rank=float(r.rank)))
    return hits, total + (len(hits) - len(rows))
