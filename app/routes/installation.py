"""Premier lancement : informations de l'entreprise et création de l'administrateur.

Ces deux routes sont publiques (aucun compte n'existe encore au premier lancement),
mais POST /installation ne fonctionne qu'une seule fois : dès qu'un utilisateur
existe, elle répond 409. Un verrou PostgreSQL empêche deux envois simultanés de
créer deux administrateurs.
"""
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field, field_validator
from sqlalchemy import text
from sqlalchemy.orm import Session

from app.auth import DUREE_MINUTES, creer_jeton
from app.database import get_db
from app.models import Entreprise, Journal, Utilisateur
from app.routes.auth import Jeton
from app.securite import hacher_mot_de_passe

router = APIRouter(prefix="/installation", tags=["Installation"])

VERROU_INSTALLATION = 482001
CHAMPS_ENTREPRISE = ("raison_sociale", "sigle", "niu", "rccm", "coordonnees", "banque_et_rib", "conditions")


class Installation(BaseModel):
    # Entreprise
    raison_sociale: str = Field(min_length=1, max_length=200)
    sigle: Optional[str] = Field(default=None, max_length=50)
    niu: Optional[str] = Field(default=None, max_length=50)
    rccm: Optional[str] = Field(default=None, max_length=50)
    coordonnees: Optional[str] = None
    banque_et_rib: Optional[str] = None
    conditions: Optional[str] = None
    # Premier compte administrateur
    login: str = Field(min_length=3, max_length=50)
    nom_utilisateur: str = Field(min_length=1, max_length=100)
    mot_de_passe: str = Field(min_length=8, max_length=200)

    @field_validator("sigle", "niu", "rccm", "coordonnees", "banque_et_rib", "conditions", mode="before")
    @classmethod
    def _vide_devient_absent(cls, v):
        if isinstance(v, str):
            v = v.strip()
        return v or None

    @field_validator("raison_sociale", "login", "nom_utilisateur", mode="before")
    @classmethod
    def _retirer_espaces(cls, v):
        return v.strip() if isinstance(v, str) else v


@router.get("/etat")
def etat_installation(db: Session = Depends(get_db)):
    """Indique si l'installation est terminée (au moins un utilisateur existe)."""
    return {"installe": db.query(Utilisateur.id_utilisateur).first() is not None}


@router.post("", response_model=Jeton, status_code=201)
def installer(donnees: Installation, db: Session = Depends(get_db)):
    """Enregistre l'entreprise, crée l'administrateur et le connecte."""
    # Verrou tenu jusqu'à la fin de la transaction : un second envoi attend, puis voit l'administrateur
    db.execute(text("SELECT pg_advisory_xact_lock(:cle)"), {"cle": VERROU_INSTALLATION})
    if db.query(Utilisateur.id_utilisateur).first() is not None:
        raise HTTPException(status_code=409, detail="L'installation est déjà terminée : connectez-vous.")

    valeurs = {c: getattr(donnees, c) for c in CHAMPS_ENTREPRISE}
    entreprise = db.query(Entreprise).first()
    if entreprise is None:
        db.add(Entreprise(**valeurs))
    else:
        for champ, valeur in valeurs.items():
            # Les conditions par défaut de l'installation sont conservées si rien n'est saisi
            if champ == "conditions" and valeur is None:
                continue
            setattr(entreprise, champ, valeur)

    admin = Utilisateur(
        login=donnees.login,
        nom_utilisateur=donnees.nom_utilisateur,
        hash_mot_de_passe=hacher_mot_de_passe(donnees.mot_de_passe),
        role="administrateur",
        actif=True,
    )
    db.add(admin)
    db.flush()  # attribue l'identifiant de l'administrateur
    db.add(Journal(
        id_utilisateur=admin.id_utilisateur,
        action="installation",
        table_cible="utilisateurs",
        id_cible=str(admin.id_utilisateur),
        detail="Installation initiale : entreprise renseignée et administrateur créé",
    ))
    db.commit()
    return {
        "access_token": creer_jeton(admin),
        "token_type": "bearer",
        "expire_dans_secondes": DUREE_MINUTES * 60,
        "utilisateur": admin,
    }
