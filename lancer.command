#!/bin/bash
# Lanceur Mac / Linux : vérifie Docker, crée .env avec des mots de passe aléatoires
# (au premier lancement), construit et démarre l'application, puis ouvre le navigateur.
# Dans le Terminal :  bash lancer.command
cd "$(dirname "$0")" || exit 1
pause() { read -r -p "Appuyez sur Entrée pour fermer." _; }

if ! command -v docker >/dev/null 2>&1; then
  echo "Docker n'est pas installé. Téléchargez Docker Desktop : https://www.docker.com/products/docker-desktop/"
  pause; exit 1
fi
if ! docker info >/dev/null 2>&1; then
  echo "Docker est installé mais pas démarré. Ouvrez Docker Desktop, attendez qu'il soit prêt, puis relancez."
  pause; exit 1
fi

if [ ! -f .env ]; then
  echo "Première utilisation : création de vos réglages."
  {
    echo "OWNER_DB_PASSWORD=$(openssl rand -hex 16)"
    echo "APP_DB_PASSWORD=$(openssl rand -hex 16)"
    echo "LECTURE_DB_PASSWORD=$(openssl rand -hex 16)"
    echo "SECRET_KEY=$(openssl rand -hex 32)"
    echo "CHARGER_DEMO=0"
  } > .env
  chmod 600 .env
  echo "Réglages enregistrés dans .env (ne le partagez jamais)."
  echo "Le navigateur vous demandera les informations de votre entreprise et le mot de passe administrateur."
elif ! grep -q '^OWNER_DB_PASSWORD=' .env; then
  echo "Ce dossier contient déjà un fichier .env qui n'est pas celui de Docker (il sert à une autre installation)."
  echo "Pour ne pas l'écraser, lancez ce lanceur depuis une COPIE du projet, dans un autre dossier."
  pause; exit 1
fi

echo "Construction et démarrage (le premier lancement peut durer plusieurs minutes)..."
docker compose up -d --build || { echo "Échec du démarrage."; pause; exit 1; }

echo "Attente de l'application..."
for _ in $(seq 1 90); do
  if curl -fs http://127.0.0.1:8000/ >/dev/null 2>&1; then break; fi
  sleep 2
done
URL="http://127.0.0.1:8000/interface/"
echo "Application prête : $URL"
if command -v open >/dev/null 2>&1; then open "$URL"; elif command -v xdg-open >/dev/null 2>&1; then xdg-open "$URL"; fi
echo "Pour arrêter : docker compose stop      Pour relancer : bash lancer.command"
pause
