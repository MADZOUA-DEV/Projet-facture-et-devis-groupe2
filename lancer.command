#!/bin/bash
# Lanceur Mac / Linux : vérifie Docker, crée .env avec des mots de passe aléatoires
# (au premier lancement), démarre l'application et ouvre le navigateur.
# Mac : double-clic (clic droit > Ouvrir la première fois), ou dans le Terminal : bash lancer.command
cd "$(dirname "$0")" || exit 1

if ! command -v docker >/dev/null 2>&1; then
  echo "Docker n'est pas installé. Téléchargez Docker Desktop : https://www.docker.com/products/docker-desktop/"
  read -r -p "Appuyez sur Entrée pour fermer." _; exit 1
fi
if ! docker info >/dev/null 2>&1; then
  echo "Docker est installé mais pas démarré. Ouvrez Docker Desktop, attendez que la baleine soit stable, puis relancez."
  read -r -p "Appuyez sur Entrée pour fermer." _; exit 1
fi

if [ ! -f .env ]; then
  echo "Première utilisation : création de vos réglages."
  while true; do
    read -r -s -p "Choisissez le mot de passe de l'administrateur (8 caractères minimum, lettres et chiffres seulement) : " MDP; echo
    if echo "$MDP" | grep -Eq '^[A-Za-z0-9]{8,}$'; then break; fi
    echo "Mot de passe refusé : 8 caractères minimum, lettres et chiffres uniquement."
  done
  {
    echo "OWNER_DB_PASSWORD=$(openssl rand -hex 16)"
    echo "APP_DB_PASSWORD=$(openssl rand -hex 16)"
    echo "LECTURE_DB_PASSWORD=$(openssl rand -hex 16)"
    echo "SECRET_KEY=$(openssl rand -hex 32)"
    echo "ADMIN_LOGIN=admin"
    echo "ADMIN_NOM=Administrateur"
    echo "ADMIN_PASSWORD=$MDP"
    echo "CHARGER_DEMO=0"
  } > .env
  chmod 600 .env
  echo "Réglages enregistrés dans .env (ne le partagez jamais). Identifiant : admin"
fi

echo "Démarrage (le premier lancement télécharge les images, soyez patient)..."
docker compose -f docker-compose.release.yml up -d || { echo "Échec du démarrage."; read -r -p "Entrée pour fermer." _; exit 1; }

echo "Attente de l'application..."
for _ in $(seq 1 90); do
  if curl -fs http://127.0.0.1:8000/ >/dev/null 2>&1; then break; fi
  sleep 2
done
URL="http://127.0.0.1:8000/interface/"
echo "Application prête : $URL"
if command -v open >/dev/null 2>&1; then open "$URL"; elif command -v xdg-open >/dev/null 2>&1; then xdg-open "$URL"; fi
echo "Pour arrêter : docker compose -f docker-compose.release.yml stop"
read -r -p "Appuyez sur Entrée pour fermer cette fenêtre." _
