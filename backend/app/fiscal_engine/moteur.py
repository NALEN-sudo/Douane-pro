"""Moteur de calcul des droits et taxes (module 09) — estimation, jamais une liquidation officielle.

Le même algorithme est écrit en Dart dans le client (lib/calcul/moteur.dart) ; les deux sont contrôlés
par les mêmes cas de test (data/fixtures/calculs/). Toute modification se fait des deux côtés.

Principes :
- arithmétique décimale exacte (aucun flottant) ; seuls les montants de droits et taxes sont arrondis,
  au franc inférieur, pour chaque article (Code des douanes, art. 154) ;
- les règles sont choisies à la date de la déclaration ; à période égale la priorité la plus haute
  l'emporte ; deux règles de même priorité donnant des taux différents sont « contradictoires » ;
- une taxe dont le taux, l'assiette ou la règle manque n'est pas calculée : le résultat est « incomplet » ;
- une donnée d'entrée inutilisable (code inconnu, taux de change manquant…) bloque l'article.
"""
import re
from datetime import date
from decimal import ROUND_FLOOR, Context, Decimal, InvalidOperation, localcontext

from app.fiscal_engine.referentiel import Ligne, Referentiel, Regle, RegimeFiscal, normaliser_code

# Ordre de calcul des sigles au droit commun (importation) ; la TVA vient en dernier (assiette composée).
DROIT_COMMUN_ENTREE = ["DD", "TAI", "TCP", "RTL", "AC", "PC", "CA", "TVA"]
DROIT_COMMUN_SORTIE = ["DFE"]
ORDRE_PAR_DEFAUT = 95
ZERO = Decimal(0)

MESSAGES = {
    "code_inconnu": "Code tarifaire inconnu du tarif",
    "regime_fiscal_inconnu": "Combinaison régime / code additionnel absente de l'arrêté A/2020/517 (annexe C)",
    "regime_particulier": "Régime fiscal particulier (convention, paiement « adj », assiette particulière) : non calculé",
    "taux_de_change_manquant": "Taux de change manquant pour la devise de l'article",
    "montant_invalide": "Montant invalide (nombre positif attendu)",
    "date_invalide": "Date de déclaration invalide (AAAA-MM-JJ attendu)",
    "aucun_article": "Aucun article à calculer",
    "assiette_inconnue": "Assiette non précisée par les sources",
    "taux_sans_unite": "Valeur du tarif sans unité",
    "taux_absent": "Taux non trouvé",
    "aucune_regle": "Aucune règle trouvée pour ce droit ou cette taxe",
    "regle_expiree": "Aucune règle en vigueur à la date de la déclaration (règle expirée ou pas encore applicable)",
    "regles_contradictoires": "Règles contradictoires (même priorité, taux différents)",
    "poids_manquant": "Poids net manquant",
    "quantite_manquante": "Quantité manquante",
    "interpretation": "Interprétation retenue, à vérifier",
    "valeur_simplifiee": "Valeur en douane simplifiée (FOB + fret + assurance + autres frais) : elle ne remplace pas "
                         "les règles légales de détermination de la valeur (Code des douanes, art. 30 à 37)",
    "incoterm_a_verifier": "Incoterm incluant déjà fret et assurance : vérifier qu'ils ne sont pas comptés deux fois",
    "regime_a_verifier": "Droits dus selon l'arrêté A/2020/517 (annexe C), non validés",
}


class EntreeInvalide(Exception):
    def __init__(self, code: str):
        super().__init__(code)
        self.code = code


def fmt(d: Decimal) -> str:
    """Écriture canonique d'un décimal : sans exposant, sans zéros inutiles (« 1234.5 », « 100 »)."""
    s = format(d, "f")
    if "." in s:
        s = s.rstrip("0").rstrip(".")
    return "0" if s in ("", "-0") else s


