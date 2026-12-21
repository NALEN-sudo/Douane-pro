"""Extrait les régimes douaniers, les codes additionnels et les droits et taxes dus par régime de
l'arrêté A/2020/517/MB/CAB/SGG portant codification des régimes douaniers, statistiques et fiscaux.

Source : data/raw/texte/arrete-517-2020-regimes/page-001.txt (conversion du fichier .doc publié par
la DGD, sans reconnaissance de caractères).
Sortie : data/extracted/fiscalite/arrete_517_2020.json

Règles :
- les textes sont repris tels qu'imprimés (champ « texte ») ; l'analyse en composantes (« composantes »)
  ne retient que ce que le texte écrit : sigle, taux et assiette quand ils sont imprimés ;
- « TTC » seul = droit commun (tous les droits et taxes du tarif) ; « Franchise » = aucun droit ni taxe ;
- tout autre libellé (convention particulière, paiement « adj », « sur la valeur ajoutée », « sauf ») est
  marqué « particulier » : le calculateur ne le traite pas et le signale ;
- les sigles et taux de l'article 2 (définitions) sont repris dans « sigles ».

Usage : python3 -I scripts/import/parse_arrete_517.py
"""
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[2]
SOURCE = ROOT / "data/raw/texte/arrete-517-2020-regimes/page-001.txt"
OUT = ROOT / "data/extracted/fiscalite/arrete_517_2020.json"

ESPACES = re.compile(r"[\s\u00a0]+")


def propre(s: str) -> str:
    return ESPACES.sub(" ", s).strip()


def lignes(texte: str) -> list[str]:
    return [propre(l) for l in texte.splitlines() if propre(l)]


def sigles(texte: str) -> list[dict]:
    """Article 2 : « • RTL : Redevance pour Traitement des Liquidations (2%) ; »."""
    out = []
    for m in re.finditer(r"•\s*([A-Z]{2,5})\s*:\s*([^;\n]+)", texte):
        libelle = propre(m.group(2))
        taux = re.search(r"\(([\d.,]+)\s*%\)", libelle)
        out.append({
            "sigle": m.group(1),
            "libelle": propre(re.sub(r"\([\d.,]+\s*%\)", "", libelle)),
            "taux_pourcent": taux.group(1).replace(",", ".") if taux else None,
            "texte": libelle,
        })
    return out


def annexe_codes(ls: list[str], motif: str) -> list[dict]:
    """Annexes A et B : groupes (« 1 », « EXPORTATION »), puis code, libellé, base juridique."""
    code_re = re.compile(motif)
    out, groupe, i = [], None, 0
    # le tableau commence après l'en-tête « Code / LIBELLE / Base Juridique »
    while i < len(ls) and ls[i].lower() not in ("base juridique",):
        i += 1
    i += 1
    while i < len(ls):
        l = ls[i]
        if re.fullmatch(r"\d", l) and i + 1 < len(ls) and not code_re.fullmatch(ls[i + 1]):
            groupe = ls[i + 1]
            i += 2
            continue
        if re.fullmatch(r"[A-C]\s*[-–]\s*.+", l):  # sous-groupes de l'annexe B (« A-CODE DES INVESTISSEMENTS »)
            groupe = re.sub(r"^[A-C]\s*[-–]\s*", "", l)
            i += 1
            continue
        m = code_re.fullmatch(l)
        if m:
            j = i + 1
            libelle = ls[j] if j < len(ls) else ""
            j += 1
            base = []
            while j < len(ls) and not code_re.fullmatch(ls[j]) and not re.fullmatch(r"\d", ls[j]) \
                    and not re.fullmatch(r"[A-C]\s*[-–]\s*.+", ls[j]) and not re.fullmatch(r"[-\d]+\s*[-–]\s*\d+|-+\d+", ls[j]):
                base.append(ls[j])
                j += 1
            out.append({"code": l, "libelle": libelle, "groupe": groupe, "base_juridique": " ; ".join(base) or None})
            i = j
            continue
        i += 1
    return out


# --- annexe C ---------------------------------------------------------------------------------------

PARTICULIER = re.compile(r"adj|ctss|convention|selon|sauf|valeur ajoutée|r[ée]gime fiscal|sppp|partielle|ou autres",
                         re.I)
COMPOSANTE = re.compile(
    r"^(?P<sigle>[A-Z]{2,5})\s*(?:[:(]?\s*(?P<taux>[\d.,]+)\s*(?P<unite>%|GNF\s*/\s*Tonne|fg\s*/\s*L)?"
    r"\s*(?P<assiette>FOB|CAF)?\s*\)?)?\s*(?P<reste>.*)$", re.I)


