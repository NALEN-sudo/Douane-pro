"""Référentiel fiscal servi par l'API et simulations du calculateur."""
from datetime import date
from decimal import Decimal

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.errors import AppError
from app.fiscal_engine.moteur import calculer
from app.fiscal_engine.referentiel import Ligne, Regle, RegimeFiscal, normaliser_code
from app.models import (AdditionalCode, Calculation, CustomsRegime, FiscalRule, FiscalRuleRate, FiscalTax, HsCode,
                        ImportJob, RegimeTaxSet, TariffVersion)
from app.models.base import STATUS_LABELS


def _regle(r: FiscalRule) -> Regle:
    source = r.source_reference + (f" (page {r.source_page})" if r.source_page else "")
    return Regle(code=r.code, sigle=r.tax_code, libelle=r.label, sens=r.flow, type=r.calc_type,
                 taux_source=r.rate_source, taux=r.rate_percent, montant=r.amount, assiette=r.base,
                 ordre=r.calc_order, debut=r.valid_from, fin=r.valid_to, priorite=r.priority, statut=r.status,
                 source=source, assiette_reference=r.base_reference, interpretation=r.interpretation)


class ReferentielSQL:
    """Référentiel lu dans la base du serveur (une instance par requête)."""

    def __init__(self, db: Session, tariff_version: str | None = None):
        self.db = db
        q = select(TariffVersion).order_by(TariffVersion.id.desc())
        self.tarif = db.scalar(q.where(TariffVersion.code == tariff_version) if tariff_version else q)
        rules = list(db.scalars(select(FiscalRule).order_by(FiscalRule.calc_order, FiscalRule.code)))
        self._regles = [_regle(r) for r in rules]
        self._listes: dict[str, dict[str, Decimal]] = {}
        for r in rules:
            if r.rate_source == "liste":
                self._listes[r.code] = {t.hs_code: t.rate_percent for t in r.rates if t.in_tariff}
        self._sigles = {t.code: t.label for t in db.scalars(select(FiscalTax))}
        job = db.scalar(select(ImportJob).where(ImportJob.kind == "fiscalite", ImportJob.status == "termine")
                        .order_by(ImportJob.id.desc()))
        self.version = "serveur, règles importées le " + (job.finished_at.date().isoformat() if job and job.finished_at
                                                          else "?")

    def ligne(self, code: str) -> Ligne | None:
        if self.tarif is None:
            return None
        h = self.db.scalar(select(HsCode).where(HsCode.tariff_version_id == self.tarif.id, HsCode.code == code,
                                                HsCode.kind == "ligne"))
        if h is None:
            return None
        valeurs = {t.tax_type.code: t.printed_value for t in h.taxes}
        return Ligne(code=h.code, libelle=h.label, unite=h.unit, valeurs=valeurs)

    def regles(self) -> list[Regle]:
        return self._regles

    def taux_liste(self, regle: str, code: str) -> Decimal | None:
        return self._listes.get(regle, {}).get(code)

    def regime_fiscal(self, regime: str, code_additionnel: str) -> RegimeFiscal | None:
        j = self.db.scalar(select(RegimeTaxSet).where(RegimeTaxSet.regime_code == regime,
                                                      RegimeTaxSet.additional_code == code_additionnel))
        if j is None:
            return None
        return RegimeFiscal(regime=j.regime_code, code_additionnel=j.additional_code, libelle=j.label,
                            texte=j.taxes_text, nature=j.nature, composantes=j.components,
                            base_juridique=j.legal_basis, statut=j.status)

    def libelle_sigle(self, sigle: str) -> str | None:
        return self._sigles.get(sigle)


# ------------------------------------------------------------------------------------------------ lecture
def _rule_out(r: FiscalRule, with_rates: bool = False) -> dict:
    d = dict(code=r.code, sigle=r.tax_code, libelle=r.label, sens=r.flow, type=r.calc_type, taux_source=r.rate_source,
             taux=r.rate_percent, montant=r.amount, unite=r.unit, assiette=r.base, ordre=r.calc_order,
             debut=r.valid_from, fin=r.valid_to, priorite=r.priority, statut=r.status,
             statut_libelle=STATUS_LABELS[r.status], source_document=r.source_document,
             source_reference=r.source_reference, source_page=r.source_page, assiette_reference=r.base_reference,
             interpretation=r.interpretation, note=r.note, nombre_taux=len(r.rates))
    if with_rates:
        d["taux_par_ligne"] = [dict(code=t.hs_code, code_imprime=t.printed_code, taux=t.rate_percent,
                                    valeur_imprimee=t.printed_value, designation=t.designation, liste=t.list_name,
                                    numero=t.list_number, page=t.pdf_page, dans_le_tarif=t.in_tariff, note=t.note)
                               for t in r.rates]
    return d


