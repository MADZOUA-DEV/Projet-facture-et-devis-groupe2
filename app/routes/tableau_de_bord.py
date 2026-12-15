"""Tableau de bord (EF-15) : chiffres clés calculés par la base.

Définitions :
  facturé   = total TTC des factures émises (émise, partiellement payée, payée),
              hors factures annulées par un avoir ;
  réglé     = somme des règlements ;
  en retard = facture non soldée dont la date d'échéance est dépassée.
"""
from fastapi import APIRouter, Depends
from sqlalchemy import text
from sqlalchemy.orm import Session

from app.database import get_db
from app.routes.documents import expirer_devis_en_retard

router = APIRouter()

VIVANTES = "('emise', 'partiellement_payee', 'payee')"


def _lignes(db, sql, **params):
    return [dict(r._mapping) for r in db.execute(text(sql), params)]


def _entier(valeur):
    return int(valeur or 0)


@router.get("/tableau-de-bord", tags=["Tableau de bord"])
def tableau_de_bord(annee: int = None, db: Session = Depends(get_db)):
    expirer_devis_en_retard(db)
    if annee is None:
        annee = db.execute(text("SELECT EXTRACT(YEAR FROM CURRENT_DATE)::int")).scalar()

    devis = _lignes(db, "SELECT statut, COUNT(*) AS nombre FROM documents WHERE type_document = 'devis' GROUP BY statut")
    factures = _lignes(db, f"""
        SELECT d.statut, COUNT(*) AS nombre, COALESCE(SUM(t.total_ttc), 0) AS total_ttc
          FROM documents d JOIN v_totaux_document t ON t.id_document = d.id_document
         WHERE d.type_document = 'facture' GROUP BY d.statut""")

    totaux = db.execute(text(f"""
        SELECT COALESCE(SUM(r.total_ttc), 0)       AS facture,
               COALESCE(SUM(r.total_regle), 0)     AS regle,
               COALESCE(SUM(r.reste_a_payer), 0)   AS reste
          FROM v_reste_a_payer r JOIN documents d ON d.id_document = r.id_facture
         WHERE d.statut IN {VIVANTES}""")).one()

    retard = db.execute(text(f"""
        SELECT COUNT(*) AS nombre, COALESCE(SUM(r.reste_a_payer), 0) AS montant
          FROM v_reste_a_payer r
          JOIN documents d ON d.id_document = r.id_facture
          JOIN factures f  ON f.id_document = r.id_facture
         WHERE d.statut IN ('emise', 'partiellement_payee')
           AND f.date_echeance < CURRENT_DATE AND r.reste_a_payer > 0""")).one()

    par_mois = _lignes(db, f"""
        SELECT EXTRACT(MONTH FROM d.date_emission)::int AS mois, SUM(t.total_ttc) AS facture
          FROM documents d JOIN v_totaux_document t ON t.id_document = d.id_document
         WHERE d.type_document = 'facture' AND d.statut IN {VIVANTES}
           AND EXTRACT(YEAR FROM d.date_emission) = :annee
         GROUP BY mois ORDER BY mois""", annee=annee)

    meilleurs = _lignes(db, f"""
        SELECT c.code_client, c.nom_client, SUM(t.total_ttc) AS facture
          FROM documents d
          JOIN v_totaux_document t ON t.id_document = d.id_document
          JOIN clients c ON c.code_client = d.code_client
         WHERE d.type_document = 'facture' AND d.statut IN {VIVANTES}
         GROUP BY c.code_client, c.nom_client ORDER BY facture DESC LIMIT 5""")

    return {
        "annee": annee,
        "devis_par_statut": [{"statut": r["statut"], "nombre": r["nombre"]} for r in devis],
        "factures_par_statut": [
            {"statut": r["statut"], "nombre": r["nombre"], "total_ttc": _entier(r["total_ttc"])} for r in factures
        ],
        "total_facture_ttc": _entier(totaux.facture),
        "total_regle": _entier(totaux.regle),
        "reste_a_encaisser": _entier(totaux.reste),
        "factures_en_retard": {"nombre": retard.nombre, "montant": _entier(retard.montant)},
        "facture_par_mois": [{"mois": r["mois"], "facture": _entier(r["facture"])} for r in par_mois],
        "meilleurs_clients": [
            {"code_client": r["code_client"], "nom_client": r["nom_client"], "facture": _entier(r["facture"])}
            for r in meilleurs
        ],
    }
