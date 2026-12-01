"""Outils de sécurité : hachage des mots de passe (bibliothèque standard)."""
import hashlib
import hmac
import os

ITERATIONS = 200_000


def hacher_mot_de_passe(mot_de_passe: str) -> str:
    """Retourne 'sel$empreinte' : le mot de passe n'est jamais stocké en clair."""
    sel = os.urandom(16)
    empreinte = hashlib.pbkdf2_hmac("sha256", mot_de_passe.encode("utf-8"), sel, ITERATIONS)
    return f"{sel.hex()}${empreinte.hex()}"


def verifier_mot_de_passe(mot_de_passe: str, hash_stocke: str) -> bool:
    sel_hex, empreinte_hex = hash_stocke.split("$")
    calcul = hashlib.pbkdf2_hmac(
        "sha256", mot_de_passe.encode("utf-8"), bytes.fromhex(sel_hex), ITERATIONS
    )
    return hmac.compare_digest(calcul, bytes.fromhex(empreinte_hex))
