"""Extraction du Tarif extérieur commun CEDEAO, version SH 2022 (version Guinée, publiée par la DGD).

Le PDF est un export Excel : chaque ligne tarifaire est une rangée de cellules. Le texte est
reconstruit à partir de la position des mots :
- colonne CODE (x < 90) : code tarifaire XXXX.XX.XX.XX, ou position XX.XX ;
- colonne DÉSIGNATION (90 <= x < colonne « Cat. ») : libellé, éventuellement sur plusieurs lignes ;
- colonnes de droits : Cat., Us, DD, RTL, AC, TVA, PC, CA (entrée) et DFE (sortie).
Les valeurs sont alignées en bas de la cellule, le code au milieu, le libellé en haut.

Les sigles des colonnes sont repris tels qu'imprimés dans le document ; leur signification n'y
figure pas et n'est donc pas inventée ici (voir DATA_SOURCES.md).

Sortie : data/extracted/tec_sh2022.json et data/exports/rapport_tec_sh2022.md
Usage : python3 -I scripts/import/parse_tec.py
"""
import collections
import hashlib
import json
import pathlib
import re
import sys

import pymupdf

ROOT = pathlib.Path(__file__).resolve().parents[2]
PDF = ROOT / "documents/official/tarif/tec-sh2022-guinee.pdf"
OUT = ROOT / "data/extracted/tec_sh2022.json"
REPORT = ROOT / "data/exports/rapport_tec_sh2022.md"

CODE_RE = re.compile(r"^\d{4}\.\d{2}\.\d{2}\.\d{2}$")
POS_RE = re.compile(r"^\d{2}\.?\d{2}$")  # « 29.31 » ; parfois imprimé « 2931 »
ROMAN = {"I": 1, "II": 2, "III": 3, "IV": 4, "V": 5, "VI": 6, "VII": 7, "VIII": 8, "IX": 9, "X": 10, "XI": 11,
         "XII": 12, "XIII": 13, "XIV": 14, "XV": 15, "XVI": 16, "XVII": 17, "XVIII": 18, "XIX": 19, "XX": 20, "XXI": 21}
COLUMNS = ["cat", "us", "dd", "rtl", "ac", "tva", "pc", "ca", "dfe"]
HEADER_WORDS = {"DROITS", "ET", "TAXES", "CODE", "DESIGNATION", "DES", "PRODUITS", "ENTREE", "SORTIE", "Cat.", "Us",
                "DD", "RTL", "AC", "TVA", "PC", "CA", "DFE", "**"}
VALUE_X = 305  # à droite : colonnes de droits
# une valeur de droit : nombre, taux, « ex », ou unité ; un mot de libellé débordant (« ou », « et ») n'en est pas une
VALUE_RE = re.compile(r"^(\d+(,\d+)?%?|ex|Ex|EX|-|kg|Kg|u|l|m|m2|m²|m3|m3\(\*\)|\d*u|carat|kWh|1000u|u\(jeu\)|pa|g|t)$")


def is_value(w):
    """Un mot est une valeur s'il commence dans les colonnes de droits. Le libellé s'arrête avant
    x = 314 (aucun mot de libellé ne commence au-delà dans les 402 pages) ; « Cat. » commence à 315,9."""
    return w[0] >= 314.5


def lines_of(words, tol=2.6):
    """Regroupe les mots en lignes (même ordonnée à tol près)."""
    out = []
    for w in sorted(words, key=lambda w: (w[1], w[0])):
        if out and abs(w[1] - out[-1]["y"]) <= tol:
            out[-1]["w"].append(w)
        else:
            out.append({"y": w[1], "w": [w]})
    for ln in out:
        ln["w"].sort(key=lambda w: w[0])
        ln["text"] = " ".join(w[4] for w in ln["w"])
    return out


def is_header(ln):
    toks = {w[4] for w in ln["w"]}
    return ("DD" in toks and "TVA" in toks) or ("CODE" in toks and "DESIGNATION" in toks) or (
        toks <= HEADER_WORDS and (len(toks) >= 2 or bool(toks & {"PRODUITS", "ENTREE", "SORTIE", "Cat.", "Us"})))


