"""Informations de l'entreprise (une seule fiche), utilisées sur les PDF."""
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, ConfigDict
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Entreprise

router = APIRouter()


class EntrepriseData(BaseModel):
    raison_sociale: str
    sigle: Optional[str] = None
    niu: Optional[str] = None
    rccm: Optional[str] = None
    coordonnees: Optional[str] = None
    banque_et_rib: Optional[str] = None
    conditions: Optional[str] = None
    # Chemins des fichiers image (le téléversement viendra plus tard)
    logo: Optional[str] = None
    cachet: Optional[str] = None
    signature: Optional[str] = None


class EntrepriseRead(EntrepriseData):
    model_config = ConfigDict(from_attributes=True)

    id_entreprise: int


@router.get("/entreprise", response_model=EntrepriseRead, tags=["Entreprise"])
def lire_entreprise(db: Session = Depends(get_db)):
    entreprise = db.query(Entreprise).first()
    if entreprise is None:
        raise HTTPException(
            status_code=404,
            detail="Entreprise non renseignée : utilisez PUT /entreprise",
        )
    return entreprise


@router.put("/entreprise", response_model=EntrepriseRead, tags=["Entreprise"])
def enregistrer_entreprise(donnees: EntrepriseData, db: Session = Depends(get_db)):
    """Crée la fiche si elle n'existe pas, sinon la remplace entièrement."""
    entreprise = db.query(Entreprise).first()
    if entreprise is None:
        entreprise = Entreprise(**donnees.model_dump())
        db.add(entreprise)
    else:
        for champ, valeur in donnees.model_dump().items():
            setattr(entreprise, champ, valeur)
    db.commit()
    db.refresh(entreprise)
    return entreprise
