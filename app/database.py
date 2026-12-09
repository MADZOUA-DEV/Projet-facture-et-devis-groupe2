"""Connexion à PostgreSQL, le SGBD imposé par le cahier des charges (EBD-01).

L'adresse de la base est lue dans le fichier .env (jamais écrite dans le code) :
    DATABASE_URL=postgresql+psycopg2://utilisateur:motdepasse@localhost:5432/factures_devis
"""
import os
from pathlib import Path

from dotenv import load_dotenv
from sqlalchemy import create_engine, event, text
from sqlalchemy.orm import sessionmaker

from app.models import Base

load_dotenv(Path(__file__).resolve().parent.parent / ".env")

DATABASE_URL = os.getenv("DATABASE_URL")
if not DATABASE_URL:
    raise RuntimeError(
        "DATABASE_URL est absent : créez le fichier .env à la racine du projet "
        "(modèle : .env.example)."
    )

engine = create_engine(DATABASE_URL, pool_pre_ping=True)
SessionLocal = sessionmaker(bind=engine, autoflush=False)


@event.listens_for(SessionLocal, "after_begin")
def _transmettre_utilisateur(session, transaction, connection):
    """À chaque nouvelle transaction, indique à PostgreSQL qui agit : les déclencheurs
    du journal d'audit (script 02) lisent ce réglage."""
    id_utilisateur = session.info.get("id_utilisateur")
    if id_utilisateur is not None:
        connection.execute(
            text("SELECT set_config('app.id_utilisateur', :uid, true)"),
            {"uid": str(id_utilisateur)},
        )


def creer_tables() -> None:
    """Crée les tables décrites dans models.py (provisoire : elles seront bientôt
    créées par le script 01_schema.sql)."""
    Base.metadata.create_all(bind=engine)


def get_db():
    """Session de base de données, à injecter dans les routes FastAPI."""
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