def dec(v, *, obligatoire: bool = False) -> Decimal | None:
    if v is None or v == "":
        if obligatoire:
            raise EntreeInvalide("montant_invalide")
        return None
    if isinstance(v, bool):
        raise EntreeInvalide("montant_invalide")
    try:
        d = Decimal(str(v).strip().replace(",", ".").replace(" ", "").replace("\u00a0", ""))
    except (InvalidOperation, ValueError):
        raise EntreeInvalide("montant_invalide") from None
    if not d.is_finite() or d < 0:
        raise EntreeInvalide("montant_invalide")
    return d


def plancher(d: Decimal) -> Decimal:
    """Arrondi au franc inférieur (art. 154)."""
    return d.to_integral_value(rounding=ROUND_FLOOR)


def _valide(r: Regle, jour: date) -> bool:
    return (r.debut is None or r.debut <= jour) and (r.fin is None or jour <= r.fin)


def _taux_tarif(sigle: str, imprime: str | None):
    """(taux, exonéré, raison) d'après la valeur imprimée dans le tarif."""
    if imprime is None or imprime.strip() == "":
        return None, False, "taux_absent"
    p = imprime.strip()
    if p.lower() == "ex":
        return ZERO, True, None
    m = re.fullmatch(r"(\d+(?:[.,]\d+)?)\s*%", p)
    if m:
        return Decimal(m.group(1).replace(",", ".")), False, None
    if sigle == "DD" and re.fullmatch(r"\d+(?:[.,]\d+)?", p):  # colonne DD : taux en % (arrêté d'application du TEC, art. 8)
        return Decimal(p.replace(",", ".")), False, None
    return None, False, "taux_sans_unite"


class _Article:
    def __init__(self, numero: int, saisie: dict):
        self.numero, self.saisie = numero, saisie
        self.erreurs: list[str] = []
        self.lignes: list[dict] = []
        self.non_calcules: list[dict] = []
        self.regles_appliquees: list[Regle] = []


def calculer(entree: dict, ref: Referentiel) -> dict:
    with localcontext(Context(prec=80)):
        return _calculer(entree, ref)


