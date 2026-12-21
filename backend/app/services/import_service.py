"""Import des textes juridiques extraits (data/extracted) dans la base, avec traçabilité.

Règles : aucune donnée inventée ; statut d'import repris du manifeste ; ré-import du même fichier
source sans effet ; source différente refusée (procédure de nouvelle version : phase 6).
"""
import hashlib
import html
import json
import pathlib
import re
from datetime import date, datetime, timezone

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.errors import AppError
from app.models import (ImportJob, LegalArticle, LegalDocument, LegalNode, LegalReference, LegalVersion,
                        SourceFile, SourcePage)
from app.services import audit

KINDS = {1: "titre", 2: "chapitre", 3: "section", 4: "sous_section", 5: "paragraphe", 6: "subdivision"}
PCLASS = {0: "", 1: ' class="it"', 2: ' class="bl"'}

REF_RE = re.compile(r"\b[Aa]rticles?\s+((?:\d+(?:-\d+)?(?:\s*(?:bis|ter))?)(?:\s*(?:,|et|à|ou|au)\s*\d+(?:-\d+)?(?:\s*(?:bis|ter))?)*)")
NUM_TOKEN = re.compile(r"(\d+)(-\d+)?(\s*(?:bis|ter))?")
EXTERNAL = re.compile(r"^[^.;:]{0,40}?(de la Constitution|du Code p[ée]nal|du Code civil|du Code de proc|de la Convention|"
                      r"du Trait[ée]|de l[’']Accord|du d[ée]cret|de la loi|du Statut g[ée]n[ée]ral|de l[’']Acte|"
                      r"du r[èe]glement|de l[’']annexe|du GATT|de l[’']OMC)", re.I)


