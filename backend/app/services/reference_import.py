"""Import des données de référence extraites des sources officielles téléchargées :
tarif (TEC SH 2022), dictionnaire (article 1er du Code), bibliothèque documentaire (texte par page)
et versions du Code des douanes signalées par la consolidation « modifiée par la LF 2017 ».

Mêmes règles que l'import juridique : aucune donnée inventée, empreinte de chaque source contrôlée,
ré-import sans effet, statut « À vérifier » pour toute extraction automatique ou OCR non relue.
"""
import html
import json
import pathlib
import re
from datetime import date, datetime, timezone
from decimal import Decimal

from sqlalchemy import insert, select
from sqlalchemy.orm import Session

from app.core.errors import AppError
from app.models import (GlossaryTerm, HsChapter, HsCode, HsSection, ImportJob, LegalArticle, LegalDocument, LegalVersion,
                        NationalTariff, SourceFile, SourcePage, TariffVersion, TaxType)
from app.services import audit
from app.services.import_service import _sha

TAX_COLUMNS = ["dd", "rtl", "ac", "tva", "pc", "ca", "dfe"]
CAT_DD = {"0": "0", "1": "5", "2": "10", "3": "20", "4": "35"}  # arrêté d'application du TEC, art. 8
LF2017_LABEL = "Modifiée par la loi de finances 2017 (consolidation)"


def _job(db: Session, kind: str, code: str) -> ImportJob:
    job = ImportJob(kind=kind, document_code=code, status="en_cours", report={})
    db.add(job)
    return job


def _finish(job: ImportJob, status: str, report: dict, source_file_id: int | None = None) -> dict:
    job.status, job.finished_at, job.report = status, datetime.now(timezone.utc), report
    if source_file_id:
        job.source_file_id = source_file_id
    return dict(report, statut_import=status)


def _source_file(db: Session, root: pathlib.Path, rel: str, sha_expected: str, pages: int, kind: str) -> SourceFile:
    path = root / rel
    if path.is_file():
        sha = _sha(path)
        if sha != sha_expected:
            raise AppError(400, "checksum_mismatch", f"Empreinte inattendue pour {rel}")
    sf = db.scalar(select(SourceFile).where(SourceFile.sha256 == sha_expected))
    if sf is None:
        sf = SourceFile(filename=pathlib.Path(rel).name, sha256=sha_expected, page_count=pages, kind=kind)
        db.add(sf)
        db.flush()
    return sf


def _rate(col: str, printed: str) -> tuple[Decimal | None, bool, str | None]:
    """(taux en %, exonéré, note) à partir de la valeur imprimée, sans interprétation hasardeuse."""
    p = printed.strip()
    if p.lower() == "ex":
        return None, True, None
    m = re.fullmatch(r"(\d+(?:,\d+)?)%", p)
    if m:
        return Decimal(m.group(1).replace(",", ".")), False, None
    if col == "dd" and re.fullmatch(r"\d+", p):  # colonne DD : taux en % (arrêté d'application du TEC, art. 8)
        return Decimal(p), False, None
    return None, False, "Valeur imprimée sans unité dans le tarif : à vérifier."


