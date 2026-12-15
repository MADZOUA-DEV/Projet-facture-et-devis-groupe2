"""Exports CSV (EF-16) pour la comptabilité.

Format pensé pour Excel en français : séparateur « ; », encodage UTF-8 avec BOM.
Réservé à l'administrateur et au comptable (voir app/droits.py).
"""
import csv
import io
from datetime import date

from fastapi import APIRouter, Depends
from fastapi.responses import Response
from sqlalchemy import text
from sqlalchemy.orm import Session

from app.database import get_db

router = APIRouter()


def _csv(db: Session, nom: str, sql: str, entetes: list, **params) -> Response:
    tampon = io.StringIO()
    ecrivain = csv.writer(tampon, delimiter=";")
    ecrivain.writerow(entetes)
    for ligne in db.execute(text(sql), params):
        ecrivain.writerow(["" if v is None else v for v in ligne])
    contenu = "﻿" + tampon.getvalue()
    return Response(
        content=contenu.encode("utf-8"),
        media_type="text/csv; charset=utf-8",
        headers={"Content-Disposition": f'attachment; filename="{nom}-{date.today().isoformat()}.csv"'},
    )


@router.get("/exports/factures.csv", tags=["Exports"])
def exporter_factures(db: Session = Depends(get_db)):
    return _csv(db, "factures", """
        SELECT d.numero, d.date_emission, f.date_echeance, c.nom_client, d.statut,
               t.ht_net, t.montant_tva, t.total_ttc, r.total_regle, r.reste_a_payer
          FROM documents d
          JOIN factures f ON f.id_document = d.id_document
          JOIN clients c ON c.code_client = d.code_client
          JOIN v_totaux_document t ON t.id_document = d.id_document
          JOIN v_reste_a_payer r ON r.id_facture = d.id_document
         WHERE d.statut <> 'brouillon'
         ORDER BY d.date_emission, d.numero""",
        ["Numéro", "Date d'émission", "Échéance", "Client", "Statut", "HT net", "TVA", "TTC", "Réglé", "Reste à payer"])


@router.get("/exports/reglements.csv", tags=["Exports"])
def exporter_reglements(db: Session = Depends(get_db)):
    return _csv(db, "reglements", """
        SELECT r.date_reglement, d.numero, c.nom_client, r.montant, r.mode_paiement, r.reference_paiement
          FROM reglements r
          JOIN documents d ON d.id_document = r.id_facture
          JOIN clients c ON c.code_client = d.code_client
         ORDER BY r.date_reglement, r.num_reglement""",
        ["Date", "Facture", "Client", "Montant", "Mode", "Référence"])


@router.get("/exports/avoirs.csv", tags=["Exports"])
def exporter_avoirs(db: Session = Depends(get_db)):
    return _csv(db, "avoirs", """
        SELECT d.numero, d.date_emission, c.nom_client, t.ht_net, t.montant_tva, t.total_ttc
          FROM documents d
          JOIN clients c ON c.code_client = d.code_client
          JOIN v_totaux_document t ON t.id_document = d.id_document
         WHERE d.type_document = 'avoir' AND d.statut = 'emis'
         ORDER BY d.date_emission, d.numero""",
        ["Numéro", "Date d'émission", "Client", "HT net", "TVA", "TTC"])


@router.get("/exports/devis.csv", tags=["Exports"])
def exporter_devis(db: Session = Depends(get_db)):
    return _csv(db, "devis", """
        SELECT d.numero, d.date_emission, c.nom_client, d.statut, t.ht_net, t.montant_tva, t.total_ttc
          FROM documents d
          JOIN clients c ON c.code_client = d.code_client
          JOIN v_totaux_document t ON t.id_document = d.id_document
         WHERE d.type_document = 'devis' AND d.statut <> 'brouillon'
         ORDER BY d.date_emission, d.numero""",
        ["Numéro", "Date d'émission", "Client", "Statut", "HT net", "TVA", "TTC"])
