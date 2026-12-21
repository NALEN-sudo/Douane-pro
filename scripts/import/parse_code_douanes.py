"""Extraction du Code des douanes de Guinée (PDF numérique) en arbre JSON.

Chaque article porte ses pages d'origine : pdf = [première, dernière] page du fichier,
imp = mêmes pages selon la numérotation imprimée (page PDF + 3).

Parse the Guinean Customs Code PDF into a structured JSON tree.

Usage: python3 -I parse_code.py <code.pdf> <out.json>
"""
import sys, re, json, html, collections
import pymupdf as fitz

PDF, OUT = sys.argv[1], sys.argv[2]
doc = fitz.open(PDF)
BODY_LAST_PAGE = 189          # pages after this are the table of contents
RIGHT = 336.0                  # x where a justified line ends

# ---------------------------------------------------------------- line stream
lines = []  # dicts: page, x0, y0, x1, size, bold(first span), spans[(text,bold)]
for pn in range(2, BODY_LAST_PAGE):
    page = doc[pn]
    for b in page.get_text("dict")["blocks"]:
        for l in b.get("lines", []):
            spans = [(s["text"], "Bold" in s["font"], s["size"]) for s in l["spans"]]
            spans = [s for s in spans if s[0] != ""]
            txt = "".join(s[0] for s in spans).strip()
            if not txt:
                continue
            x0, y0, x1, y1 = l["bbox"]
            # page number (top or bottom, centred, digits only)
            if re.fullmatch(r"\d{1,3}", txt) and 150 < x0 < 210:
                continue
            first = next(s for s in spans if s[0].strip())
            lines.append(dict(page=pn, x0=x0, y0=y0, x1=x1, size=round(first[2], 1),
                              bold=first[1], spans=[(s[0], s[1]) for s in spans], text=txt))

# merge lines that PyMuPDF split horizontally (same baseline)
merged = []
for ln in lines:
    if merged and merged[-1]["page"] == ln["page"] and abs(merged[-1]["y0"] - ln["y0"]) < 2 and ln["x0"] >= merged[-1]["x1"] - 1:
        m = merged[-1]
        m["spans"] += [(" ", False)] + ln["spans"] if not m["text"].endswith(" ") else ln["spans"]
        m["x1"] = ln["x1"]
        m["text"] = "".join(s[0] for s in m["spans"]).strip()
    else:
        merged.append(ln)
lines = merged

# ---------------------------------------------------------- vocabulary (dehyphenation)
vocab = collections.Counter()
hyph_vocab = collections.Counter()
for ln in lines:
    for w in re.findall(r"[\wÀ-ÿ’'-]+", ln["text"]):
        w2 = w.lower().strip("-’'")
        if "-" in w2:
            hyph_vocab[w2] += 1
        vocab[w2] += 1

def join_hyphen(left_word, right_word):
    """Decide how to glue 'left-' + 'right'."""
    a, b = left_word.lower(), right_word.lower()
    joined, hyph = a + b, a + "-" + b
    if hyph_vocab.get(hyph) and not vocab.get(joined):
        return "-"
    if right_word[:1].isupper() and not (left_word.isupper() and right_word.isupper()):
        return "-"
    if b[:1] and not b[0].isalpha():
        return "-"
    return ""

# ------------------------------------------------------------------- headings
HEAD_RE = re.compile(r"^(CHAPITRE|Section|SECTION|Sous-section|Paragraphe|[A-E]\.)\s")
ART_RE = re.compile(r"^Article\s+(\d+)\s*(er|ER)?\s*(bis|ter|quater)?\s*(\d)?\s*[:;.\-–]\s*")

def level_of(ln):
    t = ln["text"]
    if ln["size"] >= 13.5 and ln["bold"] and t.startswith("TITRE"):
        return 1
    if ln["size"] >= 11.8 and ln["bold"] and t.startswith("CHAPITRE"):
        return 2
    if ln["bold"] and ln["size"] >= 10.8 and abs(ln["x0"] - 45) < 3:
        if t.startswith(("Section", "SECTION", "SOUS-CHAPITRE")):
            return 3
        if t.startswith("Sous-section"):
            return 4
        if t.startswith("Paragraphe"):
            return 5
        if re.match(r"^[A-E]\.\s", t):
            # must be a fully-bold short line (heading) not a list item in text
            if all(s[1] or not s[0].strip() for s in ln["spans"]):
                return 6
    return 0