# ---------------------------------------------------------------------------------------------- tarif
def import_tariff(db: Session, root: pathlib.Path, actor=None) -> dict:
    data = json.loads((root / "data/extracted/tec_sh2022.json").read_text())
    reg = json.loads((root / "documents/sources/registre.json").read_text())[data["document"]]
    if reg["sha256"] != data["sha256"]:
        raise AppError(400, "checksum_mismatch", "L'extraction du TEC ne correspond pas au fichier du registre")
    code = data["document"]
    job = _job(db, "tariff_json", code)
    existing = db.scalar(select(TariffVersion).where(TariffVersion.code == code))
    if existing is not None:
        return _finish(job, "ignore", {"message": "Tarif déjà importé", "document": code})
    sf = _source_file(db, root, data["source"], data["sha256"], 414, "pdf_texte")
    tv = TariffVersion(code=code, title="Tarif extérieur commun CEDEAO, version SH 2022 (version Guinée)", hs_edition="SH 2022",
                       valid_from=None, status="a_verifier", source_file_id=sf.id, notes=data["avertissement"])
    db.add(tv)
    db.flush()
    taxes = {}
    for i, col in enumerate(TAX_COLUMNS):
        meta = data["colonnes"][col]
        tt = db.scalar(select(TaxType).where(TaxType.code == meta["sigle"]))
        if tt is None:
            tt = TaxType(code=meta["sigle"], label=meta["libelle"], flow="sortie" if col == "dfe" else "entree", sort_order=i,
                         sources=meta["sources"], note=meta.get("note"), status="a_verifier" if meta.get("note") else "importe")
            db.add(tt)
            db.flush()
        taxes[col] = tt
    sections = {}
    for s in data["sections"]:
        notes = "\n".join(n["texte"] for n in s.get("notes", [])) or None
        sec = HsSection(tariff_version_id=tv.id, number=s["numero"], roman=s["romain"], title=s["titre"], notes=notes,
                        pdf_page=s["page_pdf"])
        db.add(sec)
        sections[s["numero"]] = sec
    db.flush()
    chapters = {}
    for c in data["chapitres"]:
        notes = "\n".join(n["texte"] for n in c.get("notes", [])) or None
        ch = HsChapter(tariff_version_id=tv.id, section_id=sections[c["section"]].id if c["section"] else None,
                       number=c["numero"], title=c["titre"], notes=notes, pdf_page=c["page_pdf"])
        db.add(ch)
        chapters[c["numero"]] = ch
    db.flush()
    rows = []
    for p in data["positions"]:
        digits = p["position"].replace(".", "")
        rows.append(dict(tariff_version_id=tv.id, chapter_id=chapters[int(digits[:2])].id, kind="position", code=p["position"],
                         code_digits=digits, position=p["position"], level=0, label=p["libelle"], parent_labels=[],
                         position_label=None, unit=None, category=None, pdf_page=p["page_pdf"], status="a_verifier",
                         search_text=f"{p['position']} {digits} {p['libelle']}"))
    for l in data["lignes"]:
        rows.append(dict(tariff_version_id=tv.id, chapter_id=chapters[l["chapitre"]].id, kind="ligne", code=l["code"],
                         code_digits=l["code_numerique"], position=l["position"], level=l["niveau"], label=l["libelle"],
                         parent_labels=l["intitules_parents"], position_label=l["libelle_position"], unit=l.get("us"),
                         category=l.get("cat"), pdf_page=l["page_pdf"], status="a_verifier",
                         search_text=" ".join([l["code"], l["code_numerique"], l["libelle"], *l["intitules_parents"],
                                               l["libelle_position"] or ""])))
    ids = {}
    for start in range(0, len(rows), 1000):
        for rid, rcode in db.execute(insert(HsCode).returning(HsCode.id, HsCode.code), rows[start:start + 1000]):
            ids[rcode] = rid
    trows, mismatches = [], 0
    for l in data["lignes"]:
        printed = l["imprime"]
        for i, col in enumerate(TAX_COLUMNS):
            if col not in printed:
                continue
            rate, exempt, note = _rate(col, printed[col])
            if col == "dd" and CAT_DD.get(l.get("cat")) not in (None, printed[col]):
                mismatches += 1
                note = (f"Catégorie {l['cat']} et DD {printed[col]} ne concordent pas avec l'arrêté d'application du TEC "
                        f"(art. 8) : à vérifier.")
            trows.append(dict(hs_code_id=ids[l["code"]], tax_type_id=taxes[col].id, sort_order=i, printed_value=printed[col],
                              rate_percent=rate, exempt=exempt, status="a_verifier", note=note))
    for start in range(0, len(trows), 5000):
        db.execute(insert(NationalTariff), trows[start:start + 5000])
    report = dict(document=code, sha256=data["sha256"], sections=len(sections), chapitres=len(chapters),
                  positions=len(data["positions"]), lignes=len(data["lignes"]), valeurs=len(trows),
                  categorie_dd_discordants=mismatches, anomalies_extraction=len(data["anomalies"]))
    audit.record(db, "tariff.import", actor=actor, entity_type="tariff_version", entity_id=code, lignes=len(data["lignes"]))
    db.flush()
    return _finish(job, "termine", report, sf.id)