def clean(text):
    text = re.sub(r"\s+", " ", text).strip()
    text = text.replace("‟", "'").replace("„", "'").replace("Ŕ", "-")
    return text


def dash_level(text):
    m = re.match(r"^(-+)\s*", text)
    if not m:
        return 0, text
    return len(m.group(1)), text[m.end():]


deleted = []


def parse():
    doc = pymupdf.open(PDF)
    sections, chapters, positions, lines = [], [], [], []
    anomalies = []
    mode = "preambule"
    cur_section = cur_chapter = None
    notes_buf = []
    title_buf = []
    pending = []  # codes dans l'ordre du document
    subheads = []  # pile des intitulés à tirets (niveau, texte)
    cur_position = None

    def flush_notes():
        nonlocal notes_buf
        if not notes_buf:
            return
        target = cur_chapter if cur_chapter is not None else cur_section
        if target is not None:
            target.setdefault("notes", []).extend(notes_buf)
        notes_buf = []

    for pno in range(12, doc.page_count):
        page = doc[pno]
        words = [w for w in page.get_text("words") if w[1] > 40]
        page_lines = lines_of(words)
        # les rangées du tableau : on travaille en cellules (lignes de libellé consécutives)
        i = 0
        while i < len(page_lines):
            ln = page_lines[i]
            text = ln["text"]
            first = ln["w"][0]
            # Titres de section et de chapitre (centrés)
            m_sec = re.match(r"^Section ([IVX]+)$", text, re.I)
            m_chap = re.match(r"^Chapitre (\d{1,2})$", text)
            if m_sec and first[0] > 150:
                flush_notes()
                cur_section = {"numero": ROMAN[m_sec.group(1).upper()], "romain": m_sec.group(1).upper(), "titre": "",
                               "page_pdf": pno + 1}
                sections.append(cur_section)
                cur_chapter = None
                mode, title_buf = "titre_section", []
                i += 1
                continue
            if m_chap and first[0] > 150:
                if mode == "titre_section" and cur_section is not None:
                    cur_section["titre"] = clean(" ".join(title_buf))
                flush_notes()
                cur_chapter = {"numero": int(m_chap.group(1)), "section": cur_section["numero"] if cur_section else None,
                               "titre": "", "page_pdf": pno + 1}
                chapters.append(cur_chapter)
                mode, title_buf = "titre_chapitre", []
                subheads, cur_position = [], None
                i += 1
                continue
            if text.startswith("Amendements CEDEAO"):
                mode = "fin"
                i += 1
                continue
            if is_header(ln):
                flush_notes()
                if mode in ("titre_chapitre", "titre_section"):
                    target = cur_chapter if mode == "titre_chapitre" else cur_section
                    target["titre"] = clean(" ".join(title_buf))
                mode = "table"
                i += 1
                continue
            if re.fullmatch(r"_+", text):
                i += 1
                continue
            if mode in ("titre_section", "titre_chapitre"):
                if re.match(r"^Notes?\b", text) and first[0] < 80:
                    target = cur_chapter if mode == "titre_chapitre" else cur_section
                    target["titre"] = clean(" ".join(title_buf))
                    mode = "notes"
                    notes_buf.append({"page_pdf": pno + 1, "texte": clean(text)})
                else:
                    title_buf.append(text)
                i += 1
                continue
            if mode == "notes":
                notes_buf.append({"page_pdf": pno + 1, "texte": clean(text)})
                i += 1
                continue
            if mode != "table":
                i += 1
                continue

            # --- Mode tableau ---
            code_words = [w for w in ln["w"] if w[0] < 90]
            value_words = [w for w in ln["w"] if is_value(w)]
            desig_words = [w for w in ln["w"] if 90 <= w[0] and not is_value(w)]
            for w in code_words:
                if CODE_RE.match(w[4]):
                    entry = {"code": w[4], "y": w[1], "page_pdf": pno + 1, "lib": [], "valeurs": None}
                    ln["code_entry"] = entry
                    pending.append(entry)
                    lines.append(entry)
                elif re.fullmatch(r"\[\d{2}\.\d{2}\]", w[4]):
                    deleted.append({"position": w[4].strip("[]"), "page_pdf": pno + 1})
                elif POS_RE.match(w[4]):
                    cur_position = {"position": f"{w[4].replace('.', '')[:2]}.{w[4].replace('.', '')[2:]}", "page_pdf": pno + 1, "lib": [],
                                    "y": w[1],
                                    "chapitre": cur_chapter["numero"] if cur_chapter else None}
                    positions.append(cur_position)
                    subheads = []
                else:
                    anomalies.append(f"p. {pno + 1} : mot inattendu en colonne CODE « {w[4]} »")
            ln["desig"] = clean(" ".join(w[4] for w in desig_words))
            ln["has_code"] = any(CODE_RE.match(w[4]) for w in code_words)
            ln["has_pos"] = any(POS_RE.match(w[4]) for w in code_words)
            ln["values"] = value_words
            i += 1

        # Deuxième passe sur la page : affecter libellés et valeurs aux codes de la page
        table_lines = [ln for ln in page_lines if "desig" in ln]
        assign_page(table_lines, lines, positions, anomalies, pno + 1)
    return sections, chapters, positions, lines, anomalies


