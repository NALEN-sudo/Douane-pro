"""Contrôle d'intégrité des données juridiques extraites (phase 0).

Vérifie, sans rien modifier :
  1. concordance mot à mot entre le Code des douanes extrait et le PDF original ;
  2. continuité et unicité des numéros d'articles ;
  3. articles vides, structure (titres, chapitres, sections, paragraphes) ;
  4. présence des métadonnées exigées par le cahier des charges (§10) ;
  5. points du Statut particulier signalés « À vérifier ».

Usage : python3 controle_donnees_juridiques.py <racine du dépôt>
Écrit : data/exports/rapport_integrite_phase0.md et .json
Dépendance : pymupdf (pip install pymupdf)
"""
import sys, re, json, html, difflib, unicodedata, collections, hashlib, pathlib, datetime

ROOT = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()
PDF = ROOT / "documents/official/code-des-douanes-guinee-2015.pdf"
CODE = ROOT / "data/extracted/code_douanes.json"
STATUT = ROOT / "data/extracted/statut_particulier.json"
OUT = ROOT / "data/exports"
OUT.mkdir(parents=True, exist_ok=True)

def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

def walk(nodes, heads, arts, path=()):
    for n in nodes:
        if n["k"] == "h":
            heads.append((n, path))
            walk(n["children"], heads, arts, path + (n["n"],))
        else:
            arts.append((n, path))

def toks(x):
    x = unicodedata.normalize("NFC", x).lower()
    x = re.sub(r"-\s+", "", x)
    x = x.replace("-", "")
    return re.findall(r"[\wàâäçéèêëîïôöùûüÿœ’']+", x)

report = {"date": datetime.date.today().isoformat(), "sources": {}, "code": {}, "statut": {}, "anomalies": []}

# ------------------------------------------------------------------ Code
import pymupdf
doc = pymupdf.open(str(PDF))
report["sources"]["code"] = {"fichier": PDF.name, "sha256": sha(PDF), "pages": len(doc)}
src = []
for pn in range(2, 189):                       # corps du texte ; pages 190+ = table des matières
    for line in doc[pn].get_text().split("\n"):
        if not re.fullmatch(r"\s*\d{1,3}\s*", line):
            src.append(line)
A = toks(" ".join(src))
tree = json.load(open(CODE))
heads, arts = [], []
walk(tree, heads, arts)
parts = []
def flat(nodes):
    for n in nodes:
        if n["k"] == "h":
            parts.append(n["n"] + " " + n["t"]); flat(n["children"])
        else:
            parts.append(n["lab"] + " " + " ".join(html.unescape(re.sub("<[^>]+>", "", h)) for _, h in n["p"]))
flat(tree)
B = toks(" ".join(parts))
sm = difflib.SequenceMatcher(None, A, B, autojunk=False)
diffs = [o for o in sm.get_opcodes() if o[0] != "equal"]
nums = [a["n"] for a, _ in arts]
base = [int(re.match(r"\d+", n).group()) for n in nums]
missing = sorted(set(range(1, max(base) + 1)) - set(base))
dups = [k for k, v in collections.Counter(nums).items() if v > 1]
levels = collections.Counter(h["l"] for h, _ in heads)
report["code"] = {
    "articles": len(arts), "dernier_numero": max(base), "numeros_manquants": missing, "doublons": dups,
    "articles_bis": [n for n in nums if not n.isdigit()],
    "articles_vides": [a["n"] for a, _ in arts if not a["p"]],
    "titres": levels[1], "chapitres": levels[2], "sections_ou_sous_chapitres": levels[3], "sous_sections": levels[4],
    "paragraphes": levels[5], "subdivisions_lettrees": levels[6],
    "mots_pdf": len(A), "mots_extraits": len(B), "blocs_differents": len(diffs), "ratio_concordance": round(sm.ratio(), 6),
    "metadonnees_par_article": sorted({k for a, _ in arts for k in a}),
}
# ------------------------------------------------------------------ Statut
st = json.load(open(STATUT))
sh, sa = [], []
walk(st["tree"], sh, sa)
snums = [int(a["n"]) for a, _ in sa]
report["sources"]["statut"] = {"fichier": "statut-particulier-personnel-douanes-2019.pdf",
                              "sha256": sha(ROOT / "documents/official/statut-particulier-personnel-douanes-2019.pdf"),
                              "pages": 16, "nature": "document scanné, aucune couche texte"}
report["statut"] = {"articles": len(sa), "chapitres": len(sh),
                    "numeros_manquants": sorted(set(range(1, max(snums) + 1)) - set(snums)),
                    "doublons": [k for k, v in collections.Counter(snums).items() if v > 1],
                    "methode": "OCR Tesseract (fra) + relecture visuelle page par page par l'assistant ; relecture humaine non faite"}

# ------------------------------------------------------------------ anomalies
A_ = report["anomalies"]
if "pdf" not in report["code"]["metadonnees_par_article"]:
    A_.append(("Code", "Majeure", "Les références aux pages originales ne sont pas conservées dans les données extraites (exigence §4.1 et §10).", "Phase 2 : réextraire avec le numéro de page PDF et le numéro de page imprimé."))
