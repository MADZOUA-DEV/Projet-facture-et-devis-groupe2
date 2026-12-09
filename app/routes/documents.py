"""Routes des devis : création, lecture, statuts, suppression d'un brouillon.

Les règles de calcul (au franc près) sont dans app/calculs.py :
- fourniture    : quantité x prix unitaire
- main-d'oeuvre : jours x personnes x prix journalier
- sous-total par section, remise, TVA, TTC (arrondi à l'unité, half-up)

Un article est de la « main-d'oeuvre » si sa nature contient « main »
(par exemple « main_oeuvre ») ; sinon, c'est une fourniture.

Cycle de vie d'un devis : brouillon -> envoye -> accepte (ou refuse, expire).
Le numéro est attribué à l'émission par la fonction SQL emettre_document().
Seul un brouillon peut être supprimé ; un devis accepté peut être converti en
facture (voir factures.py).
"""
from datetime import date, timedelta
from decimal import Decimal
from typing import List, Optional

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import text
from sqlalchemy.orm import Session

from app.calculs import arrondir as _arrondir
from app.calculs import calculer_totaux, est_main_oeuvre, montant_ligne
from app.auth import utilisateur_courant
from app.database import get_db
from app.models import (
    Adresse, Article, Client, Devis, Document, Facture,
    Ligne, Section, TauxTVA, Utilisateur,
)
from app.schemas_documents import DevisCreate, DevisRead

router = APIRouter()


# --------------------------------------------------------------------------
# Calculs sur un document enregistré
# --------------------------------------------------------------------------
def _montant_ligne(ligne) -> Decimal:
    return montant_ligne(
        ligne.article.nature_article,
        ligne.quantite,
        ligne.nb_jours,
        ligne.nb_personnes,
        ligne.pu_applique_ht,
    )


def _sous_totaux(document) -> list:
    sections = sorted(document.sections, key=lambda x: x.num_section)
    return [sum((_montant_ligne(l) for l in s.lignes), Decimal("0")) for s in sections]


def _totaux(document) -> dict:
    return calculer_totaux(
        _sous_totaux(document),
        document.taux_remise,
        document.montant_remise,
        document.exonere,
        document.taux_tva.taux,
    )


# --------------------------------------------------------------------------
# Présentation
# --------------------------------------------------------------------------
def _sections_presentees(document) -> list:
    """Sections et lignes d'un document, avec les totaux de chaque ligne et section."""
    sections = []
    for s in sorted(document.sections, key=lambda x: x.num_section):
        lignes = []
        sous_total = Decimal("0")
        for l in sorted(s.lignes, key=lambda x: x.num_ligne):
            total = _montant_ligne(l)
            sous_total += total
            lignes.append({
                "num_ligne": l.num_ligne,
                "libelle_ligne": l.libelle_ligne,
                "ref_article": l.ref_article,
                "type_ligne": "main_oeuvre" if est_main_oeuvre(l.article.nature_article) else "fourniture",
                "unite": l.article.code_unite,
                "quantite": l.quantite,
                "nb_jours": l.nb_jours,
                "nb_personnes": l.nb_personnes,
                "pu_applique_ht": l.pu_applique_ht,
                "total_ligne_ht": total,
            })
        sections.append({
            "num_section": s.num_section,
            "titre_section": s.titre_section,
            "sous_total_ht": sous_total,
            "lignes": lignes,
        })
    return sections


def _presenter(devis) -> dict:
    return {
        "id_document": devis.id_document,
        "numero": devis.numero,
        "type_document": devis.type_document,
        "date_creation": devis.date_creation,
        "date_emission": devis.date_emission,
        "statut": devis.statut,
        "id_utilisateur": devis.id_utilisateur,
        "code_client": devis.code_client,
        "id_adresse_facturation": devis.id_adresse_facturation,
        "id_adresse_execution": devis.id_adresse_execution,
        "code_taux": devis.code_taux,
        "taux_remise": devis.taux_remise,
        "montant_remise": devis.montant_remise,
        "exonere": devis.exonere,
        "motif_exoneration": devis.motif_exoneration,
        "duree_validite_jours": devis.duree_validite_jours,
        "sections": _sections_presentees(devis),
        **_totaux(devis),
    }


def _refuser(message: str):
    raise HTTPException(status_code=422, detail=message)


def _devis_ou_404(db: Session, id_document: int) -> Devis:
    devis = db.get(Devis, id_document)
    if devis is None:
        raise HTTPException(status_code=404, detail="Devis introuvable")
    return devis


