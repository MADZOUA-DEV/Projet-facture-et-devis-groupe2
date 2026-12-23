"""Crée le premier compte administrateur lors d'une installation neuve.

Utilisation (depuis la racine du projet, environnement Python activé) :
    ADMIN_PASSWORD='un mot de passe solide' python scripts/creer_admin.py
Variables facultatives : ADMIN_LOGIN (défaut « admin »), ADMIN_NOM, ADMIN_PASSWORD (8 caractères
minimum). Sans ADMIN_PASSWORD, rien n'est créé : l'écran de premier lancement s'en charge. Ne fait rien si des utilisateurs existent déjà : le script
est donc sans danger à relancer (par exemple à chaque démarrage de Docker).
"""
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from app.database import SessionLocal  # noqa: E402
from app.models import Utilisateur  # noqa: E402
from app.securite import hacher_mot_de_passe  # noqa: E402


def main() -> int:
    mot_de_passe = os.getenv("ADMIN_PASSWORD", "")
    with SessionLocal() as db:
        if db.query(Utilisateur).first() is not None:
            print("Des utilisateurs existent déjà : aucun compte créé.")
            return 0
        if len(mot_de_passe) < 8:
            # Cas normal d'une installation neuve : l'écran de premier lancement (navigateur)
            # demandera les informations de l'entreprise et le mot de passe administrateur.
            print("Aucun ADMIN_PASSWORD valide : l'installation se terminera dans le navigateur.")
            return 0
        db.add(Utilisateur(
            login=os.getenv("ADMIN_LOGIN", "admin"),
            nom_utilisateur=os.getenv("ADMIN_NOM", "Administrateur"),
            hash_mot_de_passe=hacher_mot_de_passe(mot_de_passe),
            role="administrateur",
            actif=True,
        ))
        db.commit()
        print("Compte administrateur créé : " + os.getenv("ADMIN_LOGIN", "admin"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
