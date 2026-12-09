"""Routes des tables de référence : familles, unités, taux de TVA, articles."""
from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import or_
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app import schemas
from app.database import get_db
from app.models import Article, Document, Famille, Ligne, TauxTVA, Unite

router = APIRouter()


# --------------------------------------------------------------------------
# Fonctions utilitaires communes
# --------------------------------------------------------------------------
def _trouver(db: Session, modele, cle, nom: str):
    objet = db.get(modele, cle)
    if objet is None:
        raise HTTPException(status_code=404, detail=f"{nom} introuvable")
    return objet


def _creer(db: Session, modele, cle, donnees, nom: str):
    if db.get(modele, cle) is not None:
        raise HTTPException(status_code=409, detail=f"{nom} existe déjà")
    objet = modele(**donnees.model_dump())
    db.add(objet)
    db.commit()
    db.refresh(objet)
    return objet


def _modifier(db: Session, objet, donnees):
    for champ, valeur in donnees.model_dump(exclude_unset=True).items():
        setattr(objet, champ, valeur)
    db.commit()
    db.refresh(objet)
    return objet


def _supprimer(db: Session, objet, nom: str, dependances=()):
    """Supprime l'objet, sauf s'il est encore utilisé.

    dependances : liste de (modele, colonne, valeur) à vérifier avant de supprimer.
    Cette vérification explicite protège les données même si SQLite
    n'applique pas les clés étrangères.
    """
    message = f"{nom} est utilisé ailleurs : suppression impossible"
    for modele, colonne, valeur in dependances:
        if db.query(modele).filter(colonne == valeur).first() is not None:
            raise HTTPException(status_code=409, detail=message)
    try:
        db.delete(objet)
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=409, detail=message)


# --------------------------------------------------------------------------
# Familles
# --------------------------------------------------------------------------
@router.get("/familles", response_model=List[schemas.FamilleRead], tags=["Familles"])
def lister_familles(db: Session = Depends(get_db)):
    return db.query(Famille).order_by(Famille.code_famille).all()


@router.get("/familles/{code}", response_model=schemas.FamilleRead, tags=["Familles"])
def lire_famille(code: str, db: Session = Depends(get_db)):
    return _trouver(db, Famille, code, "Famille")


@router.post("/familles", response_model=schemas.FamilleRead, status_code=201, tags=["Familles"])
def creer_famille(donnees: schemas.FamilleCreate, db: Session = Depends(get_db)):
    return _creer(db, Famille, donnees.code_famille, donnees, "Famille")


@router.put("/familles/{code}", response_model=schemas.FamilleRead, tags=["Familles"])
def modifier_famille(code: str, donnees: schemas.FamilleUpdate, db: Session = Depends(get_db)):
    return _modifier(db, _trouver(db, Famille, code, "Famille"), donnees)


@router.delete("/familles/{code}", status_code=204, tags=["Familles"])
def supprimer_famille(code: str, db: Session = Depends(get_db)):
    _supprimer(
        db, _trouver(db, Famille, code, "Famille"), "Cette famille",
        dependances=[(Article, Article.code_famille, code)],
    )


# --------------------------------------------------------------------------
# Unités
# --------------------------------------------------------------------------
@router.get("/unites", response_model=List[schemas.UniteRead], tags=["Unités"])
def lister_unites(db: Session = Depends(get_db)):
    return db.query(Unite).order_by(Unite.code_unite).all()


@router.get("/unites/{code}", response_model=schemas.UniteRead, tags=["Unités"])
def lire_unite(code: str, db: Session = Depends(get_db)):
    return _trouver(db, Unite, code, "Unité")


@router.post("/unites", response_model=schemas.UniteRead, status_code=201, tags=["Unités"])
def creer_unite(donnees: schemas.UniteCreate, db: Session = Depends(get_db)):
    return _creer(db, Unite, donnees.code_unite, donnees, "Unité")


@router.put("/unites/{code}", response_model=schemas.UniteRead, tags=["Unités"])
def modifier_unite(code: str, donnees: schemas.UniteUpdate, db: Session = Depends(get_db)):
    return _modifier(db, _trouver(db, Unite, code, "Unité"), donnees)


