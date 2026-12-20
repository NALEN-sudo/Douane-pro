"""Assemble the app.

Outputs
  dist/preview/index.html   single self-contained file (fonts, data, icons inline)
  dist/www/                 installable web app (PWA) used by Capacitor for Android / iOS
"""
import json, base64, unicodedata, pathlib, shutil, subprocess, hashlib, datetime

ROOT = pathlib.Path(__file__).resolve().parent
WORK = ROOT  # les données sont dans outils/data
DIST = ROOT / "dist"
VERSION = "1.0.0"

import re
def frtypo(s):
    s = unicodedata.normalize("NFC", s)
    s = re.sub(r" +([:;!?»%])", "\u00a0\\1", s)
    s = re.sub(r"« +", "«\u00a0", s)
    s = re.sub(r"(\d) (GNF|km|ans|mois|jours)\b", "\\1\u00a0\\2", s)
    return s
def nfc(o):
    if isinstance(o, str):
        return frtypo(o)
    if isinstance(o, list):
        return [nfc(x) for x in o]
    if isinstance(o, dict):
        return {k: nfc(v) for k, v in o.items()}
    return o

code_tree = nfc(json.load(open(WORK / "data/code.json")))
statut = nfc(json.load(open(WORK / "data/statut.json")))

def count(tree, lvl):
    n = 0
    for c in tree:
        if c["k"] == "h":
            n += (c["l"] == lvl) + count(c["children"], lvl)
    return n

def count_a(tree):
    return sum(1 if c["k"] == "a" else count_a(c["children"]) for c in tree)