def all_bold(ln):
    return all(s[1] or not s[0].strip() for s in ln["spans"])

# ------------------------------------------------------------------- build
nodes = []        # flat ordered list (headings + articles)
cur_article = None
cur_para = None   # list of [text, bold]
para_meta = None

def esc(s):
    return html.escape(s, quote=False)

def finish_para():
    global cur_para
    if cur_article is not None and cur_para:
        # collapse into html with <b>
        out, buf, bold = [], "", None
        for t, b in cur_para:
            if bold is None:
                bold = b
            if b != bold:
                out.append((buf, bold)); buf, bold = "", b
            buf += t
        out.append((buf, bold))
        h = "".join(("<b>%s</b>" % esc(t) if b and t.strip() else esc(t)) for t, b in out)
        h = re.sub(r"\s+", " ", h).strip()
        h = h.replace("</b> <b>", " ").replace("</b><b>", "")
        if h:
            cur_article["p"].append([para_meta, h])
    cur_para = None

def add_text(spans, prev_line_text):
    """Append spans to current paragraph handling hyphenation at line joins."""
    global cur_para
    if cur_para is None:
        cur_para = []
    if cur_para:
        last_t, last_b = cur_para[-1]
        stripped = last_t.rstrip()
        first_text = spans[0][0].lstrip() if spans else ""
        m1 = re.search(r"([\wÀ-ÿ]+)-$", stripped)
        m2 = re.match(r"([\wÀ-ÿ]+)", first_text)
        if m1 and m2:
            glue = join_hyphen(m1.group(1), m2.group(1))
            cur_para[-1] = (stripped[:-1] + glue, last_b)
            spans = [(spans[0][0].lstrip(), spans[0][1])] + spans[1:]
        else:
            cur_para[-1] = (stripped + " ", last_b)
            spans = [(spans[0][0].lstrip(), spans[0][1])] + spans[1:]
    cur_para.extend(spans)

