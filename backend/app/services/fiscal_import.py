"""Import du référentiel fiscal (module 08) depuis data/extracted/fiscalite/ :

- regles.json            règles datées rédigées à partir des textes, avec leurs sources ;
- nc_000001_2024.json    annexes de la note circulaire du 3 janvier 2024 (DD 2024, TAI, TCP) ;
- arrete_517_2020.json   régimes, codes additionnels et droits dus par régime (arrêté A/2020/517).

Comme les autres imports : rien n'est inventé, ré-import sans effet (une règle existante n'est pas
modifiée), tout est « À vérifier » tant qu'un expert ne l'a pas validé. Le tarif doit être importé avant :
chaque taux d'une liste est rapproché de la ligne tarifaire correspondante.
"""
import json
import pathlib
from datetime import date
from decimal import Decimal

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import (AdditionalCode, CustomsRegime, FiscalRule, FiscalRuleRate, FiscalTax, HsCode, RegimeTaxSet,
                        TaxType)
from app.services import audit
from app.services.reference_import import _finish, _job

DOSSIER = "data/extracted/fiscalite"
# Sigles de l'article 2 de l'arrêté A/2020/517 qui ne désignent pas un droit ou une taxe
SIGLES_NON_FISCAUX = {"CD", "CI", "CM", "LFI", "MAC", "SLE", "SPPP", "TEC", "TTC"}

# Lignes de la liste B imprimées sous un code que le tarif SH 2022 subdivise : rattachement par le libellé.
RATTACHEMENTS_TAI = {
    ("2710.19.39.00", 7): ("2710.19.39.10", "Code imprimé 2710.19.39.00 (deux fois dans la liste B) ; rattaché à la ligne "
                                            "« Huiles de moteur à 2 temps » du tarif d'après le libellé. À vérifier."),
    ("2710.19.39.00", 8): ("2710.19.39.90", "Code imprimé 2710.19.39.00 (deux fois dans la liste B) ; rattaché à la ligne "
                                            "« Autres » du tarif d'après le libellé. À vérifier."),
}


def _d(v) -> date | None:
    return date.fromisoformat(v) if v else None


def _pct(v: str) -> Decimal:
    return Decimal(v.strip().rstrip("%").replace(",", "."))


def _rates(rule_code: str, nc: dict, tarif: set[str]) -> list[dict]:
    out = []
    if rule_code == "DD-NC-2024":
        for annexe in ("annexe_1", "annexe_2"):
            for l in nc[annexe]["lignes"]:
                out.append(dict(hs_code=l["code"], printed_code=l["code"], rate=_pct(l["taux_2024"]),
                                printed=l["taux_2024"], designation=l["designation"], list_name=annexe,
                                list_number=l["n"], page=l["page_pdf"], note=None))
    elif rule_code == "TAI-2024":
        for l in nc["annexe_3"]["lignes"]:
            code, note = RATTACHEMENTS_TAI.get((l["code"], l["n"]), (l["code"], None))
            out.append(dict(hs_code=code, printed_code=l["code"], rate=_pct(l["tai_2024"]), printed=l["tai_2024"],
                            designation=l["designation"], list_name="annexe_3", list_number=l["n"],
                            page=l["page_pdf"], note=note))
    elif rule_code == "TCP-2024":
        for l in nc["annexe_4"]["lignes"]:
            out.append(dict(hs_code=l["code"], printed_code=l["code"], rate=_pct(l["taux_2024"]), printed=l["taux_2024"],
                            designation=l["designation"], list_name="annexe_4", list_number=l["n"],
                            page=l["page_pdf"], note=None))
    for r in out:
        r["in_tariff"] = r["hs_code"] in tarif
        if not r["in_tariff"]:
            r["note"] = ((r["note"] + " ") if r["note"] else "") + \
                "Code absent du tarif SH 2022 (version Guinée) : la règle ne peut pas s'appliquer à une ligne du tarif."
    return out


