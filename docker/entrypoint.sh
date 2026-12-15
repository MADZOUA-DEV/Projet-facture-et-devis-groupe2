#!/bin/sh
# Démarrage du conteneur de l'application :
# 1) installe la base si c'est la première fois, 2) crée le premier administrateur
# (si aucun utilisateur n'existe), 3) lance le serveur.
set -e
sh docker/initialiser_base.sh
python scripts/creer_admin.py
exec python -m uvicorn app.main:app --host 0.0.0.0 --port 8000