docs = [
    dict(id="code", title="Code des Douanes", short="Code des Douanes",
         ref="Loi L/2015/007/1 du 25 mai 2015 portant Code des Douanes de la République de Guinée",
         stats=f"{count(code_tree,1)} titres, {count(code_tree,2)} chapitres, {count_a(code_tree)} articles",
         tree=code_tree),
    dict(id="statut", title="Statut particulier du personnel de l’Administration des Douanes", short="Statut du personnel",
         ref="Loi ordinaire N° L/2019/0057/AN, adoptée à Conakry le 30 décembre 2019",
         stats=f"{len(statut['tree'])} chapitres, {count_a(statut['tree'])} articles",
         preamble=statut["preamble"], tree=statut["tree"]),
]
data_js = json.dumps(docs, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")

FP = ROOT / "node_modules/@fontsource"  # npm install (voir package.json)
fonts = [
    ("Literata", 400, "normal", FP / "literata/files/literata-latin-400-normal.woff2"),
    ("Literata", 400, "italic", FP / "literata/files/literata-latin-400-italic.woff2"),
    ("Literata", 500, "normal", FP / "literata/files/literata-latin-500-normal.woff2"),
    ("Literata", 600, "normal", FP / "literata/files/literata-latin-600-normal.woff2"),
    ("Barlow", 500, "normal", FP / "barlow/files/barlow-latin-500-normal.woff2"),
    ("Barlow", 600, "normal", FP / "barlow/files/barlow-latin-600-normal.woff2"),
    ("Barlow Condensed", 600, "normal", FP / "barlow-condensed/files/barlow-condensed-latin-600-normal.woff2"),
    ("Barlow Condensed", 700, "normal", FP / "barlow-condensed/files/barlow-condensed-latin-700-normal.woff2"),
]
font_css = "".join(
    f"@font-face{{font-family:'{fam}';font-style:{st};font-weight:{w};font-display:swap;src:url(data:font/woff2;base64,{base64.b64encode(p.read_bytes()).decode()}) format('woff2')}}\n"
    for fam, w, st, p in fonts)
# Barlow 400 is not bundled: body UI uses 500 as regular weight
font_css += "body{font-weight:500}\n"

icon_svg = (ROOT / "icon.svg").read_text()
brand = icon_svg.replace('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">',
                         '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" role="img"><title>Douanes Guinée</title>')
brand = brand.replace('<rect width="1024" height="1024" fill="#0F4D3A"/>', '<rect width="1024" height="1024" rx="220" fill="#0F4D3A"/>')

tpl = (ROOT / "template.html").read_text()
base = (tpl.replace("__VERSION__", VERSION)
           .replace("__BRAND_SVG__", brand))

# ---------------------------------------------------------------- icons
icons = DIST / "www/icons"
if (DIST).exists():
    shutil.rmtree(DIST)
icons.mkdir(parents=True)
def png(size, out, svg=ROOT / "icon.svg"):
    subprocess.run(["rsvg-convert", "-w", str(size), "-h", str(size), str(svg), "-o", str(out)], check=True)
for s in (48, 72, 96, 144, 192, 512):
    png(s, icons / f"icon-{s}.png")
png(512, icons / "maskable-512.png")
png(180, icons / "apple-touch-icon.png")
png(1024, ROOT / "icon-1024.png")
(icons / "icon.svg").write_text(icon_svg)
fav_b64 = base64.b64encode(subprocess.run(["rsvg-convert", "-w", "64", "-h", "64", str(ROOT / "icon.svg")], capture_output=True, check=True).stdout).decode()

# ---------------------------------------------------------------- preview (single file)
SEARCH = ('<meta name="claude:search" content="Application de consultation du Code des Douanes de la République de Guinée '
          '(loi de 2015, 467 articles) et du Statut particulier du personnel des Douanes (loi de 2019, 63 articles). '
          'On y parcourt le sommaire, ouvre un article par son numéro, cherche un mot et garde favoris et notes. '
          'Interface verte et sobre, texte de loi en serif, numéros d’article en cachet rouge.">')
boot_fetch = ('fetch("data.json").then(r => r.json()).then(boot).catch(() => { document.getElementById("view").innerHTML = '
              '"<p style=\'padding:24px\'>Les textes n’ont pas pu être chargés. Rechargez la page.</p>"; });')
preview = (base.replace("<!--__PWA_LINKS__-->", f'<link rel="icon" type="image/png" href="data:image/png;base64,{fav_b64}">')
               .replace("<!--__SEARCHMETA__-->", SEARCH)
               .replace("<!--__FONTLINK__-->", '<link rel="stylesheet" href="fonts.css">\n')
               .replace("/*__FONTS__*/", "").replace("/*__SW__*/", "").replace("/*__BOOT__*/", boot_fetch))
(DIST / "preview").mkdir(parents=True)
(DIST / "preview/index.html").write_text(preview)
(DIST / "preview/data.json").write_text(json.dumps(docs, ensure_ascii=False, separators=(",", ":")))
(DIST / "preview/fonts.css").write_text(font_css)

# ---------------------------------------------------------------- www (PWA + Capacitor)
links = ('<link rel="manifest" href="manifest.webmanifest">\n'
         '<link rel="icon" type="image/svg+xml" href="icons/icon.svg">\n'
         '<link rel="icon" type="image/png" sizes="192x192" href="icons/icon-192.png">\n'
         '<link rel="apple-touch-icon" href="icons/apple-touch-icon.png">')
sw_reg = ('if ("serviceWorker" in navigator && /^https?:$/.test(location.protocol) && window.isSecureContext) {\n'
          '    window.addEventListener("load", () => { navigator.serviceWorker.register("sw.js").catch(() => {}); });\n  }')
www = (base.replace("<!--__PWA_LINKS__-->", links).replace("<!--__SEARCHMETA__-->", "").replace("<!--__FONTLINK__-->", "")
           .replace("/*__FONTS__*/", font_css).replace("/*__SW__*/", sw_reg).replace("/*__BOOT__*/", "boot(" + data_js + ");"))
(DIST / "www/index.html").write_text(www)

manifest = {
    "name": "Douanes Guinée — Code et Statut",
    "short_name": "Douanes GN",
    "description": "Code des Douanes de la République de Guinée et Statut particulier du personnel des Douanes, consultables hors ligne.",
    "lang": "fr",
    "id": "./",
    "start_url": "./#/",
    "scope": "./",
    "display": "standalone",
    "orientation": "any",
    "background_color": "#F2F4EF",
    "theme_color": "#0F4D3A",
    "categories": ["books", "reference", "productivity"],
    "icons": [
        {"src": f"icons/icon-{s}.png", "sizes": f"{s}x{s}", "type": "image/png", "purpose": "any"} for s in (48, 72, 96, 144, 192, 512)
    ] + [
        {"src": "icons/maskable-512.png", "sizes": "512x512", "type": "image/png", "purpose": "maskable"},
        {"src": "icons/icon.svg", "sizes": "any", "type": "image/svg+xml", "purpose": "any"},
    ],
}
(DIST / "www/manifest.webmanifest").write_text(json.dumps(manifest, ensure_ascii=False, indent=2))

files = ["./", "index.html", "manifest.webmanifest", "icons/icon.svg", "icons/icon-192.png", "icons/icon-512.png",
         "icons/maskable-512.png", "icons/apple-touch-icon.png"]
h = hashlib.sha1(www.encode()).hexdigest()[:10]
sw = f"""/* Service worker : met l'application en cache pour un fonctionnement hors ligne */
const CACHE = "douanes-gn-{VERSION}-{h}";
const FILES = {json.dumps(files)};
self.addEventListener("install", e => {{
  e.waitUntil(caches.open(CACHE).then(c => c.addAll(FILES)).then(() => self.skipWaiting()));
}});
self.addEventListener("activate", e => {{
  e.waitUntil(caches.keys().then(keys => Promise.all(keys.filter(k => k !== CACHE).map(k => caches.delete(k)))).then(() => self.clients.claim()));
}});
self.addEventListener("fetch", e => {{
  if (e.request.method !== "GET") return;
  e.respondWith(
    caches.match(e.request, {{ ignoreSearch: true }}).then(hit => hit || fetch(e.request).then(res => {{
      if (res.ok && new URL(e.request.url).origin === location.origin) {{
        const copy = res.clone(); caches.open(CACHE).then(c => c.put(e.request, copy));
      }}
      return res;
    }}).catch(() => caches.match("index.html")))
  );
}});
"""
(DIST / "www/sw.js").write_text(sw)
print("preview:", round(len(preview.encode()) / 1024), "KB | www/index.html:", round(len(www.encode()) / 1024), "KB")
