from datetime import date
from decimal import Decimal

from pydantic import BaseModel


class TariffVersionOut(BaseModel):
    code: str
    title: str
    hs_edition: str
    valid_from: date | None
    status: str
    status_label: str
    notes: str | None


class TaxTypeOut(BaseModel):
    code: str
    label: str
    flow: str
    sources: list[str]
    note: str | None
    status: str
    status_label: str


class ChapterOut(BaseModel):
    number: int
    title: str
    section_number: int | None
    section_roman: str | None
    section_title: str | None
    line_count: int
    pdf_page: int | None


class TaxValueOut(BaseModel):
    code: str
    label: str
    flow: str
    printed_value: str
    rate_percent: Decimal | None
    exempt: bool
    status: str
    status_label: str
    note: str | None


class HsCodeOut(BaseModel):
    code: str
    code_digits: str
    kind: str
    position: str
    level: int
    label: str
    parent_labels: list[str]
    position_label: str | None
    unit: str | None
    category: str | None
    pdf_page: int | None
    status: str
    status_label: str
    taxes: list[TaxValueOut] = []


class SectionRef(BaseModel):
    number: int
    roman: str
    title: str
    notes: str | None


class ChapterDetail(BaseModel):
    number: int
    title: str
    notes: str | None
    pdf_page: int | None
    tariff: TariffVersionOut
    section: SectionRef | None
    codes: list[HsCodeOut]


class ChapterRef(BaseModel):
    number: int
    title: str


class HsCodeDetail(HsCodeOut):
    tariff: TariffVersionOut
    chapter: ChapterRef
    source_reference: str


class TariffHit(HsCodeOut):
    match: str
    snippet: str


class GlossaryOut(BaseModel):
    term: str
    definition: str
    document_code: str
    article_number: str | None
    item_number: int | None
    pdf_page: int | None
    status: str
    status_label: str
    source_reference: str | None


class LibrarySource(BaseModel):
    filename: str
    sha256: str
    page_count: int
    kind: str


class LibraryDocumentOut(BaseModel):
    code: str
    title: str
    short_title: str
    reference: str
    doc_type: str
    document_date: date | None
    status: str
    status_label: str
    rights: str
    text_available: bool
    pages_indexed: int
    notes: str | None
    source_url: str | None
    source: LibrarySource | None


class LibraryPageOut(BaseModel):
    document_code: str
    reference: str
    page: int
    ocr: bool
    ocr_confidence: Decimal | None
    text: str
    status: str
    status_label: str
    notice: str | None


class LibraryHit(BaseModel):
    document_code: str
    reference: str
    doc_type: str
    page: int
    ocr: bool
    status: str
    status_label: str
    snippet: str
    rank: float
