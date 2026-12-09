"""Matrice des droits : qui a le droit de faire quoi (RG-19, EF-14).

Les règles sont lues de haut en bas : la première qui correspond à la méthode HTTP
et au chemin décide. Sans règle correspondante, seul l'administrateur est autorisé
(refus par défaut).

Rôles :
  administrateur : tout.
  commercial     : clients, catalogue (articles), devis ; lecture du reste.
  comptable      : factures, avoirs, règlements, conversion d'un devis en facture,
                   exports ; lecture du reste.
"""
import re
from typing import Optional, Set

ADMIN = "administrateur"
COMMERCIAL = "commercial"
COMPTABLE = "comptable"
TOUS = {ADMIN, COMMERCIAL, COMPTABLE}

LECTURE = {"GET", "HEAD"}
ECRITURE = {"POST", "PUT", "PATCH", "DELETE"}

# (méthodes concernées ou None pour toutes, chemin complet en expression régulière, rôles autorisés)
REGLES = [
    (None, r"/auth/(moi|mot-de-passe)", TOUS),
    (None, r"/utilisateurs(/.*)?", {ADMIN}),
    (None, r"/journal(/.*)?", {ADMIN}),
    (LECTURE, r"/entreprise", TOUS),
    (ECRITURE, r"/entreprise", {ADMIN}),
    (LECTURE, r"/(familles|unites|taux-tva)(/.*)?", TOUS),
    (ECRITURE, r"/(familles|unites|taux-tva)(/.*)?", {ADMIN}),
    (LECTURE, r"/articles(/.*)?", TOUS),
    (ECRITURE, r"/articles(/.*)?", {ADMIN, COMMERCIAL}),
    (LECTURE, r"/(clients|adresses)(/.*)?", TOUS),
    (ECRITURE, r"/(clients|adresses)(/.*)?", TOUS),
    (ECRITURE, r"/devis/\d+/convertir", {ADMIN, COMPTABLE}),
    (LECTURE, r"/devis(/.*)?", TOUS),
    (ECRITURE, r"/devis(/.*)?", {ADMIN, COMMERCIAL}),
    (LECTURE, r"/(factures|avoirs)(/.*)?", TOUS),
    (ECRITURE, r"/(factures|avoirs)(/.*)?", {ADMIN, COMPTABLE}),
    (LECTURE, r"/tableau-de-bord(/.*)?", TOUS),
    (LECTURE, r"/exports(/.*)?", {ADMIN, COMPTABLE}),
]


def roles_autorises(methode: str, chemin: str) -> Set[str]:
    for methodes, motif, roles in REGLES:
        if (methodes is None or methode.upper() in methodes) and re.fullmatch(motif, chemin):
            return roles
    return {ADMIN}


def autorise(methode: str, chemin: str, role: Optional[str]) -> bool:
    return role in roles_autorises(methode, chemin)
