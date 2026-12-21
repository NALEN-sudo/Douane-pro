"""Données dont le moteur de calcul a besoin, quelle que soit leur origine (base PostgreSQL du serveur,
paquet hors connexion du client, référentiel de démonstration des tests)."""
from dataclasses import dataclass, field
from datetime import date
from decimal import Decimal
from typing import Protocol


@dataclass(frozen=True)
class Ligne:
    """Ligne tarifaire : valeurs imprimées par sigle (« 20 », « 2% », « ex », « 334 »)."""
    code: str
    libelle: str
    unite: str | None
    valeurs: dict[str, str]


@dataclass(frozen=True)
class Regle:
    code: str
    sigle: str
    libelle: str
    sens: str                 # entree | sortie | declaration
    type: str                 # ad_valorem | specifique_poids | specifique_quantite | forfait_declaration
    taux_source: str          # tarif | liste | regle | regime_fiscal
    taux: Decimal | None
    montant: Decimal | None
    assiette: str             # valeur_douane | valeur_douane_plus_droits | fob | poids_net_tonnes | quantite | declaration | inconnue
    ordre: int
    debut: date | None
    fin: date | None
    priorite: int
    statut: str
    source: str
    assiette_reference: str | None = None
    interpretation: str | None = None


@dataclass(frozen=True)
class RegimeFiscal:
    regime: str
    code_additionnel: str
    libelle: str
    texte: str | None
    nature: str               # droit_commun | franchise | liste | particulier | inconnue
    composantes: list[dict] = field(default_factory=list)
    base_juridique: str | None = None
    statut: str = "a_verifier"


class Referentiel(Protocol):
    version: str

    def ligne(self, code: str) -> Ligne | None: ...

    def regles(self) -> list[Regle]: ...

    def taux_liste(self, regle: str, code: str) -> Decimal | None: ...

    def regime_fiscal(self, regime: str, code_additionnel: str) -> RegimeFiscal | None: ...

    def libelle_sigle(self, sigle: str) -> str | None: ...


def normaliser_code(saisie: str) -> str | None:
    """« 0101210000 », « 0101 21 00 00 », « 0101.21.00.00 » → « 0101.21.00.00 »."""
    chiffres = "".join(c for c in str(saisie) if c.isdigit())
    if len(chiffres) != 10:
        return None
    return f"{chiffres[:4]}.{chiffres[4:6]}.{chiffres[6:8]}.{chiffres[8:]}"


class ReferentielMemoire:
    """Référentiel construit en mémoire (tests et règles de démonstration)."""

    def __init__(self, version: str, lignes: list[Ligne], regles: list[Regle], listes: dict[str, dict[str, Decimal]],
                 regimes: list[RegimeFiscal], sigles: dict[str, str] | None = None):
        self.version = version
        self._lignes = {l.code: l for l in lignes}
        self._regles = list(regles)
        self._listes = listes
        self._regimes = {(r.regime, r.code_additionnel): r for r in regimes}
        self._sigles = sigles or {}

    def ligne(self, code: str) -> Ligne | None:
        return self._lignes.get(code)

    def regles(self) -> list[Regle]:
        return self._regles

    def taux_liste(self, regle: str, code: str) -> Decimal | None:
        return self._listes.get(regle, {}).get(code)

    def regime_fiscal(self, regime: str, code_additionnel: str) -> RegimeFiscal | None:
        return self._regimes.get((regime, code_additionnel))

    def libelle_sigle(self, sigle: str) -> str | None:
        return self._sigles.get(sigle)