# ---------------------------------------------------------------------------------------------- dictionnaire
def import_glossary(db: Session, root: pathlib.Path, actor=None) -> dict:
    data = json.loads((root / "data/extracted/glossaire_code_douanes.json").read_text())
    job = _job(db, "glossary_json", data["source"])
    if db.scalar(select(LegalDocument).where(LegalDocument.code == data["source"])) is None:
        raise AppError(400, "missing_document", "Le Code des douanes doit être importé avant le dictionnaire")
    added = 0
    for t in data["termes"]:
        exists = db.scalar(select(GlossaryTerm).where(GlossaryTerm.document_code == data["source"], GlossaryTerm.term == t["terme"]))
        if exists:
            continue
        db.add(GlossaryTerm(term=t["terme"], definition=t["definition"], document_code=data["source"],
                            article_number=data["article"], item_number=t["numero"], pdf_page=data["page_pdf"][0],
                            status=data["statut"]))
        added += 1
    db.flush()
    return _finish(job, "termine" if added else "ignore", dict(document=data["source"], termes_ajoutes=added,
                                                               termes_source=len(data["termes"])))


# ---------------------------------------------------------------------------------------------- bibliothèque
def import_library(db: Session, root: pathlib.Path, actor=None) -> dict:
    docs = json.loads((root / "data/extracted/bibliotheque.json").read_text())["documents"]
    job = _job(db, "library_json", "bibliotheque")
    added, pages_total, refs_only = 0, 0, 0
    for d in docs:
        if db.scalar(select(LegalDocument).where(LegalDocument.code == d["code"])) is not None:
            continue
        ext = pathlib.Path(d["fichier"]).suffix.lstrip(".")
        kind = ext if ext in ("doc", "docx") else ("pdf_scan" if d["pages_ocr"] * 2 > d["pages"] else "pdf_texte")
        sf = _source_file(db, root, d["fichier"], d["sha256"], max(d["pages"], 1), kind)
        notes = [d["note_droits"]] if d["note_droits"] else []
        if d["pages_ocr"]:
            notes.append(f"{d['pages_ocr']} page(s) sur {d['pages']} lues par OCR (confiance moyenne "
                         f"{d['confiance_ocr_moyenne']} %) : texte non relu, à vérifier contre le PDF.")
        short = d["reference"] if len(d["reference"]) <= 80 else d["reference"][:79] + "…"
        db.add(LegalDocument(code=d["code"], title=d["titre"][:255], short_title=short, reference=d["reference"][:255],
                             doc_type=d["type"], document_date=date.fromisoformat(d["date_document"]) if d["date_document"] else None,
                             status=d["statut"], notes=" ".join(notes) or None, source_file_id=sf.id, rights=d["droits"],
                             source_url=d["url"], category="bibliotheque"))
        if d["texte_inclus"]:
            folder = root / d["dossier_texte"]
            for p in d["pages_detail"]:
                txt = (folder / f"page-{p['page']:03d}.txt").read_text()
                db.add(SourcePage(source_file_id=sf.id, pdf_page=p["page"], printed_page=None, ocr=p["methode"] == "ocr",
                                  text=txt, ocr_confidence=p["confiance"]))
                pages_total += 1
        else:
            refs_only += 1
        added += 1
        db.flush()
    report = dict(documents_ajoutes=added, pages_indexees=pages_total, references_sans_texte=refs_only)
    if added:
        audit.record(db, "library.import", actor=actor, entity_type="bibliotheque", entity_id="bibliotheque", documents=added)
    return _finish(job, "termine" if added else "ignore", report)


# ---------------------------------------------------------------------------------------------- versions du Code
def _paragraphs(text: str) -> list[str]:
    """Recompose les alinéas de la consolidation (lignes coupées à la largeur de la page)."""
    joined = re.sub(r"\s*\n\s*", " ", text.strip())
    parts = re.split(r"\s(?=(?:\d{1,2}|[a-z])\)\s)", joined)
    return [p.strip() for p in parts if p.strip()]


