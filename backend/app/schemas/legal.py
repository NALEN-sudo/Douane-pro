from datetime import date

from pydantic import BaseModel


class SourceOut(BaseModel):
    filename: str
    sha256: str
    page_count: int
    kind: str


class DocumentOut(BaseModel):
    id: int
    code: str
    title: str
    short_title: str
    reference: str
    doc_type: str
    document_date: date | None
    publication_date: date | None
    entry_into_force: date | None
    status: str
    status_label: str
    notes: str | None
    article_count: int
    source: SourceOut | None


class NodeOut(BaseModel):
    id: int
    level: int
    kind: str
    label: str
    title: str
    article_count: int
    children: list["NodeOut"] = []
    articles: list["ArticleRef"] = []


class ArticleRef(BaseModel):
    id: int
    number: str
    label: str


class ArticleSummary(ArticleRef):
    document_code: str
    status: str
    status_label: str
    incipit: str


class PagesOut(BaseModel):
    pdf_start: int | None
    pdf_end: int | None
    printed_start: int | None
    printed_end: int | None


class VersionOut(BaseModel):
    id: int
    version_label: str
    content_html: str
    content_text: str
    source: SourceOut | None = None  # fichier d'où provient le texte de cette version (pages comprises)
    valid_from: date | None
    valid_to: date | None
    effective_date_known: bool
    status: str
    status_label: str
    editorial_note: str | None
    pages: PagesOut
    validated_by: str | None


class ArticleDetail(BaseModel):
    id: int
    number: str
    label: str
    document: DocumentOut
    path: list[ArticleRef | dict]
    version: VersionOut
    history: list[dict]
    references_out: list[ArticleRef]
    references_in: list[ArticleRef]
    previous: ArticleRef | None
    next: ArticleRef | None
    source_reference: str


class SearchHit(BaseModel):
    kind: str            # "numero" ou "texte"
    article: ArticleSummary
    snippet: str
    rank: float


NodeOut.model_rebuild()