def list_rules(db: Session, at: date | None = None) -> list[dict]:
    q = select(FiscalRule).order_by(FiscalRule.flow, FiscalRule.calc_order, FiscalRule.code)
    if at is not None:
        q = q.where((FiscalRule.valid_from.is_(None)) | (FiscalRule.valid_from <= at),
                    (FiscalRule.valid_to.is_(None)) | (FiscalRule.valid_to >= at))
    return [_rule_out(r) for r in db.scalars(q)]


def get_rule(db: Session, code: str) -> dict:
    r = db.scalar(select(FiscalRule).where(FiscalRule.code == code))
    if r is None:
        raise AppError(404, "not_found", "Règle fiscale introuvable")
    return _rule_out(r, with_rates=True)


def list_regimes(db: Session) -> list[dict]:
    return [dict(code=r.code, libelle=r.label, groupe=r.group_label, base_juridique=r.legal_basis, statut=r.status)
            for r in db.scalars(select(CustomsRegime).order_by(CustomsRegime.code))]


def list_additional_codes(db: Session) -> list[dict]:
    return [dict(code=c.code, libelle=c.label, groupe=c.group_label, base_juridique=c.legal_basis, statut=c.status)
            for c in db.scalars(select(AdditionalCode).order_by(AdditionalCode.code))]


def list_regime_tax_sets(db: Session, regime: str | None = None) -> list[dict]:
    q = select(RegimeTaxSet).order_by(RegimeTaxSet.regime_code, RegimeTaxSet.additional_code)
    if regime:
        q = q.where(RegimeTaxSet.regime_code == regime)
    return [dict(regime=j.regime_code, code_additionnel=j.additional_code, libelle=j.label, texte=j.taxes_text,
                 nature=j.nature, composantes=j.components, base_juridique=j.legal_basis, statut=j.status,
                 statut_libelle=STATUS_LABELS[j.status]) for j in db.scalars(q)]


def dated_rates(db: Session, code: str, at: date) -> dict:
    """Taux applicables à une ligne tarifaire à une date : tarif, puis règles datées (notes circulaires)."""
    norm = normaliser_code(code)
    ref = ReferentielSQL(db)
    ligne = ref.ligne(norm) if norm else None
    if ligne is None:
        raise AppError(404, "not_found", "Ligne tarifaire introuvable")
    out = []
    for r in ref.regles():
        if r.sens == "declaration":
            continue
        if r.taux_source == "liste":
            taux = ref.taux_liste(r.code, ligne.code)
            if taux is None:
                continue
            valeur = f"{taux.normalize():f}%"
        elif r.taux_source == "tarif":
            valeur = ligne.valeurs.get(r.sigle)
            if valeur is None:
                continue
        else:
            continue
        en_vigueur = (r.debut is None or r.debut <= at) and (r.fin is None or at <= r.fin)
        out.append(dict(sigle=r.sigle, regle=r.code, valeur=valeur, debut=r.debut, fin=r.fin, priorite=r.priorite,
                        en_vigueur=en_vigueur, statut=r.statut, source=r.source, interpretation=r.interpretation))
    return dict(code=ligne.code, libelle=ligne.libelle, date=at, regles=out)


# ------------------------------------------------------------------------------------------------ simulations
def run_calculation(db: Session, user_id, entree: dict) -> dict:
    resultat = calculer(entree, ReferentielSQL(db))
    jour = date.fromisoformat(resultat["date"]) if resultat["date"] else date.today()
    c = Calculation(user_id=user_id, declaration_date=jour, input=entree, result=resultat,
                    status=resultat["statut"], referential=resultat["referentiel"][:64])
    db.add(c)
    db.flush()
    resultat = dict(resultat, id=c.id)
    return resultat


def get_calculation(db: Session, user_id, calc_id: int) -> dict:
    c = db.get(Calculation, calc_id)
    if c is None or c.user_id != user_id:
        raise AppError(404, "not_found", "Simulation introuvable")
    return dict(c.result, id=c.id, entree=c.input, cree_le=c.created_at)


def count_rules(db: Session) -> int:
    return db.scalar(select(func.count()).select_from(FiscalRule))
