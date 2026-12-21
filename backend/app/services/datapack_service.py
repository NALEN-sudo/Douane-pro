"""Paquets de données hors ligne (décision D-009).

Produit, à partir de la base, un fichier SQLite autonome lu par le client (Drift) :
- textes structurés : documents, structure, articles (version courante, fichier source, pages, statut), renvois ;
- tarif : versions, droits et taxes, chapitres, positions et lignes, valeurs par ligne ;
- dictionnaire : termes définis par les textes ;
- bibliothèque : documents officiels (droits, lien, empreinte) et texte par page (sauf droits réservés) ;
- fiscalité : règles fiscales datées et taux par ligne, régimes, codes additionnels, droits dus par régime ;
- index FTS5 insensibles aux accents, et un manifeste JSON (version, empreinte SHA-256, taille, contenu).
"""
import hashlib
import json
import pathlib
import sqlite3
from datetime import datetime, timezone

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import (GlossaryTerm, HsChapter, HsCode, HsSection, LegalArticle, LegalDocument, LegalNode, LegalReference,
                        LegalVersion, NationalTariff, SourcePage, TariffVersion, TaxType)
from app.fiscal_engine.moteur import fmt
from app.models import AdditionalCode, CustomsRegime, FiscalRule, FiscalTax, RegimeTaxSet
from app.models.base import PUBLIC_STATUSES, STATUS_LABELS

PACK_SCHEMA = 4  # 3 : table article_versions ; 4 : référentiel fiscal (règles datées, régimes, codes additionnels)
PACK_PREFIX = "douane-guinee-pro-donnees"

