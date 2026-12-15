"""Gestion des utilisateurs (réservée à l'administrateur, voir app/droits.py)."""
from typing import List, Literal, Optional

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy.orm import Session

from app.auth import utilisateur_courant
from app.database import get_db
from app.models import Utilisateur
from app.securite import hacher_mot_de_passe

router = APIRouter()

Role = Literal["administrateur", "commercial", "comptable"]


class UtilisateurCreate(BaseModel):
    login: str = Field(min_length=3, max_length=50)
    nom_utilisateur: str
    mot_de_passe: str = Field(min_length=8)
    role: Role = "commercial"


class UtilisateurUpdate(BaseModel):
    nom_utilisateur: Optional[str] = None
    role: Optional[Role] = None
    actif: Optional[bool] = None
    mot_de_passe: Optional[str] = Field(default=None, min_length=8)


class UtilisateurRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id_utilisateur: int
    login: str
    nom_utilisateur: str
    role: str
    actif: bool


def _trouver(db: Session, id_utilisateur: int) -> Utilisateur:
    utilisateur = db.get(Utilisateur, id_utilisateur)
    if utilisateur is None:
        raise HTTPException(status_code=404, detail="Utilisateur introuvable")
    return utilisateur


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


@router.get("/utilisateurs/{id_utilisateur}", response_model=UtilisateurRead, tags=["Utilisateurs"])
def lire_utilisateur(id_utilisateur: int, db: Session = Depends(get_db)):
    return _trouver(db, id_utilisateur)


@router.put("/utilisateurs/{id_utilisateur}", response_model=UtilisateurRead, tags=["Utilisateurs"])
def modifier_utilisateur(
    id_utilisateur: int,
    donnees: UtilisateurUpdate,
    db: Session = Depends(get_db),
    courant: Utilisateur = Depends(utilisateur_courant),
):
    """Modifie le nom, le rôle, l'état (actif) ou réinitialise le mot de passe.
    Il n'y a pas de suppression : on désactive le compte (l'historique est conservé)."""
    utilisateur = _trouver(db, id_utilisateur)
    if utilisateur.id_utilisateur == courant.id_utilisateur:
        if donnees.actif is False or (donnees.role is not None and donnees.role != "administrateur"):
            raise HTTPException(
                status_code=409,
                detail="Vous ne pouvez ni désactiver votre compte ni retirer votre rôle d'administrateur",
            )
    if donnees.nom_utilisateur is not None:
        utilisateur.nom_utilisateur = donnees.nom_utilisateur
    if donnees.role is not None:
        utilisateur.role = donnees.role
    if donnees.actif is not None:
        utilisateur.actif = donnees.actif
    if donnees.mot_de_passe is not None:
        utilisateur.hash_mot_de_passe = hacher_mot_de_passe(donnees.mot_de_passe)
    db.commit()
    db.refresh(utilisateur)
    return utilisateur
