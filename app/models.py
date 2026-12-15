"""Modèles de données - traduction du MCD (factures et devis).

Le schéma de référence est le script sql/01_schema.sql ; ces classes le décrivent
pour l'application (types et contraintes sont définis dans PostgreSQL).

Conventions :
- une entité du MCD = une classe ; un attribut = une colonne
- association x,N / 1,1 = clé étrangère côté "1,1"
- SECTION et LIGNE ont un identifiant relatif (souligné en pointillés dans le MCD)
  => clé primaire composée
- XT (DEVIS / FACTURE / AVOIR) = héritage de DOCUMENT (une table par sous-type)
"""
from datetime import date, datetime
from decimal import Decimal
from typing import Optional

from sqlalchemy import (
    Boolean, Date, DateTime, ForeignKey, ForeignKeyConstraint,
    Integer, Numeric, String, Text,
)
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column, relationship


class Base(DeclarativeBase):
    pass


# --------------------------------------------------------------------------
# Entités sans dépendance
# --------------------------------------------------------------------------
class Entreprise(Base):
    __tablename__ = "entreprises"

    id_entreprise: Mapped[int] = mapped_column(primary_key=True)
    raison_sociale: Mapped[str] = mapped_column(String(200))
    sigle: Mapped[Optional[str]] = mapped_column(String(50))
    niu: Mapped[Optional[str]] = mapped_column(String(50))
    rccm: Mapped[Optional[str]] = mapped_column(String(50))
    coordonnees: Mapped[Optional[str]] = mapped_column(Text)
    banque_et_rib: Mapped[Optional[str]] = mapped_column(Text)
    conditions: Mapped[Optional[str]] = mapped_column(Text)
    # logo, cachet, signature : chemins des fichiers image
    logo: Mapped[Optional[str]] = mapped_column(String(300))
    cachet: Mapped[Optional[str]] = mapped_column(String(300))
    signature: Mapped[Optional[str]] = mapped_column(String(300))


class Utilisateur(Base):
    __tablename__ = "utilisateurs"

    id_utilisateur: Mapped[int] = mapped_column(primary_key=True)
    login: Mapped[str] = mapped_column(String(50), unique=True)
    nom_utilisateur: Mapped[str] = mapped_column(String(100))
    hash_mot_de_passe: Mapped[str] = mapped_column(String(255))
    role: Mapped[str] = mapped_column(String(30))
    actif: Mapped[bool] = mapped_column(Boolean, default=True)


class TauxTVA(Base):
    __tablename__ = "taux_tva"

    code_taux: Mapped[str] = mapped_column(String(20), primary_key=True)
    libelle_taux: Mapped[str] = mapped_column(String(100))
    taux: Mapped[Decimal] = mapped_column(Numeric(5, 2))
    date_effet: Mapped[date] = mapped_column(Date)


class Unite(Base):
    __tablename__ = "unites"

    code_unite: Mapped[str] = mapped_column(String(20), primary_key=True)
    libelle_unite: Mapped[str] = mapped_column(String(100))


class Famille(Base):
    __tablename__ = "familles"

    code_famille: Mapped[str] = mapped_column(String(20), primary_key=True)
    libelle_famille: Mapped[str] = mapped_column(String(100))


class Client(Base):
    __tablename__ = "clients"

    code_client: Mapped[str] = mapped_column(String(30), primary_key=True)
    type_client: Mapped[str] = mapped_column(String(30))
    nom_client: Mapped[str] = mapped_column(String(200))
    niu_client: Mapped[Optional[str]] = mapped_column(String(50))
    telephone: Mapped[Optional[str]] = mapped_column(String(30))
    email: Mapped[Optional[str]] = mapped_column(String(150))
    archive: Mapped[bool] = mapped_column(Boolean, default=False)

    # POSSEDER (1,N) : un client possède au moins une adresse
    adresses: Mapped[list["Adresse"]] = relationship(back_populates="client")


class Adresse(Base):
    __tablename__ = "adresses"

    id_adresse: Mapped[int] = mapped_column(primary_key=True)
    nature_adresse: Mapped[str] = mapped_column(String(50))
    rue: Mapped[Optional[str]] = mapped_column(String(200))
    quartier: Mapped[Optional[str]] = mapped_column(String(100))
    ville: Mapped[Optional[str]] = mapped_column(String(100))
    boite_postale: Mapped[Optional[str]] = mapped_column(String(50))

    # POSSEDER (1,1)
    code_client: Mapped[str] = mapped_column(ForeignKey("clients.code_client"))
    client: Mapped["Client"] = relationship(back_populates="adresses")


