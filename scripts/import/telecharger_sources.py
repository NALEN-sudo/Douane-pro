"""Télécharge les sources officielles listées dans documents/sources/sources_officielles.json.

Pour chaque document : téléchargement avec reprise, contrôle de la taille annoncée, empreinte SHA-256,
enregistrement dans documents/official/<categorie>/<id>.<ext>, et mise à jour du registre
documents/sources/registre.json (URL, date, taille, empreinte, en-têtes Last-Modified).
Un fichier déjà présent avec la même empreinte n'est pas retéléchargé.

Usage : python3 -I scripts/import/telecharger_sources.py [--priorite N] [--id ID ...]
"""
import argparse
import datetime
import hashlib
import json
import pathlib
import sys
import urllib.parse
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[2]
CATALOGUE = ROOT / "documents/sources/sources_officielles.json"
REGISTRE = ROOT / "documents/sources/registre.json"
DEST = ROOT / "documents/official"


def sha256(path: pathlib.Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def download(url: str, target: pathlib.Path) -> dict:
    part = target.with_suffix(target.suffix + ".part")
    headers = {"User-Agent": "DOUANE-GUINEE-PRO/1.0 (import documentaire)"}
    start = part.stat().st_size if part.exists() else 0
    if start:
        headers["Range"] = f"bytes={start}-"
    req = urllib.request.Request(url, headers=headers)
    with urllib.request.urlopen(req, timeout=120) as r:
        mode = "ab" if start and r.status == 206 else "wb"
        with open(part, mode) as f:
            while chunk := r.read(1 << 16):
                f.write(chunk)
        meta = {"last_modified": r.headers.get("Last-Modified"), "content_type": r.headers.get("Content-Type")}
    part.replace(target)
    return meta


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--priorite", type=int, default=3, help="télécharger les priorités 1 à N (défaut : 3, tout)")
    ap.add_argument("--id", nargs="*", help="identifiants précis")
    args = ap.parse_args()
    cat = json.loads(CATALOGUE.read_text())["documents"]
    reg = json.loads(REGISTRE.read_text()) if REGISTRE.exists() else {}
    todo = [d for d in cat if (args.id and d["id"] in args.id) or (not args.id and d["priorite"] <= args.priorite)]
    errors = 0
    for d in todo:
        ext = pathlib.PurePosixPath(urllib.parse.urlparse(d["url"]).path).suffix.lower() or ".bin"
        target = DEST / d["categorie"] / f"{d['id']}{ext}"
        target.parent.mkdir(parents=True, exist_ok=True)
        known = reg.get(d["id"])
        if known and target.exists() and sha256(target) == known["sha256"]:
            print(f"déjà présent   {d['id']}")
            continue
        try:
            meta = download(d["url"], target)
        except Exception as e:  # le rapport final liste les échecs ; rien n'est inventé
            errors += 1
            print(f"ÉCHEC          {d['id']} : {e}", file=sys.stderr)
            continue
        size = target.stat().st_size
        if d.get("taille_annoncee") and size != d["taille_annoncee"]:
            print(f"ATTENTION      {d['id']} : taille {size} ≠ annoncée {d['taille_annoncee']}", file=sys.stderr)
        reg[d["id"]] = {"titre": d["titre"], "url": d["url"], "fichier": str(target.relative_to(ROOT)), "taille": size,
                        "sha256": sha256(target), "telecharge_le": datetime.datetime.now(datetime.timezone.utc).isoformat(),
                        **meta, "statut": "importe"}
        print(f"téléchargé     {d['id']} ({size / 1e6:.1f} Mo)")
        REGISTRE.write_text(json.dumps(reg, ensure_ascii=False, indent=1))
    REGISTRE.write_text(json.dumps(reg, ensure_ascii=False, indent=1))
    print(f"{len(todo) - errors}/{len(todo)} documents disponibles ; registre : {REGISTRE.relative_to(ROOT)}")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