def _calculer(entree: dict, ref: Referentiel) -> dict:
    erreurs_globales: list[str] = []
    try:
        jour = date.fromisoformat(str(entree.get("date", "")))
    except ValueError:
        jour = None
        erreurs_globales.append("date_invalide")
    taux_change: dict[str, Decimal] = {}
    for devise, t in (entree.get("taux_de_change") or {}).items():
        try:
            v = dec(t)
        except EntreeInvalide:
            v = None
        if v is not None and v > 0:
            taux_change[str(devise).upper()] = v
    saisies = entree.get("articles") or []
    if not saisies:
        erreurs_globales.append("aucun_article")

    regles = ref.regles()
    articles: list[_Article] = []
    sorties = []
    avertissements: dict[tuple, dict] = {}

    def avertir(code: str, regle: str | None = None, message: str | None = None):
        avertissements.setdefault((code, regle), {"code": code, "regle": regle, "message": message or MESSAGES[code]})

    avertir("valeur_simplifiee")
    regimes_utilises: list[RegimeFiscal] = []

    for i, s in enumerate(saisies, start=1):
        a = _Article(i, s)
        articles.append(a)
        res = {"numero": i, "code": None, "libelle": None, "regime": None, "code_additionnel": None,
               "sens": None, "devise": None, "taux_de_change": None, "valeur_fob": None, "valeur_douane": None,
               "lignes": a.lignes, "non_calcules": a.non_calcules, "total": None, "erreurs": a.erreurs, "statut": None}
        sorties.append(res)
        if jour is None:
            a.erreurs.append("date_invalide")
        code = normaliser_code(s.get("code", ""))
        ligne = ref.ligne(code) if code else None
        if ligne is None:
            a.erreurs.append("code_inconnu")
        else:
            res["code"], res["libelle"] = ligne.code, ligne.libelle
        regime = str(s.get("regime") or "4000").strip()
        code_add = str(s.get("code_additionnel") or "000").strip()
        res["regime"], res["code_additionnel"] = regime, code_add
        sens = "sortie" if regime[:1] in ("1", "2", "3") else "entree"
        res["sens"] = sens
        jeu = ref.regime_fiscal(regime, code_add)
        if jeu is None:
            a.erreurs.append("regime_fiscal_inconnu")
        elif jeu.nature in ("particulier", "inconnue"):
            a.erreurs.append("regime_particulier")
        devise = str(s.get("devise") or "GNF").upper()
        res["devise"] = devise
        if devise == "GNF":
            change = Decimal(1)
        else:
            change = taux_change.get(devise)
            if change is None:
                a.erreurs.append("taux_de_change_manquant")
        try:
            fob = dec(s.get("fob"), obligatoire=True)
            fret = dec(s.get("fret")) or ZERO
            assurance = dec(s.get("assurance")) or ZERO
            autres = dec(s.get("autres_frais")) or ZERO
            poids_net = dec(s.get("poids_net"))
            quantite = dec(s.get("quantite"))
        except EntreeInvalide as e:
            a.erreurs.append(e.code)
            fob = fret = assurance = autres = ZERO
            poids_net = quantite = None
        incoterm = str(s.get("incoterm") or "").upper()
        if incoterm in ("CIF", "CAF", "CIP", "CPT") and (fret > 0 or assurance > 0):
            avertir("incoterm_a_verifier")
        if a.erreurs:
            res["statut"] = "bloque"
            continue
        res["taux_de_change"] = fmt(change)
        valeur_fob = fob * change
        valeur_douane = (fob + fret + assurance + autres) * change
        res["valeur_fob"], res["valeur_douane"] = fmt(valeur_fob), fmt(valeur_douane)
        regimes_utilises.append(jeu)

        # sigles à calculer et taux imprimés avec le régime fiscal
        explicites: dict[str, dict] = {}
        if jeu.nature == "franchise":
            sigles = []
        elif jeu.nature == "droit_commun":
            base = DROIT_COMMUN_SORTIE if sens == "sortie" else DROIT_COMMUN_ENTREE
            sigles = []
            for sg in base:
                if sg in ("TAI", "TCP"):
                    # mesures complémentaires : seulement pour les lignes figurant sur une liste
                    if not any(r.sigle == sg and r.taux_source == "liste" and ref.taux_liste(r.code, ligne.code) is not None
                               for r in regles):
                        continue
                elif sg not in ligne.valeurs:
                    continue  # « TTC » : les droits et taxes inscrits au tarif pour cette ligne
                sigles.append(sg)
        else:
            sigles = []
            for c in jeu.composantes:
                sigles.append(c["sigle"])
                explicites[c["sigle"]] = c

        def ordre(sg: str) -> int:
            rs = [r for r in regles if r.sigle == sg and r.sens == sens]
            return min((r.ordre for r in rs), default=ORDRE_PAR_DEFAUT)

        sigles = sorted(dict.fromkeys(sigles), key=lambda sg: (ordre(sg), sigles.index(sg)))
        cumul = ZERO
        for sg in sigles:
            ligne_calc = _calculer_sigle(sg, sens, ligne, jour, regles, ref, explicites.get(sg), jeu,
                                         valeur_douane, valeur_fob, cumul, poids_net, quantite, a)
            if ligne_calc is not None:
                a.lignes.append(ligne_calc)
                cumul += Decimal(ligne_calc["montant"])
        res["total"] = fmt(cumul)
        res["statut"] = "incomplet" if a.non_calcules else "complet"

    # redevances perçues par déclaration (redevance informatique)
    redevances, redevances_nc, regles_redevances = [], [], []
    if jour is not None and articles:
        for sg in dict.fromkeys(r.sigle for r in regles if r.sens == "declaration"):
            cands = [r for r in regles if r.sigle == sg and r.sens == "declaration"]
            valides = [r for r in cands if _valide(r, jour)]
            if not valides:
                redevances_nc.append({"sigle": sg, "raison": "regle_expiree", "message": MESSAGES["regle_expiree"],
                                      "regles": sorted(r.code for r in cands)})
                continue
            top = max(r.priorite for r in valides)
            meilleures = sorted((r for r in valides if r.priorite == top), key=lambda r: r.code)
            if len({r.montant for r in meilleures}) > 1:
                redevances_nc.append({"sigle": sg, "raison": "regles_contradictoires",
                                      "message": MESSAGES["regles_contradictoires"],
                                      "regles": [r.code for r in meilleures]})
                continue
            r = meilleures[0]
            regles_redevances.append(r)
            if r.interpretation:
                avertir("interpretation", r.code, r.interpretation)
            redevances.append({"sigle": sg, "libelle": r.libelle, "regle": r.code, "source": r.source,
                               "montant": fmt(plancher(r.montant or ZERO)), "statut_regle": r.statut,
                               "interpretation": r.interpretation})

    bloque = bool(erreurs_globales) or any(a.erreurs for a in articles)
    incomplet = any(a.non_calcules for a in articles) or bool(redevances_nc)
    statut = "bloque" if bloque else ("incomplet" if incomplet else "complet")
    if bloque:
        total = valeur = cout = None
    else:
        total_dec = sum((Decimal(o["total"]) for o in sorties), ZERO) + sum((Decimal(r["montant"]) for r in redevances), ZERO)
        valeur_dec = sum((Decimal(o["valeur_douane"] if o["sens"] == "entree" else o["valeur_fob"]) for o in sorties), ZERO)
        total, valeur, cout = fmt(total_dec), fmt(valeur_dec), fmt(valeur_dec + total_dec)
    for a in articles:
        for l in a.lignes:
            if l["interpretation"]:
                avertir("interpretation", l["regle"] or l["sigle"], l["interpretation"])
    if regimes_utilises and any(j.nature in ("liste", "franchise") for j in regimes_utilises):
        avertir("regime_a_verifier")
    non_valide = any(r.statut != "valide" for a in articles for r in a.regles_appliquees) or \
        any(r.statut != "valide" for r in regles_redevances) or any(j.statut != "valide" for j in regimes_utilises)
    return {
        "statut": statut,
        "estimation": True,
        "estimation_non_validee": non_valide,
        "date": jour.isoformat() if jour else None,
        "referentiel": ref.version,
        "articles": sorties,
        "redevances": redevances,
        "redevances_non_calculees": redevances_nc,
        "valeur_totale": valeur,
        "total_droits_taxes": total,
        "cout_total_estimatif": cout,
        "erreurs": erreurs_globales,
        "avertissements": list(avertissements.values()),
    }


