"""Consultation du journal d'audit (EF-17, RG-20) : qui a fait quoi, et quand.

Le journal est alimenté par des déclencheurs SQL (script 02) : chaque création,
modification, émission, annulation et suppression y est inscrite, avec
l'utilisateur à l'origine de l'action.
"""
from datetime import date, datetime
from typing import List, Optional

from fastapi import APIRouter, Depends, Query
from pydantic import BaseModel
from sqlalchemy import func
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Journal, Utilisateur

router = APIRouter()


class JournalRead(BaseModel):
    id_journal: int
    horodatage: datetime
    id_utilisateur: int
    login: str
    action: str
    table_cible: str
    id_cible: Optional[str] = None
    detail: Optional[str] = None


@router.get("/journal", response_model=List[JournalRead], tags=["Journal"])
def consulter_journal(
    id_utilisateur: Optional[int] = None,
    action: Optional[str] = None,
    table_cible: Optional[str] = None,
    depuis: Optional[date] = None,
    jusqu_a: Optional[date] = None,
    limite: int = Query(100, ge=1, le=1000),
    db: Session = Depends(get_db),
):
    requete = db.query(Journal, Utilisateur.login).join(
        Utilisateur, Utilisateur.id_utilisateur == Journal.id_utilisateur
    )
    if id_utilisateur is not None:
        requete = requete.filter(Journal.id_utilisateur == id_utilisateur)
    if action:
        requete = requete.filter(Journal.action == action)
    if table_cible:
        requete = requete.filter(Journal.table_cible == table_cible)
    if depuis:
        requete = requete.filter(func.date(Journal.horodatage) >= depuis)
    if jusqu_a:
        requete = requete.filter(func.date(Journal.horodatage) <= jusqu_a)
    lignes = requete.order_by(Journal.id_journal.desc()).limit(limite).all()
    return [
        {
            "id_journal": j.id_journal,
            "horodatage": j.horodatage,
            "id_utilisateur": j.id_utilisateur,
            "login": login,
            "action": j.action,
            "table_cible": j.table_cible,
            "id_cible": j.id_cible,
            "detail": j.detail,
        }
        for j, login in lignes
    ]
