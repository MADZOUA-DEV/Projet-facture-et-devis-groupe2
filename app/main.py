"""Point d'entrée de l'API : on lance le serveur avec
    python -m uvicorn app.main:app --reload
"""
from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse
from sqlalchemy.exc import DBAPIError

from app.routes import (
    avoirs, clients, documents, entreprise, factures, pdf, references, utilisateurs,
)

app = FastAPI(title="Factures et devis", version="0.2.0")

app.include_router(references.router)
app.include_router(clients.router)
app.include_router(utilisateurs.router)
app.include_router(documents.router)
app.include_router(factures.router)
app.include_router(avoirs.router)
app.include_router(entreprise.router)
app.include_router(pdf.router)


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
    elif code == "P0001":  # RAISE EXCEPTION d'un déclencheur
        statut, detail = 409, message or "Opération refusée par la base"
    else:
        statut, detail = 500, "Erreur de base de données"
    return JSONResponse(status_code=statut, content={"detail": detail})


@app.get("/", tags=["Accueil"])
def accueil():
    return {"message": "Le back end fonctionne"}
