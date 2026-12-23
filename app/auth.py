"""Authentification par jeton JWT et contrôle d'accès (EF-14, RG-19, RG-20).

Fonctionnement :
- POST /auth/login vérifie l'identifiant et le mot de passe et renvoie un jeton ;
- chaque autre requête doit porter l'en-tête  Authorization: Bearer <jeton> ;
- la dépendance verifier_acces, appliquée à toute l'application, identifie
  l'utilisateur, vérifie son rôle avec la matrice app/droits.py et communique son
  identifiant à la base (réglage app.id_utilisateur), ce qui permet aux
  déclencheurs SQL d'alimenter le journal d'audit (RG-20).
"""
import os
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Optional

import jwt
from dotenv import load_dotenv
from fastapi import Depends, HTTPException, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import text
from sqlalchemy.orm import Session

from app.database import get_db
from app.droits import autorise
from app.models import Utilisateur

load_dotenv(Path(__file__).resolve().parent.parent / ".env")

SECRET_KEY = os.getenv("SECRET_KEY")
if not SECRET_KEY or len(SECRET_KEY) < 32:
    raise RuntimeError(
        "SECRET_KEY est absent ou trop court (32 caractères minimum) : ajoutez-le au fichier .env."
    )
ALGORITHME = "HS256"
DUREE_MINUTES = int(os.getenv("ACCESS_TOKEN_MINUTES", "480"))

# Seules ces requêtes sont accessibles sans jeton
PUBLIC = {
    ("POST", "/auth/login"), ("GET", "/"),
    # Premier lancement : POST /installation refuse tout dès qu'un utilisateur existe
    ("GET", "/installation/etat"), ("POST", "/installation"),
}

schema_bearer = HTTPBearer(
    auto_error=False,
    description="Collez ici le jeton obtenu avec POST /auth/login",
)


def creer_jeton(utilisateur: Utilisateur) -> str:
    maintenant = datetime.now(timezone.utc)
    charge = {
        "sub": str(utilisateur.id_utilisateur),
        "role": utilisateur.role,
        "iat": maintenant,
        "exp": maintenant + timedelta(minutes=DUREE_MINUTES),
    }
    return jwt.encode(charge, SECRET_KEY, algorithm=ALGORITHME)


def _non_authentifie(message: str = "Authentification requise") -> HTTPException:
    return HTTPException(status_code=401, detail=message, headers={"WWW-Authenticate": "Bearer"})


def verifier_acces(
    request: Request,
    identifiants: Optional[HTTPAuthorizationCredentials] = Depends(schema_bearer),
    db: Session = Depends(get_db),
):
    """Dépendance globale : identifie l'utilisateur puis contrôle son rôle."""
    if (request.method, request.url.path) in PUBLIC:
        return
    if identifiants is None:
        raise _non_authentifie()
    try:
        charge = jwt.decode(identifiants.credentials, SECRET_KEY, algorithms=[ALGORITHME])
    except jwt.ExpiredSignatureError:
        raise _non_authentifie("Session expirée : reconnectez-vous")
    except jwt.PyJWTError:
        raise _non_authentifie("Jeton invalide")
    try:
        id_utilisateur = int(charge["sub"])
    except (KeyError, ValueError):
        raise _non_authentifie("Jeton invalide")

    # Le compte est relu à chaque requête : un compte désactivé perd l'accès aussitôt
    utilisateur = db.get(Utilisateur, id_utilisateur)
    if utilisateur is None or not utilisateur.actif:
        raise _non_authentifie("Compte inconnu ou désactivé")

    # Journal d'audit : la base apprend qui agit (voir fn_journaliser dans le script 02)
    db.info["id_utilisateur"] = utilisateur.id_utilisateur
    db.execute(
        text("SELECT set_config('app.id_utilisateur', :uid, true)"),
        {"uid": str(utilisateur.id_utilisateur)},
    )

    if not autorise(request.method, request.url.path, utilisateur.role):
        raise HTTPException(
            status_code=403,
            detail=f"Action non autorisée pour le rôle « {utilisateur.role} »",
        )
    request.state.utilisateur = utilisateur


def utilisateur_courant(request: Request) -> Utilisateur:
    """L'utilisateur identifié par verifier_acces (à injecter dans les routes)."""
    return request.state.utilisateur