DDL = """
CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);
CREATE TABLE documents (id INTEGER PRIMARY KEY, code TEXT UNIQUE NOT NULL, title TEXT NOT NULL, short_title TEXT NOT NULL,
  reference TEXT NOT NULL, document_date TEXT, entry_into_force TEXT, status TEXT NOT NULL, status_label TEXT NOT NULL,
  notes TEXT, source_filename TEXT, source_sha256 TEXT, source_kind TEXT, page_count INTEGER);
CREATE TABLE nodes (id INTEGER PRIMARY KEY, document_id INTEGER NOT NULL REFERENCES documents(id), parent_id INTEGER,
  level INTEGER NOT NULL, kind TEXT NOT NULL, label TEXT NOT NULL, title TEXT NOT NULL, sort_order INTEGER NOT NULL);
CREATE TABLE articles (id INTEGER PRIMARY KEY, document_id INTEGER NOT NULL REFERENCES documents(id), node_id INTEGER,
  number TEXT NOT NULL, label TEXT NOT NULL, sort_order INTEGER NOT NULL, version_label TEXT NOT NULL,
  status TEXT NOT NULL, status_label TEXT NOT NULL, content_html TEXT NOT NULL, content_text TEXT NOT NULL,
  pdf_start INTEGER, pdf_end INTEGER, printed_start INTEGER, printed_end INTEGER, valid_from TEXT, valid_to TEXT,
  editorial_note TEXT, source_filename TEXT, source_sha256 TEXT, version_count INTEGER NOT NULL DEFAULT 1,
  UNIQUE(document_id, number));
CREATE INDEX ix_articles_doc_order ON articles(document_id, sort_order);
CREATE INDEX ix_nodes_parent ON nodes(document_id, parent_id, sort_order);
CREATE TABLE article_versions (id INTEGER PRIMARY KEY, article_id INTEGER NOT NULL REFERENCES articles(id),
  sort_order INTEGER NOT NULL, version_label TEXT NOT NULL, status TEXT NOT NULL, status_label TEXT NOT NULL,
  is_current INTEGER NOT NULL, content_html TEXT NOT NULL, valid_from TEXT, valid_to TEXT, pdf_start INTEGER,
  pdf_end INTEGER, editorial_note TEXT, source_filename TEXT);
CREATE INDEX ix_article_versions_article ON article_versions(article_id, sort_order);
CREATE TABLE refs (from_id INTEGER NOT NULL, to_id INTEGER NOT NULL, raw TEXT NOT NULL, PRIMARY KEY(from_id, to_id, raw));
CREATE INDEX ix_refs_to ON refs(to_id);
CREATE VIRTUAL TABLE articles_fts USING fts5(label, content_text, content='articles', content_rowid='id',
  tokenize='unicode61 remove_diacritics 2');

CREATE TABLE tariff_versions (code TEXT PRIMARY KEY, title TEXT NOT NULL, hs_edition TEXT NOT NULL, status TEXT NOT NULL,
  status_label TEXT NOT NULL, notes TEXT);
CREATE TABLE tax_types (code TEXT PRIMARY KEY, label TEXT NOT NULL, flow TEXT NOT NULL, sort_order INTEGER NOT NULL,
  sources TEXT NOT NULL, note TEXT, status TEXT NOT NULL);
CREATE TABLE hs_chapters (number INTEGER PRIMARY KEY, title TEXT NOT NULL, notes TEXT, section_number INTEGER,
  section_roman TEXT, section_title TEXT, section_notes TEXT, pdf_page INTEGER);
CREATE TABLE hs_codes (id INTEGER PRIMARY KEY, chapter INTEGER NOT NULL REFERENCES hs_chapters(number), kind TEXT NOT NULL,
  code TEXT NOT NULL, code_digits TEXT NOT NULL, position TEXT NOT NULL, level INTEGER NOT NULL, label TEXT NOT NULL,
  parent_labels TEXT NOT NULL, position_label TEXT, unit TEXT, category TEXT, pdf_page INTEGER, status TEXT NOT NULL,
  UNIQUE(kind, code));
CREATE INDEX ix_hs_codes_digits ON hs_codes(code_digits);
CREATE INDEX ix_hs_codes_chapter ON hs_codes(chapter, code_digits);
CREATE TABLE tariff_values (hs_code_id INTEGER NOT NULL REFERENCES hs_codes(id), tax_code TEXT NOT NULL REFERENCES tax_types(code),
  printed_value TEXT NOT NULL, rate_percent TEXT, exempt INTEGER NOT NULL, status TEXT NOT NULL, note TEXT,
  PRIMARY KEY(hs_code_id, tax_code));
CREATE VIRTUAL TABLE hs_codes_fts USING fts5(code_digits, label, context, tokenize='unicode61 remove_diacritics 2');

CREATE TABLE glossary (id INTEGER PRIMARY KEY, term TEXT NOT NULL, definition TEXT NOT NULL, document_code TEXT NOT NULL,
  article_number TEXT, item_number INTEGER, pdf_page INTEGER, status TEXT NOT NULL, status_label TEXT NOT NULL);
CREATE VIRTUAL TABLE glossary_fts USING fts5(term, definition, content='glossary', content_rowid='id',
  tokenize='unicode61 remove_diacritics 2');

CREATE TABLE library_documents (code TEXT PRIMARY KEY, title TEXT NOT NULL, reference TEXT NOT NULL, doc_type TEXT NOT NULL,
  document_date TEXT, status TEXT NOT NULL, status_label TEXT NOT NULL, rights TEXT NOT NULL, source_url TEXT, notes TEXT,
  source_filename TEXT, source_sha256 TEXT, page_count INTEGER);
CREATE TABLE library_pages (id INTEGER PRIMARY KEY, document_code TEXT NOT NULL REFERENCES library_documents(code),
  page INTEGER NOT NULL, ocr INTEGER NOT NULL, ocr_confidence REAL, text TEXT NOT NULL, UNIQUE(document_code, page));
CREATE VIRTUAL TABLE library_pages_fts USING fts5(text, content='library_pages', content_rowid='id',
  tokenize='unicode61 remove_diacritics 2');

CREATE TABLE fiscal_taxes (code TEXT PRIMARY KEY, label TEXT NOT NULL, rate_text TEXT, source_reference TEXT NOT NULL);
CREATE TABLE fiscal_rules (code TEXT PRIMARY KEY, tax_code TEXT NOT NULL, label TEXT NOT NULL, flow TEXT NOT NULL,
  calc_type TEXT NOT NULL, rate_source TEXT NOT NULL, rate_percent TEXT, amount TEXT, unit TEXT, base TEXT NOT NULL,
  calc_order INTEGER NOT NULL, valid_from TEXT, valid_to TEXT, priority INTEGER NOT NULL, status TEXT NOT NULL,
  status_label TEXT NOT NULL, source_document TEXT NOT NULL, source_reference TEXT NOT NULL, source_page INTEGER,
  base_reference TEXT, interpretation TEXT, note TEXT);
CREATE TABLE fiscal_rule_rates (rule_code TEXT NOT NULL REFERENCES fiscal_rules(code), hs_code TEXT NOT NULL,
  rate_percent TEXT NOT NULL, printed_value TEXT NOT NULL, printed_code TEXT NOT NULL, designation TEXT NOT NULL,
  list_name TEXT NOT NULL, list_number INTEGER NOT NULL, pdf_page INTEGER, in_tariff INTEGER NOT NULL, note TEXT,
  status TEXT NOT NULL, PRIMARY KEY(rule_code, hs_code));
CREATE INDEX ix_fiscal_rule_rates_code ON fiscal_rule_rates(hs_code);
CREATE TABLE customs_regimes (code TEXT PRIMARY KEY, label TEXT NOT NULL, group_label TEXT, legal_basis TEXT,
  status TEXT NOT NULL);
CREATE TABLE additional_codes (code TEXT PRIMARY KEY, label TEXT NOT NULL, group_label TEXT, legal_basis TEXT,
  status TEXT NOT NULL);
CREATE TABLE regime_tax_sets (regime_code TEXT NOT NULL, additional_code TEXT NOT NULL, label TEXT NOT NULL,
  taxes_text TEXT, nature TEXT NOT NULL, components TEXT NOT NULL, legal_basis TEXT, status TEXT NOT NULL,
  PRIMARY KEY(regime_code, additional_code));
"""


