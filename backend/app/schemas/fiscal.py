"""Entrées du calculateur (module 09). Montants en décimal (jamais en flottant binaire)."""
import datetime as dt
from decimal import Decimal

from pydantic import BaseModel, Field


class ArticleIn(BaseModel):
    code: str = Field(max_length=32, description="Code tarifaire, ex. 1902.11.00.00")
    designation: str | None = Field(None, max_length=300)
    regime: str = Field("4000", pattern=r"^\d{4}$", description="Régime douanier (arrêté A/2020/517, annexe A)")
    code_additionnel: str = Field("000", pattern=r"^\d{3}$", description="Code additionnel (annexe B)")
    origine: str | None = Field(None, max_length=3)
    provenance: str | None = Field(None, max_length=3)
    incoterm: str | None = Field(None, max_length=3)
    devise: str = Field("GNF", pattern=r"^[A-Za-z]{3}$")
    fob: Decimal = Field(ge=0, max_digits=24, decimal_places=6)
    fret: Decimal | None = Field(None, ge=0, max_digits=24, decimal_places=6)
    assurance: Decimal | None = Field(None, ge=0, max_digits=24, decimal_places=6)
    autres_frais: Decimal | None = Field(None, ge=0, max_digits=24, decimal_places=6)
    quantite: Decimal | None = Field(None, ge=0, max_digits=24, decimal_places=6)
    poids_brut: Decimal | None = Field(None, ge=0, max_digits=24, decimal_places=6)
    poids_net: Decimal | None = Field(None, ge=0, max_digits=24, decimal_places=6, description="En kilogrammes")


class CalculationIn(BaseModel):
    date: dt.date = Field(description="Date de la déclaration : les règles en vigueur à cette date sont appliquées")
    taux_de_change: dict[str, Decimal] = Field(default_factory=dict,
                                               description="GNF pour une unité de devise (taux BCRG, art. 38 du Code)")
    articles: list[ArticleIn] = Field(min_length=1, max_length=100)

    def moteur(self) -> dict:
        """Entrée du moteur : décimaux écrits en texte, pour un enregistrement et un recalcul exacts."""
        return self.model_dump(mode="json")