class Article(Base):
    __tablename__ = "articles"

    ref_article: Mapped[str] = mapped_column(String(30), primary_key=True)
    designation: Mapped[str] = mapped_column(String(200))
    nature_article: Mapped[str] = mapped_column(String(50))
    prix_catalogue_ht: Mapped[Decimal] = mapped_column(Numeric(14, 0))

    # MESURER (1,1) et CLASSER (1,1)
    code_unite: Mapped[str] = mapped_column(ForeignKey("unites.code_unite"))
    code_famille: Mapped[str] = mapped_column(ForeignKey("familles.code_famille"))
    unite: Mapped["Unite"] = relationship()
    famille: Mapped["Famille"] = relationship()


# --------------------------------------------------------------------------
# DOCUMENT et ses spécialisations (XT)
# --------------------------------------------------------------------------
class Document(Base):
    __tablename__ = "documents"

    id_document: Mapped[int] = mapped_column(primary_key=True)
    numero: Mapped[Optional[str]] = mapped_column(String(20), unique=True)
    type_document: Mapped[str] = mapped_column(String(20))  # devis / facture / avoir
    date_creation: Mapped[date] = mapped_column(Date, default=date.today)
    date_emission: Mapped[Optional[date]] = mapped_column(Date)
    statut: Mapped[str] = mapped_column(String(30), default="brouillon")
    taux_remise: Mapped[Optional[Decimal]] = mapped_column(Numeric(5, 2))
    montant_remise: Mapped[Optional[Decimal]] = mapped_column(Numeric(14, 0))
    exonere: Mapped[bool] = mapped_column(Boolean, default=False)
    motif_exoneration: Mapped[Optional[str]] = mapped_column(String(300))

    # ETABLIR (1,1) : utilisateur qui a établi le document
    id_utilisateur: Mapped[int] = mapped_column(ForeignKey("utilisateurs.id_utilisateur"))
    # APPLIQUER (1,1) : taux de TVA appliqué
    code_taux: Mapped[str] = mapped_column(ForeignKey("taux_tva.code_taux"))
    # CONCERNER (1,1) : client concerné
    code_client: Mapped[str] = mapped_column(ForeignKey("clients.code_client"))
    # FACTURER A (1,1) : adresse de facturation
    id_adresse_facturation: Mapped[int] = mapped_column(ForeignKey("adresses.id_adresse"))
    # EXECUTER A (0,1) : adresse d'exécution (facultative)
    id_adresse_execution: Mapped[Optional[int]] = mapped_column(ForeignKey("adresses.id_adresse"))

    utilisateur: Mapped["Utilisateur"] = relationship()
    taux_tva: Mapped["TauxTVA"] = relationship()
    client: Mapped["Client"] = relationship()
    adresse_facturation: Mapped["Adresse"] = relationship(
        foreign_keys=[id_adresse_facturation]
    )
    adresse_execution: Mapped[Optional["Adresse"]] = relationship(
        foreign_keys=[id_adresse_execution]
    )
    # STRUCTURER : un document est structuré en sections
    sections: Mapped[list["Section"]] = relationship(
        back_populates="document", cascade="all, delete-orphan"
    )

    __mapper_args__ = {
        "polymorphic_on": "type_document",
        "polymorphic_identity": "document",
    }


class Devis(Document):
    __tablename__ = "devis"

    id_document: Mapped[int] = mapped_column(
        ForeignKey("documents.id_document"), primary_key=True
    )
    duree_validite_jours: Mapped[int] = mapped_column(Integer)

    __mapper_args__ = {"polymorphic_identity": "devis"}


class Facture(Document):
    __tablename__ = "factures"

    id_document: Mapped[int] = mapped_column(
        ForeignKey("documents.id_document"), primary_key=True
    )
    date_echeance: Mapped[Optional[date]] = mapped_column(Date)
    # CONVERTIR (0,1) : devis d'origine, si la facture vient d'un devis.
    # (colonne seule : voir remarque sur les relations en bas de fichier)
    id_devis: Mapped[Optional[int]] = mapped_column(ForeignKey("devis.id_document"))

    # REGLER : règlements reçus pour cette facture
    reglements: Mapped[list["Reglement"]] = relationship(back_populates="facture")

    __mapper_args__ = {"polymorphic_identity": "facture"}