def _non_calcule(a: _Article, sg: str, raison: str, ref: Referentiel, regles: list[str] | None = None, detail=None):
    a.non_calcules.append({"sigle": sg, "libelle": ref.libelle_sigle(sg) or sg, "raison": raison,
                           "message": MESSAGES[raison] + (f" : « {detail} »" if detail else ""),
                           "regles": regles or []})


def _calculer_sigle(sg: str, sens: str, ligne: Ligne, jour: date, regles: list[Regle], ref: Referentiel,
                    explicite: dict | None, jeu: RegimeFiscal, valeur_douane: Decimal, valeur_fob: Decimal,
                    cumul: Decimal, poids_net: Decimal | None, quantite: Decimal | None, a: _Article) -> dict | None:
    candidates = [r for r in regles if r.sigle == sg and r.sens == sens
                  and (r.taux_source != "liste" or ref.taux_liste(r.code, ligne.code) is not None)]
    valides = [r for r in candidates if _valide(r, jour)]
    regle = None
    if valides:
        top = max(r.priorite for r in valides)
        meilleures = sorted((r for r in valides if r.priorite == top), key=lambda r: r.code)
        if explicite is None and len(meilleures) > 1:
            taux = set()
            for r in meilleures:
                if r.taux_source == "tarif":
                    taux.add(_taux_tarif(sg, ligne.valeurs.get(sg))[0])
                elif r.taux_source == "liste":
                    taux.add(ref.taux_liste(r.code, ligne.code))
                else:
                    taux.add((r.taux, r.montant))
            if len(taux) > 1:
                _non_calcule(a, sg, "regles_contradictoires", ref, [r.code for r in meilleures])
                return None
        regle = meilleures[0]

    explicite_taux = Decimal(explicite["taux_pourcent"]) if explicite and explicite.get("taux_pourcent") else None
    explicite_montant = Decimal(explicite["montant"]) if explicite and explicite.get("montant") else None
    exonere = False
    if explicite_taux is not None or explicite_montant is not None:
        origine = "regime_fiscal"
        if explicite_montant is not None:
            unite = explicite.get("unite", "")
            typ = "specifique_poids" if "tonne" in unite else "inconnu"
            assiette = (regle.assiette if regle and regle.type == typ else
                        ("poids_net_tonnes" if typ == "specifique_poids" else "inconnue"))
        else:
            typ = "ad_valorem"
            a_imp = explicite.get("assiette")
            assiette = ("fob" if a_imp == "FOB" else "valeur_douane" if a_imp == "CAF" else
                        regle.assiette if regle and regle.type == "ad_valorem" else "inconnue")
        taux, montant_unitaire = explicite_taux, explicite_montant
        source = f"Arrêté A/2020/517, annexe C, régime {jeu.regime}-{jeu.code_additionnel} : « {jeu.texte} »"
        statut_regle = jeu.statut
        interpretation = regle.interpretation if regle and assiette == regle.assiette else None
    else:
        if not candidates:
            _non_calcule(a, sg, "aucune_regle", ref)
            return None
        if regle is None:
            _non_calcule(a, sg, "regle_expiree", ref, sorted(r.code for r in candidates))
            return None
        origine, typ, assiette = regle.taux_source, regle.type, regle.assiette
        source, statut_regle, interpretation = regle.source, regle.statut, regle.interpretation
        taux = montant_unitaire = None
        if regle.taux_source == "tarif":
            taux, exonere, raison = _taux_tarif(sg, ligne.valeurs.get(sg))
            if raison:
                _non_calcule(a, sg, raison, ref, [regle.code], ligne.valeurs.get(sg))
                return None
        elif regle.taux_source == "liste":
            taux = ref.taux_liste(regle.code, ligne.code)
        elif regle.taux_source == "regle":
            taux, montant_unitaire = regle.taux, regle.montant
        else:  # regime_fiscal sans taux imprimé
            _non_calcule(a, sg, "taux_absent", ref, [regle.code])
            return None

    libelle = (regle.libelle if regle else None) or ref.libelle_sigle(sg) or sg
    if exonere:
        montant, base, interpretation = ZERO, None, None
    elif assiette == "inconnue" or typ == "inconnu":
        _non_calcule(a, sg, "assiette_inconnue", ref, [regle.code] if regle else [])
        return None
    elif typ == "ad_valorem":
        base = {"valeur_douane": valeur_douane, "fob": valeur_fob,
                "valeur_douane_plus_droits": valeur_douane + cumul}.get(assiette)
        if base is None or taux is None:
            _non_calcule(a, sg, "assiette_inconnue", ref, [regle.code] if regle else [])
            return None
        montant = plancher(base * taux / 100)
    elif typ == "specifique_poids":
        if poids_net is None:
            _non_calcule(a, sg, "poids_manquant", ref, [regle.code] if regle else [])
            return None
        base = poids_net / 1000  # tonnes
        montant = plancher((montant_unitaire or ZERO) * base)
    elif typ == "specifique_quantite":
        if quantite is None:
            _non_calcule(a, sg, "quantite_manquante", ref, [regle.code] if regle else [])
            return None
        base = quantite
        montant = plancher((montant_unitaire or ZERO) * base)
    else:
        _non_calcule(a, sg, "assiette_inconnue", ref, [regle.code] if regle else [])
        return None
    if regle is not None:
        a.regles_appliquees.append(regle)
    return {
        "sigle": sg, "libelle": libelle, "regle": regle.code if regle else None, "origine_taux": origine,
        "assiette_type": None if exonere else assiette, "assiette": None if base is None else fmt(base),
        "taux": None if taux is None else fmt(taux),
        "montant_unitaire": None if montant_unitaire is None else fmt(montant_unitaire),
        "montant": fmt(montant), "exonere": exonere, "source": source, "statut_regle": statut_regle,
        "interpretation": interpretation,
    }