def _legal(db: Session, con: sqlite3.Connection) -> dict:
    docs = db.scalars(select(LegalDocument).where(LegalDocument.status.in_(PUBLIC_STATUSES), LegalDocument.category == "texte")
                      .order_by(LegalDocument.id)).all()
    counts = {}
    for d in docs:
        sf = d.source_file
        con.execute("INSERT INTO documents VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                    (d.id, d.code, d.title, d.short_title, d.reference, d.document_date and d.document_date.isoformat(),
                     d.entry_into_force and d.entry_into_force.isoformat(), d.status, STATUS_LABELS[d.status], d.notes,
                     sf and sf.filename, sf and sf.sha256, sf and sf.kind, sf and sf.page_count))
        for n in db.scalars(select(LegalNode).where(LegalNode.document_id == d.id)):
            con.execute("INSERT INTO nodes VALUES (?,?,?,?,?,?,?,?)",
                        (n.id, d.id, n.parent_id, n.level, n.kind, n.label, n.title, n.sort_order))
        rows = db.execute(select(LegalArticle, LegalVersion).join(LegalVersion, LegalVersion.article_id == LegalArticle.id)
                          .where(LegalArticle.document_id == d.id, LegalVersion.is_current.is_(True),
                                 LegalVersion.status.in_(PUBLIC_STATUSES))).all()
        for a, v in rows:
            vsf = v.source_file
            con.execute("INSERT INTO articles VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                        (a.id, d.id, a.node_id, a.number, a.label, a.sort_order, v.version_label, v.status,
                         STATUS_LABELS[v.status], v.content_html, v.content_text, v.pdf_page_start, v.pdf_page_end,
                         v.printed_page_start, v.printed_page_end, v.valid_from and v.valid_from.isoformat(),
                         v.valid_to and v.valid_to.isoformat(), v.editorial_note, vsf and vsf.filename, vsf and vsf.sha256,
                         len(a.versions)))
            # Historique : toutes les versions publiques des articles qui en ont plusieurs, de la plus ancienne
            # (ordre de création) à la plus récente.
            if len(a.versions) > 1:
                publiques = sorted((x for x in a.versions if x.status in PUBLIC_STATUSES), key=lambda x: x.id)
                for rang, x in enumerate(publiques, start=1):
                    xsf = x.source_file
                    con.execute("INSERT INTO article_versions VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                                (x.id, a.id, rang, x.version_label, x.status, STATUS_LABELS[x.status],
                                 1 if x.is_current else 0, x.content_html, x.valid_from and x.valid_from.isoformat(),
                                 x.valid_to and x.valid_to.isoformat(), x.pdf_page_start, x.pdf_page_end,
                                 x.editorial_note, xsf and xsf.filename))
        counts[d.code] = len(rows)
    ids = [r[0] for r in con.execute("SELECT id FROM articles")]
    for r in db.scalars(select(LegalReference).where(LegalReference.from_article_id.in_(ids))):
        con.execute("INSERT INTO refs VALUES (?,?,?)", (r.from_article_id, r.to_article_id, r.raw_text))
    con.execute("INSERT INTO articles_fts(articles_fts) VALUES ('rebuild')")
    return counts


