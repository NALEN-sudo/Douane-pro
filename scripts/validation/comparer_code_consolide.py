"""Compare, article par article, le Code des douanes 2015 (PDF d'origine) et la version
« modifiée par la loi de finances 2017 » (consolidation droit-afrique.com hébergée sur le site
du Journal officiel).

Comparaison mot à mot, sans la ponctuation, la casse ni la numérotation des alinéas (« 1. » / « 1) »).
Un article est signalé comme modifié s'il diffère de plus de 3 mots. Le texte de la version 2017
de chaque article signalé est conservé pour import comme nouvelle version « À vérifier ».

Sortie : data/extracted/code_douanes_consolide_2017.json, data/exports/rapport_comparaison_code_2017.md
Usage : python3 -I scripts/validation/comparer_code_consolide.py
"""
import difflib
import html
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC_DIR = ROOT / "data/raw/texte/code-douanes-consolide-2017"
CODE_2015 = ROOT / "data/extracted/code_douanes.json"
OUT = ROOT / "data/extracted/code_douanes_consolide_2017.json"
REPORT = ROOT / "data/exports/rapport_comparaison_code_2017.md"
ART_RE = re.compile(r"(?m)^\s*Art\.?\s*(\d+)\s*\.?\s*(bis|ter|quater)?\s*[.)]?\s*[-‐–]?\s*(?=\S)")


def words(text):
    text = html.unescape(re.sub(r"<[^>]+>", " ", text)).replace("’", "'").lower()
    # numéros d'alinéa « 1. », « 1) », « a) », « ii) » : retirés des deux côtés
    text = re.sub(r"(?:(?<=\s)|^)(\d{1,2}|[a-z]{1,2}|[ivx]{1,4})[.)](?=\s)", " ", " " + text)
    for a, b in (("règlement", "réglement"), ("évènement", "événement"), ("œ", "oe")):
        text = text.replace(a, b)
    return re.findall(r"[a-zàâäçéèêëîïôöùûüœæ0-9]+", text)


def walk(nodes):
    for n in nodes:
        if n.get("k") == "a":
            yield n
        else:
            yield from walk(n.get("children", []))


def main() -> int:
    pages = sorted(SRC_DIR.glob("page-*.txt"))
    text, page_of = "", []
    for p in pages:
        t = p.read_text()
        page_of.append((len(text), int(p.stem.split("-")[1])))
        text += t + "\n"
    matches = list(ART_RE.finditer(text))
    arts17 = {}
    for i, m in enumerate(matches):
        key = m.group(1) + (f" {m.group(2)}" if m.group(2) else "")
        end = matches[i + 1].start() if i + 1 < len(matches) else len(text)
        body = text[m.end():end]
        # titres de subdivisions (Titre, Chapitre, Section…) en fin de corps : retirés
        body = re.split(r"(?m)^\s*(?:(?:Titre|Chapitre|Section|Sous[‐-]chapitre|Sous[‐-]section|Paragraphe)\s+[\dIVX]+\s*[‐-]"
                        r"|[A-H]\s*[‐-]\s+[A-ZÉ])", body)[0]
        page = max(pg for off, pg in page_of if off <= m.start())
        arts17[key] = {"texte": re.sub(r"[ \t]+", " ", body).strip(), "page_pdf": page}
    tree = json.loads(CODE_2015.read_text())
    arts15 = {}
    for a in walk(tree):
        key = a["n"].replace("bis", " bis").replace("  ", " ").strip()
        arts15[key] = " ".join(t for _, t in a["p"])
    common = [k for k in arts15 if k in arts17]
    only15 = [k for k in arts15 if k not in arts17]
    only17 = [k for k in arts17 if k not in arts15]
    changed = []
    for k in common:
        w15, w17 = words(arts15[k]), words(arts17[k]["texte"])
        sm = difflib.SequenceMatcher(a=w15, b=w17, autojunk=False)
        ops = [op for op in sm.get_opcodes() if op[0] != "equal"]
        n = sum(max(i2 - i1, j2 - j1) for _, i1, i2, j1, j2 in ops)
        if n > 3:
            changed.append({"article": k, "mots_differents": n, "ratio": round(sm.ratio(), 3),
                            "differences": [{"op": op, "avant": " ".join(w15[i1:i2]), "apres": " ".join(w17[j1:j2])}
                                            for op, i1, i2, j1, j2 in ops][:12],
                            "texte_2017": arts17[k]["texte"], "page_pdf": arts17[k]["page_pdf"],
                            "marque_lf2017": bool(re.match(r"\(L\.?\s*F\.?\s*2017\)", arts17[k]["texte"]))})
    data = {"source": "documents/official/juridique/code-douanes-consolide-2017.pdf",
            "nature": "Consolidation droit-afrique.com « modifié par la loi de finances 2017 », hébergée sur journal-officiel.sgg.gov.gn",
            "statut": "a_verifier", "articles_2017": len(arts17), "articles_2015": len(arts15),
            "absents_2017": only15, "nouveaux_2017": only17, "modifies": changed}
    OUT.write_text(json.dumps(data, ensure_ascii=False, indent=1))
    rep = ["# Comparaison du Code des douanes 2015 et de la version modifiée par la LF 2017", "",
           f"- Articles lus dans la version 2017 : {len(arts17)} ; dans le Code 2015 : {len(arts15)}",
           f"- Absents de la version 2017 : {', '.join(only15) or 'aucun'}",
           f"- Nouveaux dans la version 2017 : {', '.join(only17) or 'aucun'}",
           f"- Articles différents de plus de 3 mots : {len(changed)}", ""]
    for c in changed:
        rep.append(f"## Article {c['article']} ({c['mots_differents']} mots, page {c['page_pdf']})")
        for d in c["differences"]:
            rep.append(f"- {d['op']} : « {d['avant'][:200]} » → « {d['apres'][:200]} »")
        rep.append("")
    REPORT.write_text("\n".join(rep) + "\n")
    print("\n".join(rep[:7]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
