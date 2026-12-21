"""Extrait le texte, page par page, de chaque source du registre.

- Page PDF avec couche texte (au moins 200 caractères) : texte natif, méthode « texte ».
- Page PDF scannée : rendu à 300 dpi puis Tesseract (fra), méthode « ocr ».
- .doc et .docx : conversion LibreOffice en texte, une seule « page ».

Sortie : data/raw/texte/<id>/page-NNN.txt et data/raw/texte/<id>/meta.json
(méthode par page, confiance moyenne Tesseract). Tout texte issu de l'OCR reste
« À vérifier » tant qu'il n'a pas été relu contre le PDF.

Usage : python3 -I scripts/import/extraire_texte_sources.py [--jobs 2] [--id ID ...]
"""
import argparse
import json
import os
import pathlib
import subprocess
import sys
import tempfile
from concurrent.futures import ProcessPoolExecutor

ROOT = pathlib.Path(__file__).resolve().parents[2]
REGISTRE = ROOT / "documents/sources/registre.json"
OUT = ROOT / "data/raw/texte"
MIN_CHARS = 200


def ocr_page(args):
    pdf, index, target = args
    import pymupdf

    with tempfile.TemporaryDirectory() as tmp:
        png = pathlib.Path(tmp) / "p.png"
        doc = pymupdf.open(pdf)
        doc[index].get_pixmap(dpi=300, colorspace=pymupdf.csGRAY).save(png)
        env = dict(os.environ, OMP_THREAD_LIMIT="1")
        base = pathlib.Path(tmp) / "out"
        subprocess.run(["tesseract", str(png), str(base), "-l", "fra", "--psm", "4", "txt", "tsv"],
                       capture_output=True, env=env, check=True)
        txt = base.with_suffix(".txt").read_text()
        tsv = base.with_suffix(".tsv").read_text()
    confs = [float(r.split("\t")[10]) for r in tsv.splitlines()[1:]
             if len(r.split("\t")) > 11 and r.split("\t")[11].strip() and float(r.split("\t")[10]) >= 0]
    pathlib.Path(target).write_text(txt)
    return index, round(sum(confs) / len(confs), 1) if confs else None


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--jobs", type=int, default=2)
    ap.add_argument("--id", nargs="*")
    args = ap.parse_args()
    import pymupdf

    reg = json.loads(REGISTRE.read_text())
    todo = []
    metas = {}
    for key, entry in reg.items():
        if args.id and key not in args.id:
            continue
        src = ROOT / entry["fichier"]
        out = OUT / key
        out.mkdir(parents=True, exist_ok=True)
        meta = {"source": entry["fichier"], "sha256": entry["sha256"], "pages": []}
        if src.suffix in (".doc", ".docx"):
            with tempfile.TemporaryDirectory() as tmp:
                subprocess.run(["soffice", "--headless", "--convert-to", "txt:Text (encoded):UTF8", "--outdir", tmp, str(src)],
                               capture_output=True, check=True)
                txt = next(pathlib.Path(tmp).glob("*.txt")).read_text()
            (out / "page-001.txt").write_text(txt)
            meta["pages"].append({"page": 1, "methode": "conversion", "caracteres": len(txt)})
        else:
            doc = pymupdf.open(src)
            for i, page in enumerate(doc):
                txt = page.get_text()
                target = out / f"page-{i + 1:03d}.txt"
                if len(txt.strip()) >= MIN_CHARS:
                    target.write_text(txt)
                    meta["pages"].append({"page": i + 1, "methode": "texte", "caracteres": len(txt)})
                else:
                    meta["pages"].append({"page": i + 1, "methode": "ocr"})
                    todo.append((key, str(src), i, str(target)))
        metas[key] = meta
    print(f"{len(metas)} documents, {len(todo)} pages à passer en OCR", flush=True)
    with ProcessPoolExecutor(args.jobs) as pool:
        futures = {pool.submit(ocr_page, (src, i, target)): key for key, src, i, target in todo}
        for n, (fut, key) in enumerate(futures.items(), 1):
            index, conf = fut.result()
            page = metas[key]["pages"][index]
            page["confiance"] = conf
            page["caracteres"] = len(pathlib.Path(OUT / key / f"page-{index + 1:03d}.txt").read_text())
            if n % 10 == 0 or n == len(todo):
                print(f"OCR {n}/{len(todo)}", flush=True)
    for key, meta in metas.items():
        (OUT / key / "meta.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1))
    return 0


if __name__ == "__main__":
    sys.exit(main())