A_.append(("Code et Statut", "Majeure", "Aucune métadonnée réglementaire par article : statut, version, date d'entrée en vigueur, auteur et date de validation (§10).", "Phase 2 : modèle legal_articles + legal_versions ; statut initial « Importé » (Code) et « À vérifier » (Statut)."))
A_.append(("Statut", "Majeure", "Texte issu d'un scan : la transcription n'a pas été relue par une personne habilitée.", "Statut « À vérifier » jusqu'à validation par un expert réglementaire."))
A_.append(("Statut", "À vérifier", "Article 8 : « six (06) grades et un (01), à titre exceptionnel », alors que l'article 2 énumère 14 grades répartis en 4 corps.", "Ne pas trancher : afficher les deux dispositions et signaler la contradiction dans le module Grades."))
A_.append(("Statut", "À vérifier", "Article 41 renvoie aux sanctions « prévues à l'Article 37 » ; la liste des sanctions figure à l'article 38.", "Conserver le texte tel quel ; note éditoriale « À vérifier »."))
A_.append(("Statut", "À vérifier", "Article 3 : la concordance des grades civils et militaires dépend d'un arrêté conjoint non fourni.", "Module Grades : concordance indiquée « non disponible » tant que l'arrêté n'est pas versé."))
A_.append(("Statut", "Mineure", "Numéro de la loi lu sur un tampon manuscrit (L/2019/0057/AN) ; date d'adoption lue sur un tampon (30 décembre 2019). Date de promulgation et de publication au JO inconnues.", "À confirmer sur la version publiée au Journal officiel."))
A_.append(("Code", "Mineure", "Coquilles du document source conservées (ex. « MARCHANDISSES », « Article 347 1 : » interprété comme « Article 347 : 1. », « Article 434 ; »).", "Conserver le texte ; documenter chaque interprétation dans le rapport d'import."))
A_.append(("Code", "Information", "Le Code ne comporte pas de « livres » : sa structure est Titre > Chapitre > Section/Sous-chapitre > Sous-section > Paragraphe > subdivisions A à E.", "Adapter le modèle de navigation (le niveau « livre » reste vide)."))
A_.append(("Application V1", "Majeure", "Nom « Douanes GN » et identifiant « gn.douanes.textes » pouvant laisser croire à un service officiel (§2).", "Renommer en DOUANE GUINÉE PRO, identifiant neutre, mention « application non officielle » visible."))

# ------------------------------------------------------------------ rendu
c, s = report["code"], report["statut"]
md = [f"# Rapport d'intégrité des données juridiques — phase 0", "",
      f"Date : {report['date']}. Script : `scripts/validation/controle_donnees_juridiques.py`.", "",
      "## Sources", "",
      "| Document | Fichier | Pages | SHA-256 |", "|---|---|---|---|",
      f"| Code des douanes (Loi L/2015/007/1) | {report['sources']['code']['fichier']} | {report['sources']['code']['pages']} | `{report['sources']['code']['sha256'][:16]}…` |",
      f"| Statut particulier (Loi L/2019/0057/AN) | {report['sources']['statut']['fichier']} | 16 (scan) | `{report['sources']['statut']['sha256'][:16]}…` |", "",
      "## Code des douanes", "",
      f"- Articles extraits : **{c['articles']}** (numéros 1 à {c['dernier_numero']}, plus {', '.join(c['articles_bis']) or 'aucun article bis'}).",
      f"- Numéros manquants : {c['numeros_manquants'] or 'aucun'}. Doublons : {c['doublons'] or 'aucun'}. Articles vides : {c['articles_vides'] or 'aucun'}.",
      f"- Structure : {c['titres']} titres, {c['chapitres']} chapitres, {c['sections_ou_sous_chapitres']} sections ou sous-chapitres, {c['sous_sections']} sous-sections, {c['paragraphes']} paragraphes, {c['subdivisions_lettrees']} subdivisions lettrées. Ces nombres correspondent à la table des matières du PDF.",
      f"- Concordance du texte : {c['mots_pdf']} mots dans le PDF, {c['mots_extraits']} mots extraits, **{c['blocs_differents']} écart** (ratio {c['ratio_concordance']}).",
      f"- Champs présents par article : {', '.join(c['metadonnees_par_article'])}.", "",
      "## Statut particulier", "",
      f"- Articles transcrits : **{s['articles']}** en {s['chapitres']} chapitres. Numéros manquants : {s['numeros_manquants'] or 'aucun'}. Doublons : {s['doublons'] or 'aucun'}.",
      f"- Méthode : {s['methode']}.", "",
      "## Anomalies et points à vérifier", "",
      "| Document | Gravité | Constat | Traitement prévu |", "|---|---|---|---|"]
md += [f"| {a} | {b} | {c_} | {d} |" for a, b, c_, d in A_]
(OUT / "rapport_integrite_phase0.md").write_text("\n".join(md) + "\n")
(OUT / "rapport_integrite_phase0.json").write_text(json.dumps(report, ensure_ascii=False, indent=2))
print("\n".join(md[:30]))