def composantes(texte: str) -> dict:
    t = propre(texte)
    if t.upper() == "TTC":
        return {"nature": "droit_commun", "composantes": []}
    if re.fullmatch(r"franchise( totale)?", t, re.I):
        return {"nature": "franchise", "composantes": []}
    if PARTICULIER.search(t):
        return {"nature": "particulier", "composantes": []}
    # la virgule sépare les décimales (« 0,25% ») ; elle ne sépare deux taxes que devant un sigle
    morceaux = [m.strip() for m in re.split(r"\+|,(?=\s*[A-Z])", t) if m.strip()]
    out = []
    for morceau in morceaux:
        m = COMPOSANTE.match(morceau)
        if not m or m.group("reste"):
            return {"nature": "particulier", "composantes": []}
        unite = (m.group("unite") or "").replace(" ", "").lower()
        taux = m.group("taux")
        c = {"sigle": m.group("sigle").upper()}
        if taux:
            valeur = taux.replace(" ", "")
            if unite == "gnf/tonne":
                c.update(montant=valeur.replace(".", ""), unite="GNF par tonne")
            elif unite == "fg/l":
                c.update(montant=valeur.replace(",", "."), unite="GNF par litre")
            else:
                c["taux_pourcent"] = valeur.replace(",", ".")
        if m.group("assiette"):
            c["assiette"] = m.group("assiette").upper()
        out.append(c)
    return {"nature": "liste", "composantes": out}


def annexe_c(ls: list[str]) -> list[dict]:
    out, i = [], 0
    debut = re.compile(r"\d{4}")
    code_add = re.compile(r"\d{3}")
    while i < len(ls) - 2:
        if debut.fullmatch(ls[i]) and code_add.fullmatch(ls[i + 1]):
            j, buf = i + 2, []
            while j < len(ls) and not (debut.fullmatch(ls[j]) and j + 1 < len(ls) and code_add.fullmatch(ls[j + 1])):
                buf.append(ls[j])
                j += 1
            # fin de section : un intitulé de groupe (« B », « MISE A LA CONSOMMATION … ») peut suivre
            while buf and len(buf) > 2 and (re.fullmatch(r"[A-Z]\d?|\d", buf[-1])
                                            or (buf[-1].isupper() and " " in buf[-1] and len(buf[-1]) > 12)):
                buf.pop()
            libelle = buf[0] if buf else ""
            texte = buf[1] if len(buf) > 1 else None
            reste = buf[2:]
            entree = {"regime": ls[i], "code_additionnel": ls[i + 1], "libelle": libelle, "texte_taxes": texte}
            if texte and texte.startswith("-") and reste and reste[0].startswith("-") or (texte and "(adj)" in texte.replace(" ", "")):
                # FINEX : droits payés pour partie par « adj », pour partie sur CTSS
                entree["texte_taxes"] = " ".join([texte] + [r for r in reste[:1]])
                reste = reste[1:]
            entree["base_juridique"] = " ; ".join(reste) or None
            entree.update(composantes(entree["texte_taxes"] or ""))
            if not entree["texte_taxes"]:
                entree["nature"] = "inconnue"
            out.append(entree)
            i = j
        else:
            i += 1
    return out


def main():
    texte = SOURCE.read_text(encoding="utf-8")
    a, b, c = texte.index("ANNEXE A"), texte.index("ANNEXE B"), texte.index("ANNEXE C")
    regimes = annexe_codes(lignes(texte[a:b]), r"\d{4}")
    codes = annexe_codes(lignes(texte[b:c]), r"\d{3}")
    combinaisons = annexe_c(lignes(texte[c:]))
    doc = {
        "document": "src-arrete-517-2020-regimes",
        "fichier": "documents/official/regimes/arrete-517-2020-regimes.doc",
        "reference": "Arrêté A/2020/517/MB/CAB/SGG du 25 février 2020 portant codification des régimes douaniers, "
                     "statistiques et fiscaux",
        "date_signature": "2020-02-25",
        "application": "Prend effet à compter de sa date de signature (article 5).",
        "statut": "a_verifier",
        "sigles": sigles(texte[:a]),
        "regimes": regimes,
        "codes_additionnels": codes,
        "regimes_fiscaux": combinaisons,
    }
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(doc, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    natures = {}
    for e in combinaisons:
        natures[e["nature"]] = natures.get(e["nature"], 0) + 1
    print(f"{len(regimes)} régimes, {len(codes)} codes additionnels, {len(combinaisons)} régimes fiscaux {natures}")


if __name__ == "__main__":
    main()
