"""Point d'entrée de l'API : on lance le serveur avec
    python -m uvicorn app.main:app --reload
"""
import os
from pathlib import Path

from fastapi import Depends, FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from fastapi.responses import JSONResponse
from sqlalchemy.exc import DBAPIError

from app.auth import verifier_acces
from app.routes import (
    auth, avoirs, clients, documents, entreprise, exports, factures, journal, pdf, references,
    tableau_de_bord, utilisateurs,installation,
)

# Toute l'application exige un jeton valide (sauf /auth/login et /) : voir app/auth.py
app = FastAPI(title="Factures et devis", version="0.6.0", dependencies=[Depends(verifier_acces)])

# Adresses des interfaces autorisées à appeler l'API depuis un navigateur
origines = [o.strip() for o in os.getenv("CORS_ORIGINS", "http://localhost:5173,http://localhost:3000").split(",") if o.strip()]
app.add_middleware(
    CORSMiddleware,
    allow_origins=origines,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(auth.router)
app.include_router(installation.router)
app.include_router(references.router)
app.include_router(clients.router)
app.include_router(utilisateurs.router)
app.include_router(documents.router)
app.include_router(factures.router)
app.include_router(avoirs.router)
app.include_router(entreprise.router)
app.include_router(pdf.router)
app.include_router(journal.router)
app.include_router(tableau_de_bord.router)
app.include_router(exports.router)


@app.exception_handler(DBAPIError)
async def erreur_base_de_donnees(request: Request, exc: DBAPIError):
    """Les règles sont contrôlées par PostgreSQL (EBD-03) : on traduit son refus
    en une réponse claire, avec le nom de la contrainte violée."""
    diag = getattr(exc.orig, "diag", None)
    code = getattr(exc.orig, "pgcode", None)
    contrainte = getattr(diag, "constraint_name", None)
    message = getattr(diag, "message_primary", None)

    if code == "23514":  # CHECK
        statut, detail = 422, f"Valeur refusée par la base (contrainte {contrainte})"
    elif code == "23502":  # NOT NULL
        statut, detail = 422, f"Valeur obligatoire manquante : {getattr(diag, 'column_name', '')}"
    elif code == "23505":  # UNIQUE
        statut, detail = 409, f"Doublon refusé par la base (contrainte {contrainte})"
    elif code == "23503":  # FOREIGN KEY
        statut, detail = 409, f"Référence invalide ou élément encore utilisé (contrainte {contrainte})"
    elif code == "P0001":  # RAISE EXCEPTION d'un déclencheur ou d'une fonction
        statut, detail = 409, message or "Opération refusée par la base"
    else:
        statut, detail = 500, "Erreur de base de données"
    return JSONResponse(status_code=statut, content={"detail": detail})


@app.get("/", tags=["Accueil"])
def accueil():
    return {"message": "Le back end fonctionne"}


# Interface web (HTML/CSS/JavaScript) servie par le même serveur : http://127.0.0.1:8000/interface/
# Les fichiers sont publics (ils ne contiennent aucune donnée) ; les données, elles, exigent le jeton.
DOSSIER_INTERFACE = Path(__file__).resolve().parent.parent / "frontend"
if DOSSIER_INTERFACE.is_dir():
    app.mount("/interface", StaticFiles(directory=str(DOSSIER_INTERFACE), html=True), name="interface")
