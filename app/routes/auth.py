"""Connexion des utilisateurs."""
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy.orm import Session

from app.auth import DUREE_MINUTES, creer_jeton, utilisateur_courant
from app.database import get_db
from app.models import Journal, Utilisateur
from app.securite import hacher_mot_de_passe, verifier_mot_de_passe

router = APIRouter(prefix="/auth", tags=["Authentification"])

# Empreinte factice : on calcule toujours une vérification, même pour un identifiant
# inconnu, afin de ne pas révéler quels identifiants existent.
_EMPREINTE_FACTICE = hacher_mot_de_passe("mot-de-passe-factice")


class Connexion(BaseModel):
    login: str
    mot_de_passe: str


class UtilisateurConnecte(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id_utilisateur: int
    login: str
    nom_utilisateur: str
    role: str


class Jeton(BaseModel):
    access_token: str
    token_type: str = "bearer"
    expire_dans_secondes: int
    utilisateur: UtilisateurConnecte


class ChangementMotDePasse(BaseModel):
    ancien_mot_de_passe: str
    nouveau_mot_de_passe: str = Field(min_length=8)


@router.post("/login", response_model=Jeton)
def connexion(donnees: Connexion, db: Session = Depends(get_db)):
    """Renvoie un jeton à coller dans le bouton « Authorize » de /docs."""
    utilisateur = db.query(Utilisateur).filter(Utilisateur.login == donnees.login).first()
    empreinte = utilisateur.hash_mot_de_passe if utilisateur else _EMPREINTE_FACTICE
    mot_de_passe_valide = verifier_mot_de_passe(donnees.mot_de_passe, empreinte)
    if utilisateur is None or not mot_de_passe_valide or not utilisateur.actif:
        raise HTTPException(status_code=401, detail="Identifiant ou mot de passe incorrect")

    db.add(Journal(
        id_utilisateur=utilisateur.id_utilisateur,
        action="connexion",
        table_cible="utilisateurs",
        id_cible=str(utilisateur.id_utilisateur),
        detail="Connexion réussie",
    ))
    db.commit()
    return {
        "access_token": creer_jeton(utilisateur),
        "token_type": "bearer",
        "expire_dans_secondes": DUREE_MINUTES * 60,
        "utilisateur": utilisateur,
    }


@router.get("/moi", response_model=UtilisateurConnecte)
def moi(utilisateur: Utilisateur = Depends(utilisateur_courant)):
    """L'utilisateur correspondant au jeton."""
    return utilisateur


@router.post("/mot-de-passe", status_code=204)
def changer_mot_de_passe(
    donnees: ChangementMotDePasse,
    db: Session = Depends(get_db),
    utilisateur: Utilisateur = Depends(utilisateur_courant),
):
    """Change le mot de passe de l'utilisateur connecté."""
    if not verifier_mot_de_passe(donnees.ancien_mot_de_passe, utilisateur.hash_mot_de_passe):
        raise HTTPException(status_code=422, detail="L'ancien mot de passe est incorrect")
    utilisateur.hash_mot_de_passe = hacher_mot_de_passe(donnees.nouveau_mot_de_passe)
    db.commit()
