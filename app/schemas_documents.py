"""Schémas des documents (devis pour l'instant)."""
from datetime import date
from decimal import Decimal
from typing import List, Optional

from pydantic import BaseModel, Field


# --- Données reçues ------------------------------------------------------
class LigneCreate(BaseModel):
    ref_article: str
    # Si absents : libellé et prix repris de l'article du catalogue
    libelle_ligne: Optional[str] = None
    pu_applique_ht: Optional[Decimal] = Field(default=None, ge=0)
    quantite: Decimal = Field(default=Decimal("1"), gt=0)
    nb_jours: Optional[int] = Field(default=None, gt=0)
    nb_personnes: Optional[int] = Field(default=None, gt=0)


class SectionCreate(BaseModel):
    titre_section: str
    lignes: List[LigneCreate] = Field(min_length=1)  # COMPRENDRE (1,N)


class DevisCreate(BaseModel):
    id_utilisateur: int  # ETABLIR (provisoire : viendra de la connexion)
    code_client: str  # CONCERNER
    id_adresse_facturation: int  # FACTURER A
    id_adresse_execution: Optional[int] = None  # EXECUTER A (facultative)
    code_taux: str  # APPLIQUER
    duree_validite_jours: int = Field(default=30, gt=0)
    taux_remise: Optional[Decimal] = Field(default=None, ge=0, le=100)
    montant_remise: Optional[Decimal] = Field(default=None, ge=0)
    exonere: bool = False
    motif_exoneration: Optional[str] = None
    sections: List[SectionCreate] = Field(min_length=1)


# --- Données renvoyées ---------------------------------------------------
class LigneRead(BaseModel):
    num_ligne: int
    libelle_ligne: str
    ref_article: str
    type_ligne: str  # "fourniture" ou "main_oeuvre"
    quantite: Decimal
    nb_jours: Optional[int] = None
    nb_personnes: Optional[int] = None
    pu_applique_ht: Decimal
    total_ligne_ht: Decimal


class SectionRead(BaseModel):
    num_section: int
    titre_section: str
    sous_total_ht: Decimal
    lignes: List[LigneRead]


class DevisRead(BaseModel):
    id_document: int
    numero: Optional[str] = None  # NULL tant que le devis est un brouillon
    type_document: str
    date_creation: date
    date_emission: Optional[date] = None
    statut: str
    id_utilisateur: int
    code_client: str
    id_adresse_facturation: int
    id_adresse_execution: Optional[int] = None
    code_taux: str
    taux_remise: Optional[Decimal] = None
    montant_remise: Optional[Decimal] = None
    exonere: bool
    motif_exoneration: Optional[str] = None
    duree_validite_jours: int
    sections: List[SectionRead]
    # Totaux calculés (non stockés : le MCD ne les prévoit pas)
    total_lignes_ht: Decimal
    remise: Decimal
    total_ht_net: Decimal
    taux_tva: Decimal
    montant_tva: Decimal
    total_ttc: Decimal