# --------------------------------------------------------------------------
# Routes
# --------------------------------------------------------------------------
def _assembler_devis(db: Session, donnees: DevisCreate) -> Devis:
    """Contrôle les données d'un devis et construit l'objet Devis (non enregistré).
    Sert à la création et à la modification d'un brouillon."""
    client = db.get(Client, donnees.code_client)
    if client is None:
        _refuser("Client inconnu")
    if client.archive:
        _refuser("Ce client est archivé")

    taux_tva = db.get(TauxTVA, donnees.code_taux)
    if taux_tva is None:
        _refuser("Taux de TVA inconnu")

    for id_adresse, nom in (
        (donnees.id_adresse_facturation, "facturation"),
        (donnees.id_adresse_execution, "exécution"),
    ):
        if id_adresse is None:
            continue
        adresse = db.get(Adresse, id_adresse)
        if adresse is None or adresse.code_client != client.code_client:
            _refuser(f"L'adresse de {nom} doit être une adresse de ce client")

    if donnees.taux_remise is not None and donnees.montant_remise is not None:
        _refuser("Indiquez soit un taux de remise, soit un montant de remise")

    devis = Devis(
        statut="brouillon",
        code_client=donnees.code_client,
        id_adresse_facturation=donnees.id_adresse_facturation,
        id_adresse_execution=donnees.id_adresse_execution,
        code_taux=donnees.code_taux,
        taux_remise=donnees.taux_remise,
        montant_remise=donnees.montant_remise,
        exonere=donnees.exonere,
        motif_exoneration=donnees.motif_exoneration,
        duree_validite_jours=donnees.duree_validite_jours,
    )

    sous_totaux = []
    for num_section, donnees_section in enumerate(donnees.sections, start=1):
        section = Section(num_section=num_section, titre_section=donnees_section.titre_section)
        sous_total = Decimal("0")
        for num_ligne, donnees_ligne in enumerate(donnees_section.lignes, start=1):
            article = db.get(Article, donnees_ligne.ref_article)
            if article is None:
                _refuser(f"Article inconnu : {donnees_ligne.ref_article}")

            main_oeuvre = est_main_oeuvre(article.nature_article)
            jours, personnes = donnees_ligne.nb_jours, donnees_ligne.nb_personnes
            if main_oeuvre and (jours is None or personnes is None):
                _refuser(
                    f"« {article.designation} » est de la main-d'œuvre : "
                    "indiquez nb_jours et nb_personnes"
                )
            if not main_oeuvre and (jours is not None or personnes is not None):
                _refuser(
                    f"« {article.designation} » est une fourniture : "
                    "n'indiquez ni nb_jours ni nb_personnes"
                )

            prix = donnees_ligne.pu_applique_ht
            if prix is None:
                prix = article.prix_catalogue_ht
            sous_total += montant_ligne(article.nature_article, donnees_ligne.quantite, jours, personnes, prix)
            section.lignes.append(
                Ligne(
                    num_ligne=num_ligne,
                    libelle_ligne=donnees_ligne.libelle_ligne or article.designation,
                    ref_article=article.ref_article,
                    quantite=donnees_ligne.quantite,
                    nb_jours=jours,
                    nb_personnes=personnes,
                    pu_applique_ht=prix,
                )
            )
        sous_totaux.append(sous_total)
        devis.sections.append(section)

    totaux = calculer_totaux(
        sous_totaux, donnees.taux_remise, donnees.montant_remise, donnees.exonere, taux_tva.taux
    )
    if totaux["total_ht_net"] < 0:
        _refuser("La remise dépasse le total HT")
    return devis


@router.post("/devis", response_model=DevisRead, status_code=201, tags=["Devis"])
def creer_devis(
    donnees: DevisCreate,
    db: Session = Depends(get_db),
    utilisateur: Utilisateur = Depends(utilisateur_courant),
):
    """Crée un devis en brouillon ; l'auteur est l'utilisateur connecté."""
    devis = _assembler_devis(db, donnees)
    devis.id_utilisateur = utilisateur.id_utilisateur
    db.add(devis)
    db.commit()
    db.refresh(devis)
    return _presenter(devis)


@router.put("/devis/{id_document}", response_model=DevisRead, tags=["Devis"])
def modifier_devis(id_document: int, donnees: DevisCreate, db: Session = Depends(get_db)):
    """Remplace le contenu d'un devis encore en brouillon (les mêmes contrôles qu'à la création).
    Le numéro, la date de création et l'auteur ne changent pas."""
    devis = _devis_ou_404(db, id_document)
    if devis.statut != "brouillon":
        raise HTTPException(status_code=409, detail="Seul un brouillon peut être modifié")
    nouveau = _assembler_devis(db, donnees)

    for champ in (
        "code_client", "id_adresse_facturation", "id_adresse_execution", "code_taux", "taux_remise",
        "montant_remise", "exonere", "motif_exoneration", "duree_validite_jours",
    ):
        setattr(devis, champ, getattr(nouveau, champ))
    for ancienne in list(devis.sections):
        db.delete(ancienne)
    db.flush()
    db.expire(devis, ["sections"])
    for section in list(nouveau.sections):
        nouveau.sections.remove(section)
        devis.sections.append(section)
    db.commit()
    db.refresh(devis)
    return _presenter(devis)


def expirer_devis_en_retard(db: Session) -> int:
    """Passe à « expire » les devis envoyés dont la durée de validité est dépassée.
    Retourne le nombre de devis modifiés."""
    modifies = 0
    for d in db.query(Devis).filter(Devis.statut == "envoye").all():
        if d.date_emission and d.date_emission + timedelta(days=d.duree_validite_jours) < date.today():
            d.statut = "expire"
            modifies += 1
    if modifies:
        db.commit()
    return modifies