def assign_page(tlines, all_lines, positions, anomalies, page):
    codes = [e for e in all_lines if e["page_pdf"] == page]
    if pending_heads and codes:  # intitulés restés en bas de la page précédente
        codes[0].setdefault("_heads", []).extend(pending_heads)
        pending_heads.clear()
    pos_here = [p for p in positions if p["page_pdf"] == page]
    # Cellules de libellé : lignes de désignation consécutives séparées de moins de 9,5 points
    # Le numéro de position est centré dans sa cellule : sa ligne ne coupe pas la cellule. Une ligne tarifaire
    # ne rejoint jamais une cellule de position (et inversement).
    cells = []
    for ln in tlines:
        if not ln["desig"] and not ln["has_pos"]:
            continue
        # interligne d'une même cellule : 7,8 à 8 points ; deux rangées distinctes : au moins 9,3 points
        joins = (cells and ln["y"] - cells[-1]["y_end"] < 8.8 and not ln["desig"].startswith("-")
                 and not (ln.get("code_entry") is not None and cells[-1]["pos"])
                 and not (ln["has_pos"] and cells[-1].get("has_code")))
        if joins:
            if ln["desig"]:
                cells[-1]["text"].append(ln["desig"])
            cells[-1]["y_end"] = ln["y"]
            cells[-1]["pos"] = cells[-1]["pos"] or ln["has_pos"]
            cells[-1]["has_code"] = cells[-1].get("has_code") or ln.get("code_entry") is not None
        else:
            cells.append({"y0": ln["y"], "y_end": ln["y"], "text": [ln["desig"]] if ln["desig"] else [],
                          "pos": ln["has_pos"], "has_code": ln.get("code_entry") is not None})
    # Une ligne commençant par un tiret mais placée juste au-dessus du code centré appartient au code :
    # on rattache chaque cellule au code dont l'ordonnée tombe dans [y0 - 1, y_end + 6]
    # Chaque code va à la cellule de libellé la plus proche (code centré, en haut ou en bas de sa cellule :
    # au plus 8,5 points au-dessus de la première ligne ou au-dessous de la dernière). Une cellule de position
    # ne reçoit un code que s'il est dans l'étendue même de son texte : position à ligne unique, libellé partagé.
    def dist(cell, y):
        return 0.0 if cell["y0"] - 1 <= y <= cell["y_end"] + 1 else min(abs(y - cell["y0"]), abs(y - cell["y_end"]))

    for cell in cells:
        cell["owner"] = None
    for e in codes:
        cands = sorted((dist(c, e["y"]), k) for k, c in enumerate(cells)
                       if c["y0"] - 8.5 <= e["y"] <= c["y_end"] + 8.5 and c["owner"] is None
                       and (not c["pos"] or dist(c, e["y"]) == 0.0) and c["text"])
        if cands:
            cell = cells[cands[0][1]]
            cell["owner"] = e
            if cell["pos"]:
                cell["shared"] = True
    # Code placé en haut d'une cellule haute, loin de son libellé : première cellule libre sous le code,
    # avant le code suivant
    ordered = sorted(codes, key=lambda e: e["y"])
    for k, e in enumerate(ordered):
        if any(c["owner"] is e for c in cells):
            continue
        nxt_y = ordered[k + 1]["y"] if k + 1 < len(ordered) else 10_000
        cand = [c for c in cells if c["owner"] is None and not c["pos"] and c["text"] and e["y"] < c["y0"] < nxt_y - 1]
        if cand:
            cand[0]["owner"] = e
    # Numéro de position seul sur sa rangée : l'intitulé est dans les cellules libres (sans tiret) qui suivent
    for idx, cell in enumerate(cells):
        if cell["pos"] and not cell["text"]:
            j = idx + 1
            while (j < len(cells) and cells[j]["owner"] is None and not cells[j]["pos"] and cells[j]["text"]
                   and not cells[j]["text"][0].startswith("-")):
                cell["text"].extend(cells[j]["text"])
                cells[j]["merged"] = True
                j += 1
    # Fusion : cellule à tiret suivie d'une cellule de continuation rattachée au même code
    for idx, cell in enumerate(cells):
        if cell["owner"] is None and idx + 1 < len(cells) and cells[idx + 1]["owner"] is not None:
            nxt = cells[idx + 1]
            if nxt["y0"] - cell["y_end"] < 9.5 and nxt["owner"]["y"] - cell["y0"] < 12 and not nxt["text"][0].startswith("-"):
                nxt["text"] = cell["text"] + nxt["text"]
                nxt["y0"] = cell["y0"]
                cell["merged"] = True
    for cell in cells:
        if cell.get("merged"):
            continue
        text = clean(" ".join(cell["text"]))
        if cell["owner"] is not None:
            cell["owner"]["lib"].append(text)
            cell["owner"]["_order"] = cell["y0"]
        if cell["pos"]:
            # la position dont le numéro est dans l'étendue de la cellule (géométrie, pas ordre)
            target = next((p for p in pos_here if cell["y0"] - 1 <= p["y"] <= cell["y_end"] + 1 and not p["lib"]), None)
            if target is not None and text:
                target["lib"].append(text)
                target["_y"] = cell["y0"]
        elif cell["owner"] is None and text:
            # intitulé à tirets (sous-position non tarifaire) ou suite d'intitulé de position
            codes_after = [e for e in codes if e["y"] > cell["y0"]]
            anchor = codes_after[0] if codes_after else None
            all_lines_entry = {"y": cell["y0"], "texte": text, "page": page}
            if anchor is not None:
                anchor.setdefault("_heads", []).append(all_lines_entry)
            else:
                # en bas de page : s'applique aux codes de la page suivante
                pending_heads.append(all_lines_entry)
    # Valeurs : on part de la ligne du code et on descend tant que la ligne est la suite de la même
    # rangée (suite de libellé ou valeurs seules) ; on s'arrête à un autre code, une position ou un
    # intitulé à tirets. Les valeurs sont prises dans l'ordre des abscisses.
    consumed = set()
    for idx, ln in enumerate(tlines):
        e = ln.get("code_entry")
        if e is None:
            continue
        frags = list(ln["values"])
        consumed.add(idx)
        # valeurs alignées en haut de la cellule, juste au-dessus d'un code centré
        if idx > 0 and (idx - 1) not in consumed:
            up = tlines[idx - 1]
            if up.get("code_entry") is None and not up["has_pos"] and ln["y"] - up["y"] <= 4.5 and up["values"]:
                frags = list(up["values"]) + frags
                consumed.add(idx - 1)
        j = idx + 1
        prev_y = ln["y"]
        while len(frags) < len(COLUMNS) and j < len(tlines):
            nxt = tlines[j]
            # même cellule : écart de moins de 9,5 points (l'interligne d'une rangée est d'environ 8)
            if nxt.get("code_entry") is not None or nxt["has_pos"] or nxt["y"] - prev_y >= 9.5:
                break
            frags.extend(nxt["values"])
            consumed.add(j)
            prev_y = nxt["y"]
            j += 1
        if not frags:
            # cellule haute : les valeurs sont alignées en bas, parfois à plus de 9,5 points du texte
            nxt_code_y = next((t["y"] for t in tlines[idx + 1:] if t.get("code_entry") is not None or t["has_pos"]), 10_000)
            for k in range(idx + 1, len(tlines)):
                t = tlines[k]
                if t["y"] >= nxt_code_y:
                    break
                if k not in consumed and len(t["values"]) >= len(COLUMNS) - 1 and not t["desig"].startswith("-"):
                    frags = list(t["values"])
                    consumed.add(k)
                    break
        e["valeurs"] = columns_of(frags)
        if len(frags) != len(COLUMNS):
            anomalies.append(f"p. {page} : {e['code']} : {len(frags)} valeurs lues au lieu de 9 "
                             f"({' '.join(w[4] for w in sorted(frags, key=lambda w: w[0]))})")
    for idx, ln in enumerate(tlines):
        if idx in consumed or not ln["values"]:
            continue
        toks = [w[4] for w in sorted(ln["values"], key=lambda w: w[0])]
        if len(toks) >= len(COLUMNS) - 1:
            orphans.append({"page_pdf": page, "libelle": ln["desig"], "valeurs": toks})
            anomalies.append(f"p. {page} : rangée tarifaire sans code dans le document : « {ln['desig']} » ({' '.join(toks)})")
        else:
            partial[0] += 1
    for e in codes:
        if not e["valeurs"]:
            anomalies.append(f"p. {page} : code {e['code']} sans valeurs")


