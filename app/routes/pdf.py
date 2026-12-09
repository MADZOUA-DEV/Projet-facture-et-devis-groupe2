"""Routes de génération des PDF (devis et factures imprimables)."""
from fastapi import APIRouter, Depends, HTTPException
from fastapi.responses import Response
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Adresse, Client, Entreprise
from app.pdf import generer_pdf
from app.routes.avoirs import _avoir_ou_404, _presenter_avoir
from app.routes.documents import _devis_ou_404, _presenter
from app.routes.factures import _facture_ou_404, _presenter_facture

router = APIRouter()

CHAMPS_ENTREPRISE = (
    "raison_sociale", "sigle", "niu", "rccm", "coordonnees",
    "banque_et_rib", "conditions", "logo", "cachet", "signature",
)
CHAMPS_CLIENT = ("nom_client", "type_client", "niu_client", "telephone", "email")
CHAMPS_ADRESSE = ("rue", "quartier", "ville", "boite_postale")


def _extraire(objet, champs) -> dict:
    return {champ: getattr(objet, champ) for champ in champs}


def _reponse_pdf(db: Session, type_document: str, document, donnees: dict) -> Response:
    entreprise = db.query(Entreprise).first()
    if entreprise is None:
        raise HTTPException(
            status_code=409,
            detail="Renseignez d'abord l'entreprise avec PUT /entreprise",
        )
    client = db.get(Client, document.code_client)
    adresse = db.get(Adresse, document.id_adresse_facturation)
    contenu = generer_pdf(
        type_document,
        donnees,
        _extraire(entreprise, CHAMPS_ENTREPRISE),
        _extraire(client, CHAMPS_CLIENT),
        _extraire(adresse, CHAMPS_ADRESSE),
    )
    return Response(
        content=contenu,
        media_type="application/pdf",
        headers={"Content-Disposition": f'inline; filename="{document.numero or "brouillon-" + str(document.id_document)}.pdf"'},
    )


@router.get("/devis/{id_document}/pdf", tags=["PDF"])
def pdf_devis(id_document: int, db: Session = Depends(get_db)):
    devis = _devis_ou_404(db, id_document)
    return _reponse_pdf(db, "devis", devis, _presenter(devis))


@router.get("/factures/{id_document}/pdf", tags=["PDF"])
def pdf_facture(id_document: int, db: Session = Depends(get_db)):
    facture = _facture_ou_404(db, id_document)
    return _reponse_pdf(db, "facture", facture, _presenter_facture(facture))


@router.get("/avoirs/{id_document}/pdf", tags=["PDF"])
def pdf_avoir(id_document: int, db: Session = Depends(get_db)):
    avoir = _avoir_ou_404(db, id_document)
    return _reponse_pdf(db, "avoir", avoir, _presenter_avoir(db, avoir))
