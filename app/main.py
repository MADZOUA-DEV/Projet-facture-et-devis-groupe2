"""Point d'entrée de l'API : on lance le serveur avec
    python -m uvicorn app.main:app --reload
"""
from contextlib import asynccontextmanager

from fastapi import FastAPI

from app.database import creer_tables
from app.routes import clients, documents, entreprise, factures, pdf, references, utilisateurs


@asynccontextmanager
async def lifespan(app: FastAPI):
    # Au démarrage du serveur : crée les tables si elles n'existent pas
    creer_tables()
    yield


app = FastAPI(title="Factures et devis", version="0.1.0", lifespan=lifespan)

app.include_router(references.router)
app.include_router(clients.router)
app.include_router(utilisateurs.router)
app.include_router(documents.router)
app.include_router(factures.router)
app.include_router(entreprise.router)
app.include_router(pdf.router)


@app.get("/", tags=["Accueil"])
def accueil():
    return {"message": "Le back end fonctionne"}