def _tariff(db: Session, con: sqlite3.Connection) -> dict:
    tv = db.scalar(select(TariffVersion).where(TariffVersion.status.in_(PUBLIC_STATUSES)).order_by(TariffVersion.id.desc()).limit(1))
    if tv is None:
        return {}
    con.execute("INSERT INTO tariff_versions VALUES (?,?,?,?,?,?)",
                (tv.code, tv.title, tv.hs_edition, tv.status, STATUS_LABELS[tv.status], tv.notes))
    for t in db.scalars(select(TaxType).order_by(TaxType.sort_order)):
        con.execute("INSERT INTO tax_types VALUES (?,?,?,?,?,?,?)",
                    (t.code, t.label, t.flow, t.sort_order, json.dumps(t.sources, ensure_ascii=False), t.note, t.status))
    secs = {s.id: s for s in db.scalars(select(HsSection).where(HsSection.tariff_version_id == tv.id))}
    chap_num = {}
    for c in db.scalars(select(HsChapter).where(HsChapter.tariff_version_id == tv.id)):
        s = secs.get(c.section_id)
        chap_num[c.id] = c.number
        con.execute("INSERT INTO hs_chapters VALUES (?,?,?,?,?,?,?,?)",
                    (c.number, c.title, c.notes, s and s.number, s and s.roman, s and s.title, s and s.notes, c.pdf_page))
    n_codes = n_values = 0
    for h in db.scalars(select(HsCode).where(HsCode.tariff_version_id == tv.id).order_by(HsCode.id)):
        con.execute("INSERT INTO hs_codes VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                    (h.id, chap_num[h.chapter_id], h.kind, h.code, h.code_digits, h.position, h.level, h.label,
                     json.dumps(h.parent_labels or [], ensure_ascii=False), h.position_label, h.unit, h.category, h.pdf_page,
                     h.status))
        con.execute("INSERT INTO hs_codes_fts(rowid, code_digits, label, context) VALUES (?,?,?,?)",
                    (h.id, h.code_digits, h.label, " ".join([*(h.parent_labels or []), h.position_label or ""])))
        n_codes += 1
    for t in db.scalars(select(NationalTariff).join(HsCode).where(HsCode.tariff_version_id == tv.id)):
        con.execute("INSERT INTO tariff_values VALUES (?,?,?,?,?,?,?)",
                    (t.hs_code_id, t.tax_type.code, t.printed_value, None if t.rate_percent is None else str(t.rate_percent),
                     int(t.exempt), t.status, t.note))
        n_values += 1
    return {"tarif": tv.code, "codes": n_codes, "valeurs": n_values}


def _glossary(db: Session, con: sqlite3.Connection) -> int:
    n = 0
    for g in db.scalars(select(GlossaryTerm).where(GlossaryTerm.status.in_(PUBLIC_STATUSES)).order_by(GlossaryTerm.term)):
        con.execute("INSERT INTO glossary VALUES (?,?,?,?,?,?,?,?,?)",
                    (g.id, g.term, g.definition, g.document_code, g.article_number, g.item_number, g.pdf_page, g.status,
                     STATUS_LABELS[g.status]))
        n += 1
    con.execute("INSERT INTO glossary_fts(glossary_fts) VALUES ('rebuild')")
    return n


def _library(db: Session, con: sqlite3.Connection) -> dict:
    docs = db.scalars(select(LegalDocument).where(LegalDocument.category == "bibliotheque",
                                                  LegalDocument.status.in_(PUBLIC_STATUSES)).order_by(LegalDocument.code)).all()
    pages = 0
    for d in docs:
        sf = d.source_file
        con.execute("INSERT INTO library_documents VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?)",
                    (d.code, d.title, d.reference, d.doc_type, d.document_date and d.document_date.isoformat(), d.status,
                     STATUS_LABELS[d.status], d.rights, d.source_url, d.notes, sf and sf.filename, sf and sf.sha256,
                     sf and sf.page_count))
        if d.rights == "reference_seulement" or sf is None:
            continue  # publication sous droits réservés : jamais de texte dans le paquet
        for p in db.scalars(select(SourcePage).where(SourcePage.source_file_id == sf.id, SourcePage.text.is_not(None))
                            .order_by(SourcePage.pdf_page)):
            con.execute("INSERT INTO library_pages(document_code, page, ocr, ocr_confidence, text) VALUES (?,?,?,?,?)",
                        (d.code, p.pdf_page, int(p.ocr), None if p.ocr_confidence is None else float(p.ocr_confidence), p.text))
            pages += 1
    con.execute("INSERT INTO library_pages_fts(library_pages_fts) VALUES ('rebuild')")
    return {"documents": len(docs), "pages": pages}


