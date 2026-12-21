"""Prépare la bibliothèque documentaire (data/extracted/bibliotheque.json) et le dictionnaire tiré
de l'article 1er du Code des douanes (data/extracted/glossaire_code_douanes.json).

Bibliothèque : une fiche par source téléchargée (catalogue + registre + texte par page).
- Les dates ne sont renseignées que lorsqu'elles figurent dans l'intitulé officiel du document.
- Les publications de l'OMD (« tous droits de reproduction réservés ») sont référencées sans leur texte.
- Tout texte issu de l'OCR garde le statut « À vérifier ».

Usage : python3 -I scripts/import/preparer_bibliotheque.py
"""
import html
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
CATALOGUE = ROOT / "documents/sources/sources_officielles.json"
REGISTRE = ROOT / "documents/sources/registre.json"
TEXTES = ROOT / "data/raw/texte"
OUT = ROOT / "data/extracted/bibliotheque.json"
OUT_GLOSSAIRE = ROOT / "data/extracted/glossaire_code_douanes.json"

# Publications de l'Organisation mondiale des douanes : droits réservés, référence seulement
OMD = {"glossaire-douanier", "manuel-transit", "controle-a-posteriori", "mainlevee"}
OMC = {"regles-origine-omc", "accord-evaluation-omc"}

# Nature, référence et date, uniquement quand l'intitulé du document les donne
META = {
    "tec-sh2022-guinee": ("tarif", "TEC CEDEAO, version SH 2022 (Guinée)", None),
    "nc-000001-2024-tec": ("note_circulaire", "Note circulaire N°000001/MB/DGD/SC/DU du 3 janvier 2024", "2024-01-03"),
    "arrete-application-tec": ("arrete", "Arrêté portant entrée en vigueur du TEC de la CEDEAO en Guinée", None),
    "lfi-2026": ("loi", "Loi L/2026/010/CNT du 31 mars 2026 portant loi de finances initiale pour 2026", "2026-03-31"),
    "code-douanes-consolide-2017": ("code", "Loi L/2015/007/AN du 25 mai 2015, modifiée par la loi de finances 2017 (consolidation)", None),
    "code-douanes-dgd": ("code", "Code des douanes de Guinée (copie publiée par la DGD)", None),
    "arrete-517-2020-regimes": ("arrete", "Arrêté A/2020/517/MB/CAB/SGG portant codification des régimes", None),
    "regime-admission-temporaire": ("texte_reglementaire", "Admission temporaire", None),
    "entrepot-industriel": ("texte_reglementaire", "Entrepôt industriel", None),
    "entrepots-stockage": ("texte_reglementaire", "Entrepôts de stockage", None),
    "exonerations-exceptionnelles": ("texte_reglementaire", "Exonérations exceptionnelles", None),
    "formulaires-actes-exo": ("formulaire", "Formulaires des actes d'exonération", None),
    "decret-205-intrants": ("decret", "Décret D/97/205 (intrants agricoles, de pêche et d'élevage)", None),
    "decret-039-ong": ("decret", "Décret relatif au régime des ONG", None),
    "glossaire-douanier": ("publication_omd", "OMD, Glossaire des termes douaniers internationaux (2018)", None),
    "procedure-dedouanement": ("procedure", "Procédure de dédouanement", None),
    "dedouanement-bureaux-informatises": ("procedure", "Dédouanement dans les bureaux informatisés", None),
    "nc-000005-2024-exportation": ("note_circulaire", "Note circulaire N°000005/MB/DGD/SC/DU du 22 janvier 2024", "2024-01-22"),
    "manuel-transit": ("publication_omd", "OMD, Manuel sur le transit", None),
    "mainlevee": ("publication_omd", "OMD, document sur la mainlevée (2019)", None),
    "controle-a-posteriori": ("publication_omd", "OMD, Directives aux fins du contrôle a posteriori (2012, mise à jour 2018)", None),
    "dde-ddi": ("procedure", "Déclarations descriptives d'importation et d'exportation (DDI/DDE)", None),
    "transaction": ("texte_reglementaire", "Transaction en matière douanière", None),
    "bareme-transactionnel": ("instruction", "Barème transactionnel (instruction de la Direction nationale des douanes)", None),
    "saisie-inconnus-minuties": ("texte_reglementaire", "Saisies sur inconnus et minuties", None),
    "repartition-amendes-confiscations": ("texte_reglementaire", "Répartition du produit des amendes et confiscations", None),
    "commission-recours": ("texte_reglementaire", "Commission de recours en matière de douane", None),
    "arrete-interdiction-denrees-2024": ("arrete", "Arrêté portant interdiction temporaire de certaines denrées alimentaires", None),
    "marchandises-controle-circulation": ("texte_reglementaire", "Marchandises à contrôler à la circulation", None),
    "oeuvres-litteraires-artistiques": ("texte_reglementaire", "Protection des œuvres littéraires et artistiques", None),
    "attributions-organisation-dgd": ("organisation", "Attributions et organisation de la DGD", None),
    "organisation-generale": ("organisation", "Organisation générale", None),
    "regles-origine-omc": ("accord_international", "OMC, Accord sur les règles d'origine", None),
    "accord-evaluation-omc": ("accord_international", "OMC, Accord sur la mise en œuvre de l'article VII du GATT de 1994", None),
    "code-douanes-cedeao": ("reglement_communautaire", "Code des douanes de la CEDEAO", None),
    "profession-commissionnaire": ("texte_reglementaire", "Profession de commissionnaire en douane", None),
    "besc": ("texte_reglementaire", "Bordereau électronique de suivi des cargaisons (BESC)", None),
    "rpa-institution": ("texte_reglementaire", "Institution de la redevance pour prestation administrative (RPA)", None),
    "nc-redevance-informatique-2024": ("note_circulaire", "Note circulaire portant augmentation de la redevance informatique par déclaration", None),
    "lfi-2020": ("loi", "Loi de finances initiale 2020", None),
    "arrete-application-lfi-2020": ("arrete", "Arrêté d'application de la LFI 2020", None),
}


