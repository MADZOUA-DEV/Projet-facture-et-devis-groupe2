"""Routes des utilisateurs (minimum nécessaire pour établir des documents).

L'authentification (connexion) viendra plus tard : pour l'instant, ces routes
ne sont pas protégées.
"""
from typing import List

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Utilisateur
from app.securite import hacher_mot_de_passe

router = APIRouter()


class UtilisateurCreate(BaseModel):
    login: str
    nom_utilisateur: str
    mot_de_passe: str = Field(min_length=8)
    role: str = "utilisateur"


class UtilisateurRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id_utilisateur: int
    login: str
    nom_utilisateur: str
    role: str
    actif: bool


@router.post("/utilisateurs", response_model=UtilisateurRead, status_code=201, tags=["Utilisateurs"])
def creer_utilisateur(donnees: UtilisateurCreate, db: Session = Depends(get_db)):
    if db.query(Utilisateur).filter(Utilisateur.login == donnees.login).first() is not None:
        raise HTTPException(status_code=409, detail="Ce login existe déjà")
    utilisateur = Utilisateur(
        login=donnees.login,
        nom_utilisateur=donnees.nom_utilisateur,
        hash_mot_de_passe=hacher_mot_de_passe(donnees.mot_de_passe),
        role=donnees.role,
        actif=True,
    )
    db.add(utilisateur)
    db.commit()
    db.refresh(utilisateur)
    return utilisateur


@router.get("/utilisateurs", response_model=List[UtilisateurRead], tags=["Utilisateurs"])
def lister_utilisateurs(db: Session = Depends(get_db)):
    return db.query(Utilisateur).order_by(Utilisateur.id_utilisateur).all()