PATTERNS = {"cat": r"^\d$", "us": r"^(?!\d+(,\d+)?%?$).+$|^\d+u$", "dd": r"^\d+$", "rtl": r"%$", "ac": r"^(ex|\d+(,\d+)?%?)$",
            "tva": r"^(ex|\d+(,\d+)?%)$", "pc": r"%$", "ca": r"%$", "dfe": r"%$"}


def columns_of(words):
    toks = [w[4] for w in sorted(words, key=lambda w: w[0])]
    if len(toks) == len(COLUMNS):
        return dict(zip(COLUMNS, toks))
    out, k = {}, 0
    for col in COLUMNS:  # appariement glouton par type, dans l'ordre des colonnes
        if k < len(toks) and re.match(PATTERNS[col], toks[k]):
            out[col] = toks[k]
            k += 1
    return out


orphans = []
partial = [0]
pending_heads = []


def build():
    sections, chapters, positions, lines, anomalies = parse()
    # Hiérarchie des intitulés à tirets : on reparcourt les codes dans l'ordre du document
    stack = []
    current_pos = None
    pos_by_code = {p["position"].replace(".", ""): p for p in positions}
    out_lines = []
    carry = []
    for e in lines:
        p4 = e["code"][:4]
        if current_pos != p4:
            current_pos, stack = p4, []
        heads = carry + e.get("_heads", [])
        carry = []
        for h in heads:
            lvl, txt = dash_level(h["texte"])
            if lvl == 0:
                continue
            stack = [s for s in stack if s[0] < lvl] + [(lvl, txt)]
        lib = clean(" ".join(e["lib"]))
        lvl, txt = dash_level(lib)
        stack = [s for s in stack if s[0] < lvl] if lvl else []
        vals = e["valeurs"] or {}
        manque = [c for c in COLUMNS if c not in vals]
        if manque:
            anomalies.append(f"p. {e['page_pdf']} : {e['code']} sans valeur pour {', '.join(manque)}")
        pos = pos_by_code.get(p4)
        out_lines.append({
            "code": e["code"], "code_numerique": e["code"].replace(".", ""), "position": f"{p4[:2]}.{p4[2:]}",
            "chapitre": int(p4[:2]), "niveau": lvl, "libelle": txt,
            "intitules_parents": [s[1] for s in stack], "libelle_position": clean(" ".join(pos["lib"])) if pos else None,
            **vals, "page_pdf": e["page_pdf"],
        })
    # Position sans rangée d'intitulé : le PDF porte le libellé sur sa ligne tarifaire de niveau 0
    for p in positions:
        if not clean(" ".join(p["lib"])):
            mine = [l for l in out_lines if l["position"] == p["position"]]
            first = mine[0] if len(mine) == 1 else next((l for l in mine if l["niveau"] == 0), None)
            if first is not None:
                p["lib"] = [first["libelle"]]
                p["libelle_repris_de"] = first["code"]
    for l in out_lines:
        if not l["libelle_position"]:
            pos = next((p for p in positions if p["position"] == l["position"]), None)
            l["libelle_position"] = clean(" ".join(pos["lib"])) if pos else None
    return sections, chapters, positions, out_lines, anomalies


