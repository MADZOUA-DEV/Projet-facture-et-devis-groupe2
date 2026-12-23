#!/bin/sh
# Démarrage du conteneur de l'application :
# 1) crée le premier administrateur (si aucun utilisateur n'existe), 2) lance le serveur.
# La base elle-même est installée avant, par le service « init » (docker-compose.yml).
set -e
python scripts/creer_admin.py
exec python -m uvicorn app.main:app --host 0.0.0.0 --port 8000
