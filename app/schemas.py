"""Schémas : format des données reçues et envoyées par l'API.

Pour chaque entité :
- XxxCreate : données attendues à la création
- XxxUpdate : données modifiables (tout est facultatif)
- XxxRead   : données renvoyées par l'API
"""
from datetime import date
from decimal import Decimal
from typing import List, Optional

from pydantic import BaseModel, ConfigDict


# --- Famille -------------------------------------------------------------
class FamilleCreate(BaseModel):
    code_famille: str
    libelle_famille: str


class FamilleUpdate(BaseModel):
    libelle_famille: Optional[str] = None


class FamilleRead(FamilleCreate):
    model_config = ConfigDict(from_attributes=True)


# --- Unité ---------------------------------------------------------------
class UniteCreate(BaseModel):
    code_unite: str
    libelle_unite: str


class UniteUpdate(BaseModel):
    libelle_unite: Optional[str] = None


class UniteRead(UniteCreate):
    model_config = ConfigDict(from_attributes=True)


# --- Taux de TVA ---------------------------------------------------------
class TauxTVACreate(BaseModel):
    code_taux: str
    libelle_taux: str
    taux: Decimal
    date_effet: date


class TauxTVAUpdate(BaseModel):
    libelle_taux: Optional[str] = None
    taux: Optional[Decimal] = None
    date_effet: Optional[date] = None


class TauxTVARead(TauxTVACreate):
    model_config = ConfigDict(from_attributes=True)


# --- Article -------------------------------------------------------------
class ArticleCreate(BaseModel):
    ref_article: str
    designation: str
    nature_article: str
    prix_catalogue_ht: Decimal
    code_unite: str
    code_famille: str


class ArticleUpdate(BaseModel):
    designation: Optional[str] = None
    nature_article: Optional[str] = None
    prix_catalogue_ht: Optional[Decimal] = None
    code_unite: Optional[str] = None
    code_famille: Optional[str] = None


class ArticleRead(ArticleCreate):
    model_config = ConfigDict(from_attributes=True)


# --- Adresse -------------------------------------------------------------
class AdresseCreate(BaseModel):
    nature_adresse: str
    rue: Optional[str] = None
    quartier: Optional[str] = None
    ville: Optional[str] = None
    boite_postale: Optional[str] = None


class AdresseUpdate(BaseModel):
    nature_adresse: Optional[str] = None
    rue: Optional[str] = None
    quartier: Optional[str] = None
    ville: Optional[str] = None
    boite_postale: Optional[str] = None


class AdresseRead(AdresseCreate):
    model_config = ConfigDict(from_attributes=True)

    id_adresse: int
    code_client: str


# --- Client --------------------------------------------------------------
class ClientCreate(BaseModel):
    code_client: str
    type_client: str
    nom_client: str
    niu_client: Optional[str] = None
    telephone: Optional[str] = None
    email: Optional[str] = None
    # MCD : un client possède au moins une adresse (1,N) => on la fournit à la création
    adresse: AdresseCreate


class ClientUpdate(BaseModel):
    type_client: Optional[str] = None
    nom_client: Optional[str] = None
    niu_client: Optional[str] = None
    telephone: Optional[str] = None
    email: Optional[str] = None
    archive: Optional[bool] = None


class ClientRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    code_client: str
    type_client: str
    nom_client: str
    niu_client: Optional[str] = None
    telephone: Optional[str] = None
    email: Optional[str] = None
    archive: bool
    adresses: List[AdresseRead] = []