APP = "arrete-application-tec"
A517 = "arrete-517-2020-regimes"
COLONNES = {
    "cat": {"sigle": "Cat.", "libelle": "Catégorie TEC (0 à 4)", "sources": [f"{APP}, art. 6 et 8 (page 3)"]},
    "us": {"sigle": "Us", "libelle": "Unité", "sources": [],
           "note": "Sigle non défini dans les documents téléchargés : à vérifier."},
    "dd": {"sigle": "DD", "libelle": "Droit de douane", "sources": [f"{APP}, art. 7 à 9", f"{A517}, abréviations"]},
    "rtl": {"sigle": "RTL", "libelle": "Redevance pour le traitement des liquidations",
            "sources": [f"{APP}, art. 9", f"{A517}, abréviations (2 %)"]},
    "ac": {"sigle": "AC", "libelle": "Accises", "sources": [f"{APP}, art. 9"],
           "note": "Déduit de l'ordre de l'article 9 (DD, RTL, Accises, TVA, PC, CA), identique à celui des colonnes : à vérifier."},
    "tva": {"sigle": "TVA", "libelle": "Taxe sur la valeur ajoutée", "sources": [f"{APP}, art. 9"]},
    "pc": {"sigle": "PC", "libelle": "Prélèvement communautaire", "sources": [f"{APP}, art. 9", f"{A517}, abréviations (0,50 %)"]},
    "ca": {"sigle": "CA", "libelle": "Centime additionnel", "sources": [f"{APP}, art. 9", f"{A517}, abréviations (0,25 %)"]},
    "dfe": {"sigle": "DFE", "libelle": "Droit fiscal à l'exportation", "sources": [f"{A517}, abréviations"],
            "note": "Colonne « SORTIE » ; le renvoi « ** » de l'en-tête n'est pas expliqué dans le document."},
}


