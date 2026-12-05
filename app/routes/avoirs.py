"""Routes des avoirs (factures d'avoir) : annulation d'une facture émise.

RG-15 : une facture émise est immuable ; toute correction passe par un avoir qui
la référence. Ici, l'avoir est total : il reprend les lignes de la facture.
Cycle de vie : brouillon -> emis. À l'émission, la base attribue le numéro
AV-2026-0001 et place la facture d'origine « annulée par avoir ».
"""
from datetime import date
from decimal import Decimal
from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field
from sqlalchemy import text
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Avoir, Facture, Ligne, Section, Utilisateur
from app.routes.documents import _refuser, _sections_presentees, _totaux
from app.routes.factures import _facture_ou_404
from app.schemas_documents import SectionRead

router = APIRouter()


# --------------------------------------------------------------------------
# Schémas
# --------------------------------------------------------------------------
class AvoirCreate(BaseModel):
    id_utilisateur: int  # provisoire : viendra de la connexion
    motif_avoir: str = Field(min_length=3)


class AvoirRead(BaseModel):
    id_document: int
    numero: Optional[str] = None
    type_document: str
    date_creation: date
    date_emission: Optional[date] = None
    statut: str
    id_utilisateur: int
    code_client: str
    id_adresse_facturation: int
    id_adresse_execution: Optional[int] = None
    code_taux: str
    taux_remise: Optional[Decimal] = None
    montant_remise: Optional[Decimal] = None
    exonere: bool
    motif_exoneration: Optional[str] = None
    id_facture: int
    numero_facture: Optional[str] = None
    motif_avoir: str
    sections: List[SectionRead]
    total_lignes_ht: Decimal
    remise: Decimal
    total_ht_net: Decimal
    taux_tva: Decimal
    montant_tva: Decimal
    total_ttc: Decimal


# --------------------------------------------------------------------------
# Utilitaires
# --------------------------------------------------------------------------
def _presenter_avoir(db: Session, avoir) -> dict:
    facture = db.get(Facture, avoir.id_facture)
    return {
        "id_document": avoir.id_document,
        "numero": avoir.numero,
        "type_document": avoir.type_document,
        "date_creation": avoir.date_creation,
        "date_emission": avoir.date_emission,
        "statut": avoir.statut,
        "id_utilisateur": avoir.id_utilisateur,
        "code_client": avoir.code_client,
        "id_adresse_facturation": avoir.id_adresse_facturation,
        "id_adresse_execution": avoir.id_adresse_execution,
        "code_taux": avoir.code_taux,
        "taux_remise": avoir.taux_remise,
        "montant_remise": avoir.montant_remise,
        "exonere": avoir.exonere,
        "motif_exoneration": avoir.motif_exoneration,
        "id_facture": avoir.id_facture,
        "numero_facture": facture.numero if facture else None,
        "motif_avoir": avoir.motif_avoir,
        "sections": _sections_presentees(avoir),
        **_totaux(avoir),
    }


def _avoir_ou_404(db: Session, id_document: int) -> Avoir:
    avoir = db.get(Avoir, id_document)
    if avoir is None:
        raise HTTPException(status_code=404, detail="Avoir introuvable")
    return avoir


# --------------------------------------------------------------------------
# Routes
# --------------------------------------------------------------------------
@router.post(
    "/factures/{id_document}/avoir",
    response_model=AvoirRead,
    status_code=201,
    tags=["Avoirs"],
)
def creer_avoir(id_document: int, donnees: AvoirCreate, db: Session = Depends(get_db)):
    """Crée un avoir (brouillon) qui annule en totalité une facture émise."""
    facture = _facture_ou_404(db, id_document)
    if facture.statut not in ("emise", "partiellement_payee", "payee"):
        raise HTTPException(
            status_code=409,
            detail=f"Un avoir ne peut corriger qu'une facture émise (statut actuel : « {facture.statut} »)",
        )
    if db.query(Avoir).filter(Avoir.id_facture == id_document).first() is not None:
        raise HTTPException(status_code=409, detail="Cette facture a déjà un avoir")

    utilisateur = db.get(Utilisateur, donnees.id_utilisateur)
    if utilisateur is None or not utilisateur.actif:
        _refuser("Utilisateur inconnu ou inactif")

    avoir = Avoir(
        statut="brouillon",
        id_utilisateur=donnees.id_utilisateur,
        code_client=facture.code_client,
        id_adresse_facturation=facture.id_adresse_facturation,
        id_adresse_execution=facture.id_adresse_execution,
        code_taux=facture.code_taux,
        taux_remise=facture.taux_remise,
        montant_remise=facture.montant_remise,
        exonere=facture.exonere,
        motif_exoneration=facture.motif_exoneration,
        motif_avoir=donnees.motif_avoir,
        id_facture=facture.id_document,
    )
    for section_facture in facture.sections:
        section = Section(
            num_section=section_facture.num_section,
            titre_section=section_facture.titre_section,
        )
        for ligne in section_facture.lignes:
            section.lignes.append(
                Ligne(
                    num_ligne=ligne.num_ligne,
                    libelle_ligne=ligne.libelle_ligne,
                    ref_article=ligne.ref_article,
                    quantite=ligne.quantite,
                    nb_jours=ligne.nb_jours,
                    nb_personnes=ligne.nb_personnes,
                    pu_applique_ht=ligne.pu_applique_ht,
                )
            )
        avoir.sections.append(section)

    db.add(avoir)
    db.commit()
    db.refresh(avoir)
    return _presenter_avoir(db, avoir)


@router.get("/avoirs", response_model=List[AvoirRead], tags=["Avoirs"])
def lister_avoirs(db: Session = Depends(get_db)):
    avoirs = db.query(Avoir).order_by(Avoir.id_document.desc()).all()
    return [_presenter_avoir(db, a) for a in avoirs]


@router.get("/avoirs/{id_document}", response_model=AvoirRead, tags=["Avoirs"])
def lire_avoir(id_document: int, db: Session = Depends(get_db)):
    return _presenter_avoir(db, _avoir_ou_404(db, id_document))


@router.post("/avoirs/{id_document}/emettre", response_model=AvoirRead, tags=["Avoirs"])
def emettre_avoir(id_document: int, db: Session = Depends(get_db)):
    """Brouillon -> émis : numéro AV-AAAA-NNNN, et la facture est annulée par avoir."""
    _avoir_ou_404(db, id_document)
    db.execute(text("SELECT emettre_document(:id)"), {"id": id_document})
    db.commit()
    avoir = _avoir_ou_404(db, id_document)
    db.refresh(avoir)
    return _presenter_avoir(db, avoir)


@router.delete("/avoirs/{id_document}", status_code=204, tags=["Avoirs"])
def supprimer_avoir(id_document: int, db: Session = Depends(get_db)):
    """Seul un brouillon d'avoir (sans numéro) peut être supprimé."""
    avoir = _avoir_ou_404(db, id_document)
    if avoir.statut != "brouillon":
        raise HTTPException(status_code=409, detail="Seul un brouillon d'avoir peut être supprimé")
    db.delete(avoir)
    db.commit()
