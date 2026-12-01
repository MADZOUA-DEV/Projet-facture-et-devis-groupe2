"""Routes des factures : conversion d'un devis, émission, règlements.

Cycle de vie d'une facture :
    brouillon -> emise -> partiellement_payee -> payee

Une facture ne se supprime jamais (elle serait annulée par un avoir, à venir).
Règle appliquée pour l'instant : un devis ne peut être converti qu'une seule fois.
"""
from datetime import date, timedelta
from decimal import Decimal
from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Facture, Ligne, Reglement, Section, Utilisateur
from app.routes.documents import (
    _arrondir, _devis_ou_404, _numero_suivant, _refuser, _sections_presentees, _totaux,
)
from app.schemas_documents import SectionRead

router = APIRouter()


# --------------------------------------------------------------------------
# Schémas
# --------------------------------------------------------------------------
class ConversionDevis(BaseModel):
    id_utilisateur: int  # provisoire : viendra de la connexion
    delai_paiement_jours: int = Field(default=30, ge=0)


class ReglementCreate(BaseModel):
    date_reglement: Optional[date] = None  # aujourd'hui par défaut
    montant: Decimal = Field(gt=0)
    mode_paiement: str
    reference_paiement: Optional[str] = None


class ReglementRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    num_reglement: int
    date_reglement: date
    montant: Decimal
    mode_paiement: str
    reference_paiement: Optional[str] = None
    id_facture: int


class FactureRead(BaseModel):
    id_document: int
    numero: str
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
    date_echeance: Optional[date] = None
    id_devis: Optional[int] = None
    sections: List[SectionRead]
    total_lignes_ht: Decimal
    remise: Decimal
    total_ht_net: Decimal
    taux_tva: Decimal
    montant_tva: Decimal
    total_ttc: Decimal
    total_regle: Decimal
    reste_a_payer: Decimal


# --------------------------------------------------------------------------
# Utilitaires
# --------------------------------------------------------------------------
def _presenter_facture(facture) -> dict:
    totaux = _totaux(facture)
    total_regle = sum((r.montant for r in facture.reglements), Decimal("0"))
    return {
        "id_document": facture.id_document,
        "numero": facture.numero,
        "type_document": facture.type_document,
        "date_creation": facture.date_creation,
        "date_emission": facture.date_emission,
        "statut": facture.statut,
        "id_utilisateur": facture.id_utilisateur,
        "code_client": facture.code_client,
        "id_adresse_facturation": facture.id_adresse_facturation,
        "id_adresse_execution": facture.id_adresse_execution,
        "code_taux": facture.code_taux,
        "taux_remise": facture.taux_remise,
        "montant_remise": facture.montant_remise,
        "exonere": facture.exonere,
        "motif_exoneration": facture.motif_exoneration,
        "date_echeance": facture.date_echeance,
        "id_devis": facture.id_devis,
        "sections": _sections_presentees(facture),
        **totaux,
        "total_regle": _arrondir(total_regle),
        "reste_a_payer": _arrondir(totaux["total_ttc"] - total_regle),
    }


def _facture_ou_404(db: Session, id_document: int) -> Facture:
    facture = db.get(Facture, id_document)
    if facture is None:
        raise HTTPException(status_code=404, detail="Facture introuvable")
    return facture