def _sha(path: pathlib.Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def _plain(h: str) -> str:
    return html.unescape(re.sub(r"<[^>]+>", "", h))


def _date(v: str | None) -> date | None:
    return date.fromisoformat(v) if v else None


def find_references(text: str) -> list[tuple[str, str]]:
    """[(texte du renvoi, numéro d'article visé)] pour les renvois internes d'un article."""
    out = []
    for m in REF_RE.finditer(text):
        if EXTERNAL.match(text[m.end():m.end() + 60]):
            continue
        for t in NUM_TOKEN.finditer(m.group(1)):
            suffix = (t.group(3) or "").strip().lower()
            out.append((t.group(0).strip(), t.group(1) + (f" {suffix}" if suffix else "")))
    return out


def import_document(db: Session, repo_root: pathlib.Path, manifest: dict, actor=None) -> dict:
    src = repo_root / manifest["source"]
    data_path = repo_root / manifest["json"]
    if not src.is_file() or not data_path.is_file():
        raise AppError(400, "missing_file", "Fichier source ou données extraites introuvables",
                       details={"source": str(src), "donnees": str(data_path)})
    sha = _sha(src)
    if manifest.get("sha256") and manifest["sha256"] != sha:
        raise AppError(400, "checksum_mismatch", "L'empreinte du fichier source ne correspond pas au manifeste")
    job = ImportJob(kind="legal_json", document_code=manifest["code"], status="en_cours", report={})
    db.add(job)
    existing = db.scalar(select(LegalDocument).where(LegalDocument.code == manifest["code"]))
    if existing is not None:
        if existing.source_file and existing.source_file.sha256 == sha:
            job.status, job.finished_at = "ignore", datetime.now(timezone.utc)
            job.report = {"message": "Déjà importé depuis ce fichier source", "sha256": sha}
            return dict(job.report, statut_import="ignore")
        raise AppError(409, "new_source_version", "Ce document existe déjà avec une autre source : "
                       "la création d'une nouvelle version passe par la procédure de validation")

    raw = json.loads(data_path.read_text())
    tree = raw["tree"] if isinstance(raw, dict) else raw
    status = manifest["status"]
    sf = db.scalar(select(SourceFile).where(SourceFile.sha256 == sha))
    if sf is None:
        sf = SourceFile(filename=src.name, sha256=sha, page_count=manifest["page_count"], kind=manifest["kind"],
                        printed_page_offset=manifest.get("printed_page_offset", 0))
        db.add(sf)
        db.flush()
    doc = LegalDocument(code=manifest["code"], title=manifest["title"], short_title=manifest["short_title"],
                        reference=manifest["reference"], doc_type=manifest["doc_type"],
                        document_date=_date(manifest.get("document_date")), publication_date=_date(manifest.get("publication_date")),
                        entry_into_force=_date(manifest.get("entry_into_force")), status=status, notes=manifest.get("notes"),
                        source_file_id=sf.id)
    db.add(doc)
    db.flush()

    notes = manifest.get("editorial_notes", {})
    pages_used: set[int] = set()
    counters = {"noeuds": 0, "articles": 0}
    order = {"n": 0, "a": 0}
    articles: dict[str, LegalArticle] = {}
    texts: dict[str, str] = {}
    warnings = []

    def walk(nodes, parent_id):
        for n in nodes:
            if n["k"] == "h":
                order["n"] += 1
                node = LegalNode(document_id=doc.id, parent_id=parent_id, level=n["l"], kind=KINDS.get(n["l"], "autre"),
                                 label=n["n"], title=n["t"], sort_order=order["n"])
                db.add(node)
                db.flush()
                counters["noeuds"] += 1
                walk(n["children"], node.id)
            else:
                order["a"] += 1
                number = n["n"].lower()
                if number in articles:
                    warnings.append(f"Article {number} en double : seconde occurrence ignorée")
                    continue
                paras = n["p"]
                content_html = "".join(f"<p{PCLASS.get(ind, '')}>{h}</p>" for ind, h in paras)
                content_text = "\n".join(_plain(h) for _, h in paras)
                if not content_text.strip():
                    warnings.append(f"Article {number} vide")
                art = LegalArticle(document_id=doc.id, node_id=parent_id, number=number,
                                   number_base=int(re.match(r"\d+", number).group()), label=n["lab"], sort_order=order["a"])
                db.add(art)
                db.flush()
                pdf, imp = n.get("pdf") or [None, None], n.get("imp") or [None, None]
                if pdf[0] is None:
                    warnings.append(f"Article {number} sans page d'origine")
                else:
                    pages_used.update(range(pdf[0], pdf[1] + 1))
                db.add(LegalVersion(article_id=art.id, version_label=manifest["version_label"], content_html=content_html,
                                    content_text=content_text, valid_from=_date(manifest.get("entry_into_force")), valid_to=None,
                                    status=status, pdf_page_start=pdf[0], pdf_page_end=pdf[1], printed_page_start=imp[0],
                                    printed_page_end=imp[1], source_file_id=sf.id, editorial_note=notes.get(n["n"]),
                                    is_current=True))
                articles[number] = art
                texts[number] = content_text
                counters["articles"] += 1

    walk(tree, None)
    offset = manifest.get("printed_page_offset", 0)
    for p in sorted(pages_used):
        db.add(SourcePage(source_file_id=sf.id, pdf_page=p, printed_page=p + offset, ocr=manifest["kind"] == "pdf_scan"))

    refs, unresolved = 0, 0
    seen = set()
    for number, txt in texts.items():
        for raw_ref, target in find_references(txt):
            tgt = articles.get(target) or articles.get(target.split(" ")[0])
            if tgt is None:
                unresolved += 1
                continue
            key = (articles[number].id, tgt.id, raw_ref)
            if key in seen:
                continue
            seen.add(key)
            db.add(LegalReference(from_article_id=articles[number].id, to_article_id=tgt.id, raw_text=raw_ref))
            refs += 1

    report = dict(statut_import="termine", document=doc.code, sha256=sha, statut_donnees=status, noeuds=counters["noeuds"],
                  articles=counters["articles"], pages_referencees=len(pages_used), renvois=refs,
                  renvois_non_resolus=unresolved, avertissements=warnings)
    job.source_file_id = sf.id
    job.status, job.finished_at, job.report = "termine", datetime.now(timezone.utc), report
    audit.record(db, "legal.import", actor=actor, entity_type="legal_document", entity_id=doc.code,
                 articles=counters["articles"], sha256=sha)
    db.flush()
    return report


def import_all(db: Session, repo_root: pathlib.Path, actor=None) -> list[dict]:
    manifests = json.loads((repo_root / "data/extracted/documents.json").read_text())
    return [import_document(db, repo_root, m, actor) for m in manifests]