class Avoir(Document):
    __tablename__ = "avoirs"

    id_document: Mapped[int] = mapped_column(
        ForeignKey("documents.id_document"), primary_key=True
    )
    motif_avoir: Mapped[str] = mapped_column(String(300))
    # CORRIGER (1,1) : facture corrigée par l'avoir
    id_facture: Mapped[int] = mapped_column(ForeignKey("factures.id_document"))

    __mapper_args__ = {"polymorphic_identity": "avoir"}


# --------------------------------------------------------------------------
# SECTION et LIGNE (identifiants relatifs => clés primaires composées)
# --------------------------------------------------------------------------
class Section(Base):
    __tablename__ = "sections"

    id_document: Mapped[int] = mapped_column(
        ForeignKey("documents.id_document"), primary_key=True
    )
    num_section: Mapped[int] = mapped_column(Integer, primary_key=True)
    titre_section: Mapped[str] = mapped_column(String(200))

    document: Mapped["Document"] = relationship(back_populates="sections")
    # COMPRENDRE : une section comprend des lignes
    lignes: Mapped[list["Ligne"]] = relationship(
        back_populates="section", cascade="all, delete-orphan"
    )


class Ligne(Base):
    __tablename__ = "lignes"
    __table_args__ = (
        ForeignKeyConstraint(
            ["id_document", "num_section"],
            ["sections.id_document", "sections.num_section"],
        ),
    )

    id_document: Mapped[int] = mapped_column(primary_key=True)
    num_section: Mapped[int] = mapped_column(primary_key=True)
    num_ligne: Mapped[int] = mapped_column(primary_key=True)
    libelle_ligne: Mapped[str] = mapped_column(String(300))
    quantite: Mapped[Decimal] = mapped_column(Numeric(12, 2))
    nb_jours: Mapped[Optional[int]] = mapped_column(Integer)
    nb_personnes: Mapped[Optional[int]] = mapped_column(Integer)
    pu_applique_ht: Mapped[Decimal] = mapped_column(Numeric(14, 0))

    # REFERENCER (1,1) : article de la ligne
    ref_article: Mapped[str] = mapped_column(ForeignKey("articles.ref_article"))
    article: Mapped["Article"] = relationship()
    section: Mapped["Section"] = relationship(back_populates="lignes")


# --------------------------------------------------------------------------
# REGLEMENT et JOURNAL
# --------------------------------------------------------------------------
class Reglement(Base):
    __tablename__ = "reglements"

    num_reglement: Mapped[int] = mapped_column(primary_key=True)
    date_reglement: Mapped[date] = mapped_column(Date)
    montant: Mapped[Decimal] = mapped_column(Numeric(14, 0))
    mode_paiement: Mapped[str] = mapped_column(String(30))
    reference_paiement: Mapped[Optional[str]] = mapped_column(String(100))

    # REGLER (1,1) : facture réglée
    id_facture: Mapped[int] = mapped_column(ForeignKey("factures.id_document"))
    facture: Mapped["Facture"] = relationship(back_populates="reglements")


class Journal(Base):
    __tablename__ = "journal"

    id_journal: Mapped[int] = mapped_column(primary_key=True)
    horodatage: Mapped[datetime] = mapped_column(DateTime, default=datetime.now)
    action: Mapped[str] = mapped_column(String(50))
    table_cible: Mapped[str] = mapped_column(String(50))
    id_cible: Mapped[Optional[str]] = mapped_column(String(50))
    detail: Mapped[Optional[str]] = mapped_column(Text)

    # TRACER (1,1) : utilisateur auteur de l'action
    id_utilisateur: Mapped[int] = mapped_column(ForeignKey("utilisateurs.id_utilisateur"))
    utilisateur: Mapped["Utilisateur"] = relationship()


# Remarque : CONVERTIR (Facture.id_devis) et CORRIGER (Avoir.id_facture) sont
# des liens entre deux sous-types de DOCUMENT. Seules les colonnes sont
# définies ici ; on ajoutera les relations (objets) plus tard, quand on
# écrira les routes, avec un test à l'appui.
