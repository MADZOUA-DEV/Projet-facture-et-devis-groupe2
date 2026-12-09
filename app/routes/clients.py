"""Routes des clients et de leurs adresses (association POSSEDER : 1,N)."""
from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import or_
from sqlalchemy.orm import Session

from app import schemas
from app.database import get_db
from app.models import Adresse, Client, Document
from app.routes.references import _modifier, _trouver

router = APIRouter()


# --------------------------------------------------------------------------
# Clients
# --------------------------------------------------------------------------
@router.get("/clients", response_model=List[schemas.ClientRead], tags=["Clients"])
def lister_clients(
    inclure_archives: bool = False,
    q: Optional[str] = None,
    db: Session = Depends(get_db),
):
    """Liste des clients ; `q` cherche dans le code et le nom (sans tenir compte des majuscules)."""
    requete = db.query(Client)
    if q and q.strip():
        motif = f"%{q.strip()}%"
        requete = requete.filter(or_(Client.nom_client.ilike(motif), Client.code_client.ilike(motif)))
    if not inclure_archives:
        requete = requete.filter(Client.archive == False)  # noqa: E712
    return requete.order_by(Client.nom_client).all()


@router.get("/clients/{code}", response_model=schemas.ClientRead, tags=["Clients"])
def lire_client(code: str, db: Session = Depends(get_db)):
    return _trouver(db, Client, code, "Client")


@router.post("/clients", response_model=schemas.ClientRead, status_code=201, tags=["Clients"])
def creer_client(donnees: schemas.ClientCreate, db: Session = Depends(get_db)):
    if db.get(Client, donnees.code_client) is not None:
        raise HTTPException(status_code=409, detail="Ce client existe déjà")
    client = Client(**donnees.model_dump(exclude={"adresse"}))
    client.adresses.append(Adresse(**donnees.adresse.model_dump()))
    db.add(client)
    db.commit()
    db.refresh(client)
    return client


@router.put("/clients/{code}", response_model=schemas.ClientRead, tags=["Clients"])
def modifier_client(code: str, donnees: schemas.ClientUpdate, db: Session = Depends(get_db)):
    return _modifier(db, _trouver(db, Client, code, "Client"), donnees)


@router.delete("/clients/{code}", status_code=204, tags=["Clients"])
def supprimer_client(code: str, db: Session = Depends(get_db)):
    client = _trouver(db, Client, code, "Client")
    a_des_documents = db.query(Document).filter(Document.code_client == code).first()
    if a_des_documents is not None:
        raise HTTPException(
            status_code=409,
            detail="Ce client a des documents : archivez-le (archive = true) au lieu de le supprimer",
        )
    for adresse in list(client.adresses):
        db.delete(adresse)
    db.delete(client)
    db.commit()


# --------------------------------------------------------------------------
# Adresses
# --------------------------------------------------------------------------
@router.get(
    "/clients/{code}/adresses",
    response_model=List[schemas.AdresseRead],
    tags=["Adresses"],
)
def lister_adresses(code: str, db: Session = Depends(get_db)):
    return _trouver(db, Client, code, "Client").adresses


@router.post(
    "/clients/{code}/adresses",
    response_model=schemas.AdresseRead,
    status_code=201,
    tags=["Adresses"],
)
def ajouter_adresse(code: str, donnees: schemas.AdresseCreate, db: Session = Depends(get_db)):
    _trouver(db, Client, code, "Client")
    adresse = Adresse(code_client=code, **donnees.model_dump())
    db.add(adresse)
    db.commit()
    db.refresh(adresse)
    return adresse


@router.put("/adresses/{id_adresse}", response_model=schemas.AdresseRead, tags=["Adresses"])
def modifier_adresse(id_adresse: int, donnees: schemas.AdresseUpdate, db: Session = Depends(get_db)):
    return _modifier(db, _trouver(db, Adresse, id_adresse, "Adresse"), donnees)


@router.delete("/adresses/{id_adresse}", status_code=204, tags=["Adresses"])
def supprimer_adresse(id_adresse: int, db: Session = Depends(get_db)):
    adresse = _trouver(db, Adresse, id_adresse, "Adresse")

    # MCD (POSSEDER 1,N) : un client garde au moins une adresse
    nb_adresses = db.query(Adresse).filter(Adresse.code_client == adresse.code_client).count()
    if nb_adresses <= 1:
        raise HTTPException(
            status_code=409, detail="Un client doit garder au moins une adresse"
        )

    # Adresse déjà utilisée par un document (FACTURER A / EXECUTER A)
    utilisee = (
        db.query(Document)
        .filter(
            or_(
                Document.id_adresse_facturation == id_adresse,
                Document.id_adresse_execution == id_adresse,
            )
        )
        .first()
    )
    if utilisee is not None:
        raise HTTPException(
            status_code=409, detail="Cette adresse est utilisée par un document"
        )

    db.delete(adresse)
    db.commit()