def to_decimal_str(v):
    """« 2% » → « 2 », « 0,50% » → « 0.50 », « ex » → None (exonéré), nombre de DD → tel quel."""
    if v is None:
        return None
    v = v.strip()
    if v.lower() == "ex":
        return "ex"
    m = re.fullmatch(r"(\d+(?:,\d+)?)%?", v)
    return m.group(1).replace(",", ".") if m else v


def main():
    sections, chapters, positions, lines, anomalies = build()
    # Contrôles
    checks = collections.OrderedDict()
    codes = [l["code"] for l in lines]
    dup = [c for c, n in collections.Counter(codes).items() if n > 1]
    checks["lignes tarifaires"] = len(lines)
    checks["codes en double"] = len(dup)
    checks["ordre croissant des codes"] = all(a < b for a, b in zip(codes, codes[1:]))
    checks["chapitres"] = len(chapters)
    checks["sections"] = len(sections)
    checks["positions (XX.XX)"] = len(positions)
    cat_dd = {"0": "0", "1": "5", "2": "10", "3": "20", "4": "35"}
    bad_cat = [l["code"] for l in lines if l.get("cat") in cat_dd and l.get("dd") != cat_dd[l["cat"]]]
    checks["catégorie et DD cohérents (0→0, 1→5, 2→10, 3→20, 4→35)"] = f"{len(lines) - len(bad_cat)} / {len(lines)}"
    distrib = {c: dict(collections.Counter(l.get(c) for l in lines).most_common()) for c in COLUMNS}
    missing_lib = [l["code"] for l in lines if not l["libelle"]]
    chap_mismatch = [l["code"] for l in lines if l["chapitre"] not in {c["numero"] for c in chapters}]
    checks["lignes sans libellé"] = len(missing_lib)
    pos_lib = [clean(" ".join(p["lib"])) for p in positions]
    checks["positions sans intitulé"] = sum(1 for x in pos_lib if not x)
    checks["positions dont l'intitulé commence par une minuscule (coupé ?)"] = sum(1 for x in pos_lib if x and x[0].islower())
    checks["positions dont l'intitulé est repris de leur ligne unique"] = sum(1 for p in positions if p.get("libelle_repris_de"))
    parents = {p.rstrip(" :").strip() for l in lines for p in l["intitules_parents"]}
    for o in orphans:
        lib = dash_level(o["libelle"])[1].rstrip(" :").strip()
        o["nature"] = "intitulé de sous-positions portant des valeurs (ignorées)" if lib and lib in parents \
            else "rangée tarifaire sans code (à vérifier)"
    checks["rangées avec valeurs mais sans code (signalées, non importées)"] = len(orphans)
    checks["dont intitulés dont les sous-positions ont un code"] = sum(o["nature"].startswith("intitulé") for o in orphans)
    # Contrôle des libellés : chaque mot du libellé doit figurer sur la page d'origine
    doc = pymupdf.open(PDF)
    page_words = {}
    bad_lib = []
    for l in lines:
        pw = page_words.setdefault(l["page_pdf"], {clean(w[4]) for w in doc[l["page_pdf"] - 1].get_text("words")}
                                   | {clean(w[4]) for w in doc[l["page_pdf"] - 2].get_text("words")})
        missing = [t for t in l["libelle"].split() if t not in pw]
        if missing:
            bad_lib.append((l["code"], missing[:3]))
    checks["libellés dont tous les mots figurent sur la page source"] = f"{len(lines) - len(bad_lib)} / {len(lines)}"
    checks["fragments de valeurs sur des intitulés (ignorés)"] = partial[0]
    checks["lignes hors des chapitres trouvés"] = len(chap_mismatch)
    for l in lines:
        l["imprime"] = {c: l[c] for c in COLUMNS if c in l}  # valeurs telles qu'imprimées (« 2% », « ex », « 334 »)
        for c in ["dd", "rtl", "ac", "tva", "pc", "ca", "dfe"]:
            if c in l:
                l[c] = to_decimal_str(l[c])
    sha = hashlib.sha256(PDF.read_bytes()).hexdigest()
    data = {"document": "tec-sh2022-guinee", "source": str(PDF.relative_to(ROOT)), "sha256": sha,
            "statut": "a_verifier",
            "colonnes": COLONNES,
            "avertissement": "Extraction automatique du PDF publié par la DGD. Les taux sont à confirmer contre les "
                             "textes en vigueur (LFI 2026, notes circulaires).",
            "sections": sections, "chapitres": chapters,
            "positions": [{"position": p["position"], "chapitre": p["chapitre"], "libelle": clean(" ".join(p["lib"])),
                           "page_pdf": p["page_pdf"], **({"libelle_repris_de": p["libelle_repris_de"]}
                                                         if p.get("libelle_repris_de") else {})} for p in positions],
            "positions_supprimees": deleted, "rangees_sans_code": orphans, "lignes": lines, "controles": checks, "anomalies": anomalies}
    OUT.write_text(json.dumps(data, ensure_ascii=False, indent=0))
    rep = ["# Rapport d'extraction du TEC SH 2022 (version Guinée)", "",
           f"Source : `{data['source']}` (SHA-256 `{sha}`), {pymupdf.open(PDF).page_count} pages.", "",
           "## Contrôles", ""] + [f"- {k} : **{v}**" for k, v in checks.items()] + [
        "", "## Répartition des valeurs par colonne", ""] + [
        f"- {c} : " + ", ".join(f"{k} ({n})" for k, n in d.items()) for c, d in distrib.items()] + [
        "", f"## Anomalies ({len(anomalies)})", ""] + [f"- {a}" for a in anomalies[:200]] + (
        [f"- … {len(anomalies) - 200} de plus"] if len(anomalies) > 200 else []) + [
        "", f"Catégorie et DD incohérents : {', '.join(bad_cat[:50]) or 'aucun'}",
        f"Codes en double : {', '.join(dup) or 'aucun'}",
        f"Lignes sans libellé : {', '.join(missing_lib[:50]) or 'aucune'}",
        f"Libellés avec mots introuvables sur la page : {bad_lib[:30]}",
        "", "## Rangées avec valeurs mais sans code", ""] + [
        f"- p. {o['page_pdf']} : « {o['libelle']} » ({' '.join(o['valeurs'])}) : {o['nature']}" for o in orphans]
    REPORT.write_text("\n".join(rep) + "\n")
    print("\n".join(f"{k}: {v}" for k, v in checks.items()))
    print(f"anomalies: {len(anomalies)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