# --------------------------------------------------------------------------
# Conversion devis -> facture
# --------------------------------------------------------------------------
@router.post(
    "/devis/{id_document}/convertir",
    response_model=FactureRead,
    status_code=201,
    tags=["Devis"],
)
def convertir_devis(id_document: int, donnees: ConversionDevis, db: Session = Depends(get_db)):
    """Crée une facture (brouillon) à partir d'un devis accepté."""
    devis = _devis_ou_404(db, id_document)
    if devis.statut != "accepte":
        raise HTTPException(
            status_code=409,
            detail=f"Seul un devis accepté peut être converti (statut actuel : « {devis.statut} »)",
        )
    if db.query(Facture).filter(Facture.id_devis == id_document).first() is not None:
        raise HTTPException(status_code=409, detail="Ce devis a déjà été converti en facture")

    utilisateur = db.get(Utilisateur, donnees.id_utilisateur)
    if utilisateur is None or not utilisateur.actif:
        _refuser("Utilisateur inconnu ou inactif")

    facture = Facture(
        numero=_numero_suivant(db, "FAC"),
        statut="brouillon",
        id_utilisateur=donnees.id_utilisateur,
        code_client=devis.code_client,
        id_adresse_facturation=devis.id_adresse_facturation,
        id_adresse_execution=devis.id_adresse_execution,
        code_taux=devis.code_taux,
        taux_remise=devis.taux_remise,
        montant_remise=devis.montant_remise,
        exonere=devis.exonere,
        motif_exoneration=devis.motif_exoneration,
        date_echeance=date.today() + timedelta(days=donnees.delai_paiement_jours),
        id_devis=devis.id_document,
    )
    for section_devis in devis.sections:
        section = Section(
            num_section=section_devis.num_section,
            titre_section=section_devis.titre_section,
        )
        for ligne_devis in section_devis.lignes:
            section.lignes.append(
                Ligne(
                    num_ligne=ligne_devis.num_ligne,
                    libelle_ligne=ligne_devis.libelle_ligne,
                    ref_article=ligne_devis.ref_article,
                    quantite=ligne_devis.quantite,
                    nb_jours=ligne_devis.nb_jours,
                    nb_personnes=ligne_devis.nb_personnes,
                    pu_applique_ht=ligne_devis.pu_applique_ht,
                )
            )
        facture.sections.append(section)

    db.add(facture)
    db.commit()
    db.refresh(facture)
    return _presenter_facture(facture)


# --------------------------------------------------------------------------
# Factures
# --------------------------------------------------------------------------
@router.get("/factures", response_model=List[FactureRead], tags=["Factures"])
def lister_factures(db: Session = Depends(get_db)):
    factures = db.query(Facture).order_by(Facture.id_document.desc()).all()
    return [_presenter_facture(f) for f in factures]


@router.get("/factures/{id_document}", response_model=FactureRead, tags=["Factures"])
def lire_facture(id_document: int, db: Session = Depends(get_db)):
    return _presenter_facture(_facture_ou_404(db, id_document))


@router.post("/factures/{id_document}/emettre", response_model=FactureRead, tags=["Factures"])
def emettre_facture(id_document: int, db: Session = Depends(get_db)):
    """Brouillon -> émise (fixe la date d'émission)."""
    facture = _facture_ou_404(db, id_document)
    if facture.statut != "brouillon":
        raise HTTPException(
            status_code=409,
            detail=f"Seul un brouillon peut être émis (statut actuel : « {facture.statut} »)",
        )
    facture.statut = "emise"
    facture.date_emission = date.today()
    db.commit()
    db.refresh(facture)
    return _presenter_facture(facture)


# --------------------------------------------------------------------------
# Règlements
# --------------------------------------------------------------------------
@router.get(
    "/factures/{id_document}/reglements",
    response_model=List[ReglementRead],
    tags=["Règlements"],
)
def lister_reglements(id_document: int, db: Session = Depends(get_db)):
    facture = _facture_ou_404(db, id_document)
    return sorted(facture.reglements, key=lambda r: r.num_reglement)


@router.post(
    "/factures/{id_document}/reglements",
    response_model=ReglementRead,
    status_code=201,
    tags=["Règlements"],
)
def enregistrer_reglement(id_document: int, donnees: ReglementCreate, db: Session = Depends(get_db)):
    facture = _facture_ou_404(db, id_document)
    if facture.statut not in ("emise", "partiellement_payee"):
        raise HTTPException(
            status_code=409,
            detail=f"Règlement impossible : la facture est « {facture.statut} »",
        )

    reste = _presenter_facture(facture)["reste_a_payer"]
    if _arrondir(donnees.montant) > reste:
        _refuser(f"Le montant dépasse le reste à payer ({reste})")

    reglement = Reglement(
        id_facture=id_document,
        date_reglement=donnees.date_reglement or date.today(),
        montant=donnees.montant,
        mode_paiement=donnees.mode_paiement,
        reference_paiement=donnees.reference_paiement,
    )
    db.add(reglement)
    db.flush()
    db.refresh(facture)  # recharge la liste des règlements

    reste_apres = _presenter_facture(facture)["reste_a_payer"]
    facture.statut = "payee" if reste_apres <= 0 else "partiellement_payee"
    db.commit()
    db.refresh(reglement)
    return reglement