i = 0
pending_head = None
prev = None
while i < len(lines):
    ln = lines[i]
    lvl = level_of(ln)
    if lvl:
        finish_para()
        cur_article = None
        text = ln["text"]
        j = i + 1
        if lvl == 1:
            # number line followed by title lines (size 14, centred)
            title_parts = []
            while j < len(lines) and lines[j]["size"] >= 13.5 and lines[j]["bold"] and not lines[j]["text"].startswith("TITRE") and lines[j]["page"] == ln["page"]:
                title_parts.append(lines[j]["text"]); j += 1
            nodes.append(dict(k="h", l=1, n=text.strip(), t=" ".join(title_parts).strip()))
        else:
            parts = [text]
            # continuation lines of a wrapped heading
            while j < len(lines):
                nx = lines[j]
                if level_of(nx) or ART_RE.match(nx["text"]) or not all_bold(nx):
                    break
                if nx["size"] != ln["size"]:
                    break
                parts.append(nx["text"]); j += 1
            full = ""
            for p in parts:
                if full.endswith("-") and re.match(r"[a-zà-ÿA-ZÀ-Þ]", p):
                    m1 = re.search(r"([\wÀ-ÿ]+)-$", full); m2 = re.match(r"([\wÀ-ÿ]+)", p)
                    full = full[:-1] + (join_hyphen(m1.group(1), m2.group(1)) if m1 and m2 else "-") + p
                elif full.endswith("-"):
                    full = full + p
                else:
                    full = (full + " " + p).strip()
            full = re.sub(r"\s+", " ", full).strip()
            m = re.match(r"^((?:CHAPITRE|Section|SECTION|SOUS-CHAPITRE|Sous-section|Paragraphe)\s+[\wÉ]+|[A-E])\s*[.:\-–]\s*(.*)$", full)
            if m:
                nodes.append(dict(k="h", l=lvl, n=m.group(1).strip(), t=m.group(2).strip()))
            else:
                nodes.append(dict(k="h", l=lvl, n=full, t=""))
        i = j
        prev = None
        continue

    m = ART_RE.match(ln["text"])
    if m and ln["bold"] and abs(ln["x0"] - 45) < 3:
        finish_para()
        num = m.group(1)
        label = "Article " + num + ("er" if m.group(2) else "") + ((" " + m.group(3)) if m.group(3) else "")
        cur_article = dict(k="a", n=num + ((" " + m.group(3)) if m.group(3) else ""), lab=label, p=[],
                           pdf=[ln["page"] + 1, ln["page"] + 1], imp=[ln["page"] + 4, ln["page"] + 4])
        nodes.append(cur_article)
        # strip the label from spans
        consumed = len(m.group(0))
        rest, count = [], 0
        for t, b in ln["spans"]:
            lead = len(t) - len(t.lstrip()) if count == 0 else 0
            if count >= consumed:
                rest.append((t, b)); continue
            # account for leading whitespace in the joined text (text is stripped)
            tt = t.lstrip() if count == 0 else t
            if count + len(tt) <= consumed:
                count += len(tt); continue
            cut = consumed - count
            rest.append((tt[cut:], b)); count = consumed
        para_meta = 0
        cur_para = None
        if m.group(4):
            rest = [(m.group(4) + ". ", True)] + rest
        if rest and "".join(r[0] for r in rest).strip():
            add_text(rest, None)
        prev = ln
        i += 1
        continue

    if cur_article is None:
        # text outside any article (e.g. preamble) - attach as note to last heading
        if nodes and nodes[-1]["k"] == "h":
            nodes[-1].setdefault("note", []).append(ln["text"])
        i += 1
        prev = ln
        continue

    # paragraph segmentation
    new_para = False
    indent = 1 if ln["x0"] > 52 else 0
    if prev is None:
        new_para = cur_para is None
    else:
        same_page = prev["page"] == ln["page"]
        gap = ln["y0"] - prev["y0"]
        starts_marker = bool(re.match(r"^([a-z]\)|\d+[°.)]\s?|[ivx]+\)|[–\-•»*]\s|\(\d+\))", ln["text"]))
        prev_short = prev["x1"] < RIGHT - 25
        prev_ends = bool(re.search(r"[.;:!?»)]\s*$", prev["text"]))
        if same_page and gap > 16.5:
            new_para = True
        elif starts_marker and (prev_ends or prev_short):
            new_para = True
        elif not same_page and prev_short and prev_ends:
            new_para = True
        elif indent != (1 if prev["x0"] > 52 else 0) and prev_ends:
            new_para = True
    if new_para:
        finish_para()
        para_meta = indent
    add_text(ln["spans"], prev["text"] if prev else None)
    cur_article["pdf"][1] = ln["page"] + 1          # dernière page PDF couverte par l'article
    cur_article["imp"][1] = ln["page"] + 4          # page imprimée = page PDF + 3
    prev = ln
    i += 1
finish_para()

# ------------------------------------------------------------- build the tree
root = dict(children=[])
stack = [(0, root)]
counter = 0
for nd in nodes:
    if nd["k"] == "h":
        counter += 1
        node = dict(id="h%d" % counter, k="h", l=nd["l"], n=nd["n"], t=nd["t"], children=[])
        while stack and stack[-1][0] >= nd["l"]:
            stack.pop()
        stack[-1][1]["children"].append(node)
        stack.append((nd["l"], node))
    else:
        stack[-1][1]["children"].append(dict(id="a" + nd["n"].replace(" ", ""), k="a", n=nd["n"], lab=nd["lab"], p=nd["p"],
                                                 pdf=nd["pdf"], imp=nd["imp"]))

arts = [n for n in nodes if n["k"] == "a"]
nums = [int(re.match(r"\d+", a["n"]).group()) for a in arts]
missing = sorted(set(range(1, max(nums) + 1)) - set(nums))
dups = [k for k, v in collections.Counter(a["n"] for a in arts).items() if v > 1]
heads = collections.Counter(n["l"] for n in nodes if n["k"] == "h")
print("articles:", len(arts), "max:", max(nums), "missing:", missing, "dups:", dups)
print("headings by level:", dict(heads))
json.dump(root["children"], open(OUT, "w"), ensure_ascii=False, indent=0)