def import_code_versions(db: Session, root: pathlib.Path, actor=None) -> dict:
    data = json.loads((root / "data/extracted/code_douanes_consolide_2017.json").read_text())
    job = _job(db, "legal_versions_json", "code-douanes-2015")
    doc = db.scalar(select(LegalDocument).where(LegalDocument.code == "code-douanes-2015"))
    if doc is None:
        raise AppError(400, "missing_document", "Le Code des douanes doit être importé avant ses versions")
    src = db.scalar(select(LegalDocument).where(LegalDocument.code == "src-code-douanes-consolide-2017"))
    new_versions, notes = 0, 0
    marker = "Note de vérification (consolidation LF 2017)"
    for c in data["modifies"]:
        art = db.scalar(select(LegalArticle).where(LegalArticle.document_id == doc.id, LegalArticle.number == c["article"]))
        if art is None:
            continue
        current = next((v for v in reversed(art.versions) if v.is_current), None)
        if c["marque_lf2017"]:
            if any(v.version_label == LF2017_LABEL for v in art.versions):
                continue
            body = re.sub(r"^\(L\.?\s*F\.?\s*2017\)\s*", "", c["texte_2017"])
            paras = _paragraphs(body)
            db.add(LegalVersion(
                article_id=art.id, version_label=LF2017_LABEL,
                content_html="".join(f"<p>{html.escape(p, quote=False)}</p>" for p in paras), content_text="\n".join(paras),
                valid_from=None, valid_to=None, status="a_verifier", pdf_page_start=c["page_pdf"], pdf_page_end=c["page_pdf"],
                source_file_id=src.source_file_id if src else None, is_current=True,
                editorial_note=("Texte repris de la consolidation droit-afrique.com « modifié par la loi de finances 2017 », "
                                "publiée sur le site du Journal officiel, où l'article porte la mention « (L.F.2017) ». "
                                "Date d'effet non précisée dans la source. À vérifier contre la loi de finances 2017.")))
            if current is not None:
                current.is_current = False
                current.editorial_note = ((current.editorial_note + "\n") if current.editorial_note else "") + (
                    "Version d'origine (2015). Une version modifiée par la loi de finances 2017 est enregistrée : à vérifier.")
            new_versions += 1
        elif current is not None and marker not in (current.editorial_note or ""):
            current.editorial_note = ((current.editorial_note + "\n") if current.editorial_note else "") + (
                f"{marker} : la consolidation « modifiée par la loi de finances 2017 » publiée sur le site du Journal officiel "
                f"présente un texte différent sur {c['mots_differents']} mot(s), sans mention de modification. "
                "À vérifier contre le texte promulgué.")
            notes += 1
    for number in data["absents_2017"]:
        art = db.scalar(select(LegalArticle).where(LegalArticle.document_id == doc.id, LegalArticle.number == number))
        current = art and next((v for v in reversed(art.versions) if v.is_current), None)
        if current is not None and marker not in (current.editorial_note or ""):
            current.editorial_note = ((current.editorial_note + "\n") if current.editorial_note else "") + (
                f"{marker} : article absent de la consolidation « modifiée par la loi de finances 2017 ». À vérifier.")
            notes += 1
    db.flush()
    report = dict(document="code-douanes-2015", nouvelles_versions=new_versions, notes_ajoutees=notes)
    if new_versions or notes:
        audit.record(db, "legal.versions", actor=actor, entity_type="legal_document", entity_id="code-douanes-2015", **report)
    return _finish(job, "termine" if (new_versions or notes) else "ignore", report)


def import_references(db: Session, root: pathlib.Path, actor=None) -> list[dict]:
    """Ordre imposé : bibliothèque (fichiers sources), tarif, dictionnaire, versions du Code."""
    return [import_library(db, root, actor), import_tariff(db, root, actor), import_glossary(db, root, actor),
            import_code_versions(db, root, actor)]