@router.delete("/unites/{code}", status_code=204, tags=["Unités"])
def supprimer_unite(code: str, db: Session = Depends(get_db)):
    _supprimer(
        db, _trouver(db, Unite, code, "Unité"), "Cette unité",
        dependances=[(Article, Article.code_unite, code)],
    )


# --------------------------------------------------------------------------
# Taux de TVA
# --------------------------------------------------------------------------
@router.get("/taux-tva", response_model=List[schemas.TauxTVARead], tags=["Taux de TVA"])
def lister_taux(db: Session = Depends(get_db)):
    return db.query(TauxTVA).order_by(TauxTVA.code_taux).all()


@router.get("/taux-tva/{code}", response_model=schemas.TauxTVARead, tags=["Taux de TVA"])
def lire_taux(code: str, db: Session = Depends(get_db)):
    return _trouver(db, TauxTVA, code, "Taux de TVA")


@router.post("/taux-tva", response_model=schemas.TauxTVARead, status_code=201, tags=["Taux de TVA"])
def creer_taux(donnees: schemas.TauxTVACreate, db: Session = Depends(get_db)):
    return _creer(db, TauxTVA, donnees.code_taux, donnees, "Taux de TVA")


@router.put("/taux-tva/{code}", response_model=schemas.TauxTVARead, tags=["Taux de TVA"])
def modifier_taux(code: str, donnees: schemas.TauxTVAUpdate, db: Session = Depends(get_db)):
    return _modifier(db, _trouver(db, TauxTVA, code, "Taux de TVA"), donnees)


@router.delete("/taux-tva/{code}", status_code=204, tags=["Taux de TVA"])
def supprimer_taux(code: str, db: Session = Depends(get_db)):
    _supprimer(
        db, _trouver(db, TauxTVA, code, "Taux de TVA"), "Ce taux de TVA",
        dependances=[(Document, Document.code_taux, code)],
    )


# --------------------------------------------------------------------------
# Articles
# --------------------------------------------------------------------------
def _verifier_unite_famille(db: Session, code_unite, code_famille):
    if code_unite is not None and db.get(Unite, code_unite) is None:
        raise HTTPException(status_code=422, detail="Unité inconnue : créez-la d'abord")
    if code_famille is not None and db.get(Famille, code_famille) is None:
        raise HTTPException(status_code=422, detail="Famille inconnue : créez-la d'abord")


@router.get("/articles", response_model=List[schemas.ArticleRead], tags=["Articles"])
def lister_articles(
    q: Optional[str] = None,
    code_famille: Optional[str] = None,
    db: Session = Depends(get_db),
):
    """Liste des articles ; `q` cherche dans la référence et la désignation."""
    requete = db.query(Article)
    if q and q.strip():
        motif = f"%{q.strip()}%"
        requete = requete.filter(or_(Article.designation.ilike(motif), Article.ref_article.ilike(motif)))
    if code_famille:
        requete = requete.filter(Article.code_famille == code_famille)
    return requete.order_by(Article.ref_article).all()


@router.get("/articles/{ref}", response_model=schemas.ArticleRead, tags=["Articles"])
def lire_article(ref: str, db: Session = Depends(get_db)):
    return _trouver(db, Article, ref, "Article")


@router.post("/articles", response_model=schemas.ArticleRead, status_code=201, tags=["Articles"])
def creer_article(donnees: schemas.ArticleCreate, db: Session = Depends(get_db)):
    _verifier_unite_famille(db, donnees.code_unite, donnees.code_famille)
    return _creer(db, Article, donnees.ref_article, donnees, "Article")


@router.put("/articles/{ref}", response_model=schemas.ArticleRead, tags=["Articles"])
def modifier_article(ref: str, donnees: schemas.ArticleUpdate, db: Session = Depends(get_db)):
    article = _trouver(db, Article, ref, "Article")
    _verifier_unite_famille(db, donnees.code_unite, donnees.code_famille)
    return _modifier(db, article, donnees)


@router.delete("/articles/{ref}", status_code=204, tags=["Articles"])
def supprimer_article(ref: str, db: Session = Depends(get_db)):
    _supprimer(
        db, _trouver(db, Article, ref, "Article"), "Cet article",
        dependances=[(Ligne, Ligne.ref_article, ref)],
    )