def _dec(v) -> str | None:
    return None if v is None else fmt(v)


def _fiscal(db: Session, con: sqlite3.Connection) -> dict:
    """Référentiel fiscal : le moteur du client calcule avec exactement les mêmes règles que le serveur."""
    for t in db.scalars(select(FiscalTax).order_by(FiscalTax.code)):
        con.execute("INSERT INTO fiscal_taxes VALUES (?,?,?,?)", (t.code, t.label, t.rate_text, t.source_reference))
    n_rules = n_rates = 0
    for r in db.scalars(select(FiscalRule).where(FiscalRule.status.in_(PUBLIC_STATUSES)).order_by(FiscalRule.code)):
        con.execute("INSERT INTO fiscal_rules VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                    (r.code, r.tax_code, r.label, r.flow, r.calc_type, r.rate_source, _dec(r.rate_percent), _dec(r.amount),
                     r.unit, r.base, r.calc_order, r.valid_from and r.valid_from.isoformat(),
                     r.valid_to and r.valid_to.isoformat(), r.priority, r.status, STATUS_LABELS[r.status],
                     r.source_document, r.source_reference, r.source_page, r.base_reference, r.interpretation, r.note))
        n_rules += 1
        for t in r.rates:
            con.execute("INSERT INTO fiscal_rule_rates VALUES (?,?,?,?,?,?,?,?,?,?,?,?)",
                        (r.code, t.hs_code, fmt(t.rate_percent), t.printed_value, t.printed_code, t.designation,
                         t.list_name, t.list_number, t.pdf_page, int(t.in_tariff), t.note, t.status))
            n_rates += 1
    for g in db.scalars(select(CustomsRegime).order_by(CustomsRegime.code)):
        con.execute("INSERT INTO customs_regimes VALUES (?,?,?,?,?)", (g.code, g.label, g.group_label, g.legal_basis, g.status))
    for c in db.scalars(select(AdditionalCode).order_by(AdditionalCode.code)):
        con.execute("INSERT INTO additional_codes VALUES (?,?,?,?,?)", (c.code, c.label, c.group_label, c.legal_basis, c.status))
    n_sets = 0
    for j in db.scalars(select(RegimeTaxSet).where(RegimeTaxSet.status.in_(PUBLIC_STATUSES))
                        .order_by(RegimeTaxSet.regime_code, RegimeTaxSet.additional_code)):
        con.execute("INSERT INTO regime_tax_sets VALUES (?,?,?,?,?,?,?,?)",
                    (j.regime_code, j.additional_code, j.label, j.taxes_text, j.nature,
                     json.dumps(j.components, ensure_ascii=False), j.legal_basis, j.status))
        n_sets += 1
    return {"regles": n_rules, "taux_par_ligne": n_rates, "regimes_fiscaux": n_sets}


def build_pack(db: Session, out_dir: pathlib.Path, version: str) -> dict:
    out_dir.mkdir(parents=True, exist_ok=True)
    path = out_dir / f"{PACK_PREFIX}-{version}.sqlite"
    if path.exists():
        path.unlink()
    con = sqlite3.connect(path)
    con.executescript(DDL)
    counts = _legal(db, con)
    tariff = _tariff(db, con)
    glossary = _glossary(db, con)
    library = _library(db, con)
    fiscal = _fiscal(db, con)
    created = datetime.now(timezone.utc).replace(microsecond=0).isoformat()
    meta = {"pack_schema": str(PACK_SCHEMA), "version": version, "created_at": created,
            "content": "textes,tarif,dictionnaire,bibliotheque,fiscalite",
            "notice": "Application non officielle. Seule la version publiée au Journal officiel fait foi."}
    con.executemany("INSERT INTO meta VALUES (?,?)", meta.items())
    con.commit()
    con.execute("VACUUM")
    con.close()
    data = path.read_bytes()
    manifest = {"pack": path.name, "version": version, "pack_schema": PACK_SCHEMA, "created_at": created,
                "sha256": hashlib.sha256(data).hexdigest(), "size": len(data), "documents": counts,
                "tarif": tariff, "dictionnaire": glossary, "bibliotheque": library, "fiscalite": fiscal}
    (out_dir / f"{path.stem}.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2))
    return manifest