@router.get("/devis", response_model=List[DevisRead], tags=["Devis"])
def lister_devis(
    statut: Optional[str] = None,
    code_client: Optional[str] = None,
    db: Session = Depends(get_db),
):
    """Liste des devis, filtrable par statut et par client.
    Les devis dont la validité est dépassée passent d'abord à « expire »."""
    expirer_devis_en_retard(db)
    requete = db.query(Devis)
    if statut:
        requete = requete.filter(Devis.statut == statut)
    if code_client:
        requete = requete.filter(Devis.code_client == code_client)
    return [_presenter(d) for d in requete.order_by(Devis.id_document.desc()).all()]


@router.post("/devis/expirer", tags=["Devis"])
def expirer_devis(db: Session = Depends(get_db)):
    """Force le contrôle de validité (le contrôle se fait aussi à chaque liste)."""
    return {"devis_expires": expirer_devis_en_retard(db)}


@router.get("/devis/{id_document}", response_model=DevisRead, tags=["Devis"])
def lire_devis(id_document: int, db: Session = Depends(get_db)):
    return _presenter(_devis_ou_404(db, id_document))


@router.delete("/devis/{id_document}", status_code=204, tags=["Devis"])
def supprimer_devis(id_document: int, db: Session = Depends(get_db)):
    devis = _devis_ou_404(db, id_document)
    if devis.statut != "brouillon":
        raise HTTPException(status_code=409, detail="Seul un brouillon peut être supprimé")
    if db.query(Facture).filter(Facture.id_devis == id_document).first() is not None:
        raise HTTPException(status_code=409, detail="Ce devis a été converti en facture")
    db.delete(devis)
    db.commit()


# --------------------------------------------------------------------------
# Cycle de vie du devis
# --------------------------------------------------------------------------
def _changer_statut(db: Session, id_document: int, requis: str, nouveau: str, datee=False):
    devis = _devis_ou_404(db, id_document)
    if devis.statut != requis:
        raise HTTPException(
            status_code=409,
            detail=f"Action impossible : le devis est « {devis.statut} » (attendu : « {requis} »)",
        )
    devis.statut = nouveau
    if datee:
        devis.date_emission = date.today()
    db.commit()
    db.refresh(devis)
    return _presenter(devis)


@router.post("/devis/{id_document}/emettre", response_model=DevisRead, tags=["Devis"])
def emettre_devis(id_document: int, db: Session = Depends(get_db)):
    """Brouillon -> envoyé : la base attribue le numéro définitif (EBD-05)."""
    _devis_ou_404(db, id_document)
    db.execute(text("SELECT emettre_document(:id)"), {"id": id_document})
    db.commit()
    devis = _devis_ou_404(db, id_document)
    db.refresh(devis)
    return _presenter(devis)


@router.post("/devis/{id_document}/accepter", response_model=DevisRead, tags=["Devis"])
def accepter_devis(id_document: int, db: Session = Depends(get_db)):
    """Émis -> accepté par le client."""
    return _changer_statut(db, id_document, "envoye", "accepte")


@router.post("/devis/{id_document}/refuser", response_model=DevisRead, tags=["Devis"])
def refuser_devis(id_document: int, db: Session = Depends(get_db)):
    """Émis -> refusé par le client."""
    return _changer_statut(db, id_document, "envoye", "refuse")


@router.post("/devis/{id_document}/dupliquer", response_model=DevisRead, status_code=201, tags=["Devis"])
def dupliquer_devis(
    id_document: int,
    db: Session = Depends(get_db),
    utilisateur: Utilisateur = Depends(utilisateur_courant),
):
    """Copie un devis (en brouillon, sans numéro) : client, adresses, remise,
    sections et lignes. Les prix sont ceux du devis d'origine."""
    source = _devis_ou_404(db, id_document)
    copie = Devis(
        statut="brouillon",
        id_utilisateur=utilisateur.id_utilisateur,
        code_client=source.code_client,
        id_adresse_facturation=source.id_adresse_facturation,
        id_adresse_execution=source.id_adresse_execution,
        code_taux=source.code_taux,
        taux_remise=source.taux_remise,
        montant_remise=source.montant_remise,
        exonere=source.exonere,
        motif_exoneration=source.motif_exoneration,
        duree_validite_jours=source.duree_validite_jours,
    )
    for s in sorted(source.sections, key=lambda x: x.num_section):
        section = Section(num_section=s.num_section, titre_section=s.titre_section)
        for l in sorted(s.lignes, key=lambda x: x.num_ligne):
            section.lignes.append(Ligne(
                num_ligne=l.num_ligne,
                libelle_ligne=l.libelle_ligne,
                ref_article=l.ref_article,
                quantite=l.quantite,
                nb_jours=l.nb_jours,
                nb_personnes=l.nb_personnes,
                pu_applique_ht=l.pu_applique_ht,
            ))
        copie.sections.append(section)
    db.add(copie)
    db.commit()
    db.refresh(copie)
    return _presenter(copie)
