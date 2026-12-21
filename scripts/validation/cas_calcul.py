"""Cas de test du calculateur (cahier des charges, §17.1), communs au serveur (pytest) et au client (flutter test).

Les montants attendus sont recalculés ici sans le moteur : arithmétique en fractions exactes, taux recopiés
des textes (tarif SH 2022, note circulaire N°000001 du 3 janvier 2024, note N°000016 du 22 avril 2024,
arrêté A/2020/517), arrondi au franc inférieur par droit et par article (Code des douanes, art. 154).

Origine : « textes » — ces cas reproduisent les règles telles qu'interprétées dans data/extracted/fiscalite/
regles.json ; ils ne remplacent pas des cas validés sur des bulletins de liquidation réels (origine « bulletin »).

Usage : python3 -I scripts/validation/cas_calcul.py   (écrit data/fixtures/calculs/cas_reference.json)
"""
import json
import math
import pathlib
from fractions import Fraction as F

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "data/fixtures/calculs/cas_reference.json"


def txt(x: F) -> str:
    """Écriture décimale exacte d'une fraction à dénominateur 2^a·5^b (« 1234.5 », « 100 »)."""
    if x.denominator == 1:
        return str(x.numerator)
    k = next(i for i in range(1, 40) if 10 ** i % x.denominator == 0)
    s = str(x.numerator * 10 ** k // x.denominator).rjust(k + 1, "0")
    s = s[:-k] + "." + s[-k:]
    return s.rstrip("0").rstrip(".")


def floor(x: F) -> int:
    return math.floor(x)


def article(lignes_def, vd: F, fob: F, poids_net: F | None = None):
    """lignes_def : (sigle, regle, assiette, taux ou None, montant_unitaire ou None, exonere)."""
    lignes, cumul = [], 0
    for sigle, regle, assiette, taux, unitaire, exonere in lignes_def:
        if exonere:
            lignes.append(dict(sigle=sigle, regle=regle, assiette_type=None, assiette=None, taux="0",
                               montant_unitaire=None, montant="0", exonere=True))
            continue
        if assiette == "poids_net_tonnes":
            base = poids_net / 1000
            montant = floor(unitaire * base)
        else:
            base = {"valeur_douane": vd, "fob": fob, "valeur_douane_plus_droits": vd + cumul}[assiette]
            montant = floor(base * taux / 100)
        cumul += montant
        lignes.append(dict(sigle=sigle, regle=regle, assiette_type=assiette, assiette=txt(base),
                           taux=None if taux is None else txt(taux),
                           montant_unitaire=None if unitaire is None else txt(unitaire),
                           montant=str(montant), exonere=False))
    return lignes, cumul


def droit_commun(dd_regle, dd, vd, extra=(), tva=F(18), ac_ex=True, tva_ex=False):
    """Importation au droit commun : DD, mesures complémentaires, RTL, AC, PC, CA, TVA (ordre des règles)."""
    defs = [("DD", dd_regle, "valeur_douane", dd, None, False), *extra,
            ("RTL", "RTL", "valeur_douane", F(2), None, False)]
    if ac_ex:
        defs.append(("AC", "AC", None, None, None, True))
    defs += [("PC", "PC", "valeur_douane", F(1, 2), None, False),
             ("CA", "CA", "valeur_douane", F(1, 4), None, False)]
    defs.append(("TVA", "TVA", None, None, None, True) if tva_ex else
                ("TVA", "TVA", "valeur_douane_plus_droits", tva, None, False))
    return defs


def cas():
    out = []

    def ajoute(nom, exigence, description, entree, articles, redevance, statut, non_calcules=None, erreurs=None):
        arts, total, valeur = [], 0, 0
        for i, a in enumerate(articles):
            if a is None:
                arts.append(dict(statut="bloque", erreurs=erreurs[i], lignes=[], non_calcules=[], total=None,
                                 valeur_douane=None, valeur_fob=None))
                continue
            lignes_def, vd, fob, sens, poids = a
            lignes, cumul = article(lignes_def, vd, fob, poids)
            nc = (non_calcules or {}).get(i, [])
            arts.append(dict(statut="incomplet" if nc else "complet", erreurs=[], lignes=lignes,
                             non_calcules=nc, total=str(cumul), valeur_douane=txt(vd), valeur_fob=txt(fob)))
            total += cumul
            valeur += vd if sens == "entree" else fob
        bloque = statut == "bloque"
        attendu = dict(statut=statut, articles=arts,
                       redevances=[] if redevance is None else [dict(sigle="RI", regle=redevance[0], montant=str(redevance[1]))],
                       total_droits_taxes=None if bloque else str(total + (redevance[1] if redevance else 0)),
                       valeur_totale=None if bloque else txt(valeur),
                       cout_total_estimatif=None if bloque else txt(valeur + total + (redevance[1] if redevance else 0)))
        out.append(dict(nom=nom, exigence=exigence, origine="textes", description=description, entree=entree,
                        attendu=attendu))

    # 1. plusieurs taxes, TVA à assiette composée, devise, taux 2024 de la note circulaire, arrondis
    vd = (F("12500") + F("1830.40") + F("95.10")) * F("8650.25")
    fob = F("12500") * F("8650.25")
    ajoute("pates_2026_usd", ["Marchandise avec plusieurs taxes", "TVA avec assiette composée", "Arrondis"],
           "Pâtes alimentaires (1902.11.00.00) déclarées en 2026 : droit de douane de 35 % (note circulaire du "
           "3 janvier 2024, annexe 1), valeur en dollars convertie au taux saisi.",
           {"date": "2026-03-16", "taux_de_change": {"USD": "8650.25"},
            "articles": [{"code": "1902.11.00.00", "devise": "USD", "fob": "12500", "fret": "1830.40", "assurance": "95.10"}]},
           [(droit_commun("DD-NC-2024", F(35), vd), vd, fob, "entree", None)], ("RI-2024", 100000), "complet")

    # 2. la même déclaration en 2023 : taux du tarif (20 %) et redevance informatique de 50 000 GNF
    ajoute("pates_2023_simulation_ancienne", ["Recalcul d'une simulation ancienne", "Règle expirée"],
           "La même marchandise déclarée le 1er juin 2023 : avant la note circulaire, droit de douane du tarif (20 %) "
           "et redevance informatique de 50 000 GNF (montant antérieur au 1er mai 2024).",
           {"date": "2023-06-01", "taux_de_change": {"USD": "8650.25"},
            "articles": [{"code": "1902.11.00.00", "devise": "USD", "fob": "12500", "fret": "1830.40", "assurance": "95.10"}]},
           [(droit_commun("DD-TEC", F(20), vd), vd, fob, "entree", None)], ("RI-AVANT-2024-05", 50000), "complet")

    # 3. droit de douane nul
    vd = F("250000000") + F("12000000") + F("800000")
    ajoute("butane_droit_nul", ["Marchandise avec droit de douane nul"],
           "Butanes (2711.13.00.00), catégorie 0 : droit de douane à 0 %, autres taxes dues.",
           {"date": "2026-05-04", "articles": [{"code": "2711.13.00.00", "fob": "250000000", "fret": "12000000",
                                                "assurance": "800000"}]},
           [(droit_commun("DD-TEC", F(0), vd), vd, F("250000000"), "entree", None)], ("RI-2024", 100000), "complet")

    # 4. gas-oil en 2024 : TAI de 10 % (liste B) ; accise imprimée « 224 » sans unité → non calculée
    vd = F("521000000")
    tai = [("TAI", "TAI-2024", "valeur_douane", F(10), None, False)]
    ajoute("gasoil_2024_tai", ["Marchandise avec plusieurs taxes", "Calcul incomplet signalé"],
           "Gas-oil (2710.19.21.00) déclaré en juin 2024 : TAI de 10 % (note circulaire, liste B) ; l'accise du "
           "tarif (« 224 ») n'a pas d'unité : elle n'est pas calculée et le résultat est incomplet.",
           {"date": "2024-06-01", "articles": [{"code": "2710.19.21.00", "fob": "500000000", "fret": "20000000",
                                                "assurance": "1000000"}]},
           [(droit_commun("DD-TEC", F(10), vd, extra=tai, ac_ex=False), vd, F("500000000"), "entree", None)],
           ("RI-2024", 100000), "incomplet", non_calcules={0: [dict(sigle="AC", raison="taux_sans_unite")]})

    # 5. gas-oil en 2026 : la TAI n'est connue que pour 2024 → règle expirée
    ajoute("gasoil_2026_regle_expiree", ["Règle expirée"],
           "Gas-oil déclaré en juin 2026 : la liste B ne donne la TAI que pour 2024 ; aucune règle en vigueur, "
           "la TAI n'est pas calculée.",
           {"date": "2026-06-01", "articles": [{"code": "2710.19.21.00", "fob": "500000000", "fret": "20000000",
                                                "assurance": "1000000"}]},
           [(droit_commun("DD-TEC", F(10), vd, ac_ex=False), vd, F("500000000"), "entree", None)],
           ("RI-2024", 100000), "incomplet",
           non_calcules={0: [dict(sigle="TAI", raison="regle_expiree"), dict(sigle="AC", raison="taux_sans_unite")]})

    # 6. exportation de ferraille : DFE 2 % FOB et DFU 50 000 GNF par tonne
    fob = F("300000000")
    ajoute("ferraille_export_poids", ["Taxe spécifique par poids"],
           "Exportation définitive de ferraille composite (régime 1000, code additionnel 020) : DFE de 2 % de la "
           "valeur FOB et DFU de 50 000 GNF par tonne (arrêté A/2020/517, annexe C), 25 400 kg nets.",
           {"date": "2026-02-02", "articles": [{"code": "7204.49.00.00", "regime": "1000", "code_additionnel": "020",
                                                "fob": "300000000", "poids_net": "25400"}]},
           [([("DFE", "DFE", "fob", F(2), None, False), ("DFU", "DFU", "poids_net_tonnes", None, F(50000), False)],
             fob, fob, "sortie", F(25400))], ("RI-2024", 100000), "complet")

    # 7. exonération partielle : déménagement, seule la RTL est due
    vd = F("18000000")
    ajoute("demenagement_exoneration_partielle", ["Exonération partielle"],
           "Effets importés à l'occasion d'un déménagement (code additionnel 200) : seule la RTL est due.",
           {"date": "2026-01-10", "articles": [{"code": "9403.89.00.00", "code_additionnel": "200", "fob": "15000000",
                                                "fret": "3000000"}]},
           [([("RTL", "RTL", "valeur_douane", F(2), None, False)], vd, F("15000000"), "entree", None)],
           ("RI-2024", 100000), "complet")

    # 8. exonération totale : secours humanitaires
    ajoute("humanitaire_exoneration_totale", ["Exonération totale"],
           "Envois de secours humanitaires (code additionnel 918) : franchise totale ; reste la redevance "
           "informatique, perçue par déclaration.",
           {"date": "2026-01-10", "articles": [{"code": "3004.90.90.00", "code_additionnel": "918", "fob": "80000000"}]},
           [([], F("80000000"), F("80000000"), "entree", None)], ("RI-2024", 100000), "complet")

    # 9. régime préférentiel : produits industriels CEDEAO (RTL + TVA + CA)
    vd = F("41500000")
    ajoute("cedeao_preferentiel", ["Régime préférentiel"],
           "Produits industriels originaires de la CEDEAO (code additionnel 801) : RTL, TVA et CA seulement "
           "(schéma de libéralisation des échanges).",
           {"date": "2026-01-10", "articles": [{"code": "3923.21.00.00", "code_additionnel": "801", "fob": "40000000",
                                                "fret": "1500000", "origine": "SN"}]},
           [([("RTL", "RTL", "valeur_douane", F(2), None, False), ("CA", "CA", "valeur_douane", F(1, 4), None, False),
              ("TVA", "TVA", "valeur_douane_plus_droits", F(18), None, False)], vd, F("40000000"), "entree", None)],
           ("RI-2024", 100000), "complet")

    # 10. plusieurs marchandises, plusieurs devises
    vd1 = (F("9000") + F("1200") + F("80")) * F("9400.5")
    vd2 = (F("20000") + F("2500") + F("150")) * F("8650")
    ajoute("deux_articles_deux_devises", ["Plusieurs marchandises", "Plusieurs devises"],
           "Une voiture payée en euros et du riz payé en dollars sur la même déclaration ; la redevance "
           "informatique n'est comptée qu'une fois.",
           {"date": "2026-04-01", "taux_de_change": {"USD": "8650", "EUR": "9400.5"},
            "articles": [{"code": "8703.23.19.00", "devise": "EUR", "fob": "9000", "fret": "1200", "assurance": "80"},
                         {"code": "1006.30.10.00", "devise": "USD", "fob": "20000", "fret": "2500", "assurance": "150"}]},
           [(droit_commun("DD-TEC", F(20), vd1), vd1, F("9000") * F("9400.5"), "entree", None),
            (droit_commun("DD-TEC", F(10), vd2, tva_ex=True), vd2, F("20000") * F("8650"), "entree", None)],
           ("RI-2024", 100000), "complet")

    # 11. arrondis au franc inférieur pour chaque droit
    vd = F("999999")
    ajoute("arrondis_franc_inferieur", ["Arrondis"],
           "Valeur de 999 999 GNF : chaque droit est arrondi au franc inférieur (5 % → 49 999, 2 % → 19 999, "
           "0,5 % → 4 999, 0,25 % → 2 499).",
           {"date": "2026-02-10", "articles": [{"code": "0101.21.00.00", "fob": "999999"}]},
           [(droit_commun("DD-TEC", F(5), vd, tva_ex=True), vd, vd, "entree", None)], ("RI-2024", 100000), "complet")

    # 12 à 14. calculs bloqués
    ajoute("taux_de_change_manquant", ["Taux de change manquant"],
           "Article en euros sans taux de change pour l'euro : le calcul est bloqué.",
           {"date": "2026-04-01", "taux_de_change": {"USD": "8650"},
            "articles": [{"code": "1006.30.10.00", "devise": "EUR", "fob": "20000"}]},
           [None], ("RI-2024", 100000), "bloque", erreurs=[["taux_de_change_manquant"]])
    ajoute("code_sh_inconnu", ["Code SH inconnu"], "Code tarifaire absent du tarif : le calcul est bloqué.",
           {"date": "2026-04-01", "articles": [{"code": "9999.99.99.99", "fob": "1000"}]},
           [None], ("RI-2024", 100000), "bloque", erreurs=[["code_inconnu"]])
    ajoute("regime_particulier", ["Calcul incomplet signalé"],
           "Projet sur financement extérieur (code additionnel 400) : paiement partagé « adj » / CTSS que le "
           "calculateur ne traite pas : le calcul est bloqué.",
           {"date": "2026-04-01", "articles": [{"code": "8703.23.19.00", "code_additionnel": "400", "fob": "50000000"}]},
           [None], ("RI-2024", 100000), "bloque", erreurs=[["regime_particulier"]])
    return out


if __name__ == "__main__":
    OUT.parent.mkdir(parents=True, exist_ok=True)
    data = {"description": "Cas de test du calculateur (§17.1). Origine « textes » : à confirmer par des bulletins "
                           "de liquidation réels.", "cas": cas()}
    OUT.write_text(json.dumps(data, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(f"{len(data['cas'])} cas écrits dans {OUT.relative_to(ROOT)}")
