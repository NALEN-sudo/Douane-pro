"""Paquets de données hors ligne (décision D-009).

Produit, à partir de la base, un fichier SQLite autonome lu par le client (Drift) :
documents, structure, articles (version courante, pages, statut), renvois, index FTS5
insensible aux accents, et un manifeste JSON (version, empreinte SHA-256, taille, contenu).
"""
import hashlib
import json
import pathlib
import sqlite3
from datetime import datetime, timezone

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import LegalArticle, LegalDocument, LegalNode, LegalReference, LegalVersion
from app.models.base import PUBLIC_STATUSES, STATUS_LABELS

PACK_SCHEMA = 1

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
  editorial_note TEXT, UNIQUE(document_id, number));
CREATE INDEX ix_articles_doc_order ON articles(document_id, sort_order);
CREATE INDEX ix_nodes_parent ON nodes(document_id, parent_id, sort_order);
CREATE TABLE refs (from_id INTEGER NOT NULL, to_id INTEGER NOT NULL, raw TEXT NOT NULL, PRIMARY KEY(from_id, to_id, raw));
CREATE INDEX ix_refs_to ON refs(to_id);
CREATE VIRTUAL TABLE articles_fts USING fts5(label, content_text, content='articles', content_rowid='id',
  tokenize='unicode61 remove_diacritics 2');
"""


def build_pack(db: Session, out_dir: pathlib.Path, version: str) -> dict:
    out_dir.mkdir(parents=True, exist_ok=True)
    path = out_dir / f"douane-guinee-pro-juridique-{version}.sqlite"
    if path.exists():
        path.unlink()
    con = sqlite3.connect(path)
    con.executescript(DDL)
    docs = db.scalars(select(LegalDocument).where(LegalDocument.status.in_(PUBLIC_STATUSES)).order_by(LegalDocument.id)).all()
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
            con.execute("INSERT INTO articles VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                        (a.id, d.id, a.node_id, a.number, a.label, a.sort_order, v.version_label, v.status,
                         STATUS_LABELS[v.status], v.content_html, v.content_text, v.pdf_page_start, v.pdf_page_end,
                         v.printed_page_start, v.printed_page_end, v.valid_from and v.valid_from.isoformat(),
                         v.valid_to and v.valid_to.isoformat(), v.editorial_note))
        counts[d.code] = len(rows)
    ids = [r[0] for r in con.execute("SELECT id FROM articles")]
    for r in db.scalars(select(LegalReference).where(LegalReference.from_article_id.in_(ids))):
        con.execute("INSERT INTO refs VALUES (?,?,?)", (r.from_article_id, r.to_article_id, r.raw_text))
    con.execute("INSERT INTO articles_fts(articles_fts) VALUES ('rebuild')")
    created = datetime.now(timezone.utc).replace(microsecond=0).isoformat()
    meta = {"pack_schema": str(PACK_SCHEMA), "version": version, "created_at": created, "content": "juridique",
            "notice": "Application non officielle. Seule la version publiée au Journal officiel fait foi."}
    con.executemany("INSERT INTO meta VALUES (?,?)", meta.items())
    con.commit()
    con.execute("VACUUM")
    con.close()
    data = path.read_bytes()
    manifest = {"pack": path.name, "version": version, "pack_schema": PACK_SCHEMA, "created_at": created,
                "sha256": hashlib.sha256(data).hexdigest(), "size": len(data), "documents": counts}
    (out_dir / f"{path.stem}.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2))
    return manifest