def import_fiscal(db: Session, root: pathlib.Path, actor=None) -> dict:
    base = root / DOSSIER
    regles = json.loads((base / "regles.json").read_text(encoding="utf-8"))
    nc = json.loads((base / "nc_000001_2024.json").read_text(encoding="utf-8"))
    arrete = json.loads((base / "arrete_517_2020.json").read_text(encoding="utf-8"))
    job = _job(db, "fiscalite", "referentiel-fiscal")
    tarif = set(db.scalars(select(HsCode.code).where(HsCode.kind == "ligne")))
    if not tarif:
        return _finish(job, "echec", {"erreur": "Le tarif doit être importé avant le référentiel fiscal."})

    # sigles : arrêté A/2020/517 (art. 2), puis colonnes du tarif et règles pour les sigles absents de l'arrêté
    taxes = {t.code for t in db.scalars(select(FiscalTax))}
    nouveaux_sigles = 0
    connus = {}
    for s in arrete["sigles"]:
        if s["sigle"] in SIGLES_NON_FISCAUX:
            continue
        connus[s["sigle"]] = (s["libelle"], f"{s['taux_pourcent']} %" if s["taux_pourcent"] else None,
                              "Arrêté A/2020/517/MB/CAB/SGG, art. 2 : « " + s["texte"] + " »")
    for t in db.scalars(select(TaxType)):
        connus.setdefault(t.code, (t.label, None, "Tarif extérieur commun SH 2022 (version Guinée), en-tête des colonnes"))
    for r in regles["regles"]:
        connus.setdefault(r["sigle"], (r["libelle"], None, r["source"]["reference"]))
    for code, (label, rate_text, src) in sorted(connus.items()):
        if code in taxes:
            continue
        db.add(FiscalTax(code=code, label=label, rate_text=rate_text, source_reference=src))
        nouveaux_sigles += 1

    # règles et taux par ligne
    existantes = {r.code for r in db.scalars(select(FiscalRule))}
    nouvelles, taux_listes, hors_tarif = 0, 0, 0
    for r in regles["regles"]:
        if r["code"] in existantes:
            continue
        src = r["source"]
        rule = FiscalRule(
            code=r["code"], tax_code=r["sigle"], label=r["libelle"], flow=r["sens"], calc_type=r["type"],
            rate_source=r["taux_source"], rate_percent=Decimal(r["taux"]) if r.get("taux") else None,
            amount=Decimal(r["montant"]) if r.get("montant") else None,
            unit=("GNF par déclaration" if r["type"] == "forfait_declaration" else
                  "GNF par tonne" if r["type"] == "specifique_poids" else None),
            base=r["assiette"], calc_order=r["ordre"], valid_from=_d(r["debut"]), valid_to=_d(r["fin"]),
            priority=r["priorite"], status=r["statut"], source_document=src["document"],
            source_reference=src["reference"], source_page=src.get("page"),
            base_reference=(r["assiette_source"] or {}).get("reference"), interpretation=r["interpretation"],
            note=r["note"])
        if r["taux_source"] == "liste":
            for t in _rates(r["code"], nc, tarif):
                rule.rates.append(FiscalRuleRate(
                    hs_code=t["hs_code"], rate_percent=t["rate"], printed_value=t["printed"],
                    printed_code=t["printed_code"], designation=t["designation"], list_name=t["list_name"],
                    list_number=t["list_number"], pdf_page=t["page"], in_tariff=t["in_tariff"], note=t["note"],
                    status="a_verifier"))
                taux_listes += 1
                hors_tarif += 0 if t["in_tariff"] else 1
        db.add(rule)
        nouvelles += 1

    # régimes, codes additionnels, régimes fiscaux (annexes A, B, C)
    regimes = {r.code for r in db.scalars(select(CustomsRegime))}
    codes = {c.code for c in db.scalars(select(AdditionalCode))}
    jeux = {(j.regime_code, j.additional_code) for j in db.scalars(select(RegimeTaxSet))}
    n_reg = n_codes = n_jeux = 0
    for e in arrete["regimes"]:
        if e["code"] not in regimes:
            db.add(CustomsRegime(code=e["code"], label=e["libelle"], group_label=e["groupe"],
                                 legal_basis=e["base_juridique"], status="a_verifier"))
            regimes.add(e["code"])
            n_reg += 1
    for e in arrete["codes_additionnels"]:
        if e["code"] not in codes:
            db.add(AdditionalCode(code=e["code"], label=e["libelle"], group_label=e["groupe"],
                                  legal_basis=e["base_juridique"], status="a_verifier"))
            codes.add(e["code"])
            n_codes += 1
    doublons = 0
    for e in arrete["regimes_fiscaux"]:
        cle = (e["regime"], e["code_additionnel"])
        if cle in jeux:
            doublons += 1
            continue
        db.add(RegimeTaxSet(regime_code=e["regime"], additional_code=e["code_additionnel"], label=e["libelle"],
                            taxes_text=e["texte_taxes"], nature=e["nature"], components=e["composantes"],
                            legal_basis=e["base_juridique"], source_document=arrete["document"], status="a_verifier"))
        jeux.add(cle)
        n_jeux += 1
    db.flush()
    report = dict(document="referentiel-fiscal", sigles=nouveaux_sigles, regles=nouvelles, taux_par_ligne=taux_listes,
                  taux_hors_tarif=hors_tarif, regimes=n_reg, codes_additionnels=n_codes, regimes_fiscaux=n_jeux)
    changed = any(v for k, v in report.items() if k != "document")
    if changed:
        audit.record(db, "fiscal.import", actor=actor, entity_type="fiscal_rules", entity_id="referentiel-fiscal",
                     **report)
    return _finish(job, "termine" if changed else "ignore", report)
