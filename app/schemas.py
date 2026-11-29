"""Schémas : format des données reçues et envoyées par l'API.

Pour chaque entité :
- XxxCreate : données attendues à la création
- XxxUpdate : données modifiables (tout est facultatif)
- XxxRead   : données renvoyées par l'API
"""
from datetime import date
from decimal import Decimal
from typing import Optional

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