def bibliotheque():
    cat = {d["id"]: d for d in json.loads(CATALOGUE.read_text())["documents"]}
    reg = json.loads(REGISTRE.read_text())
    out = []
    for key, d in cat.items():
        if key not in reg:
            continue
        r = reg[key]
        doc_type, reference, date = META[key]
        meta_path = TEXTES / key / "meta.json"
        pages = json.loads(meta_path.read_text())["pages"] if meta_path.exists() else []
        confs = [p["confiance"] for p in pages if p.get("confiance") is not None]
        if key in OMD:
            droits, note = "reference_seulement", ("Publication de l'Organisation mondiale des douanes : tous droits de "
                                                    "reproduction réservés. Référencée avec son lien, sans reproduction du texte.")
        elif key in OMC:
            droits, note = "texte_juridique_international", "Accord de l'OMC : conditions de reproduction à vérifier."
        else:
            droits, note = "texte_officiel", None
        ocr_pages = sum(p["methode"] == "ocr" for p in pages)
        out.append({
            "code": f"src-{key}", "source_id": key, "titre": d["titre"], "titre_court": d["titre"][:80],
            "type": doc_type, "reference": reference, "date_document": date, "categorie": d["categorie"],
            "modules": d["modules"], "source": d["source"], "url": d["url"], "fichier": r["fichier"],
            "sha256": r["sha256"], "taille": r["taille"], "telecharge_le": r["telecharge_le"],
            "droits": droits, "note_droits": note, "statut": "a_verifier",
            "pages": len(pages), "pages_ocr": ocr_pages,
            "confiance_ocr_moyenne": round(sum(confs) / len(confs), 1) if confs else None,
            "texte_inclus": droits != "reference_seulement",
            "dossier_texte": f"data/raw/texte/{key}" if droits != "reference_seulement" else None,
            "pages_detail": [{"page": p["page"], "methode": p["methode"], "confiance": p.get("confiance")} for p in pages],
        })
    return out


def glossaire():
    """Définitions de l'article 1er du Code des douanes 2015 (texte vérifié mot à mot en phase 0)."""
    tree = json.loads((ROOT / "data/extracted/code_douanes.json").read_text())

    def walk(nodes):
        for n in nodes:
            if n.get("k") == "a":
                yield n
            else:
                yield from walk(n.get("children", []))

    art1 = next(a for a in walk(tree) if a["n"] == "1")
    terms, cur = [], None
    for indent, h in art1["p"][1:]:
        m = re.match(r"^<b>(\d+)\.\s*(.+?)\s*:?\s*(?:</b>\s*:?|:\s*</b>)\s*(.*)$", h)
        if m and indent == 0:
            label = re.sub(r"<[^>]+>", "", m.group(2)).strip().rstrip(":").strip()
            first = re.sub(r"<[^>]+>", "", m.group(3)).strip()
            if re.match(r"^\d+\.\s", re.sub(r"<[^>]+>", "", h.split("</b>", 1)[0])) is None:
                pass
            cur = {"numero": int(m.group(1)), "terme": html.unescape(label), "definition": [html.unescape(first)] if first else []}
            terms.append(cur)
        elif cur is not None:
            cur["definition"].append(html.unescape(re.sub(r"<[^>]+>", "", h)).strip())
    for t in terms:
        # « Voyageur : 1. » : le numéro d'alinéa reste dans la définition
        if re.search(r"\s1\.$", t["terme"]):
            t["terme"] = t["terme"][:-2].strip().rstrip(":").strip()
            t["definition"][0] = "1. " + t["definition"][0]
        t["definition"] = "\n".join(x for x in t["definition"] if x)
    return {"source": "code-douanes-2015", "article": "1", "page_pdf": art1["pdf"], "page_imprimee": art1["imp"],
            "statut": "importe", "termes": terms}


def main() -> int:
    docs = bibliotheque()
    OUT.write_text(json.dumps({"documents": docs}, ensure_ascii=False, indent=1))
    g = glossaire()
    OUT_GLOSSAIRE.write_text(json.dumps(g, ensure_ascii=False, indent=1))
    print(f"{len(docs)} documents ; {sum(d['texte_inclus'] for d in docs)} avec texte ; {len(g['termes'])} termes")
    for t in g["termes"]:
        print(f"  {t['numero']:2d}. {t['terme']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
