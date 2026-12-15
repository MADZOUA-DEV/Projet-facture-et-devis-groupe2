#!/bin/sh
# Première installation : crée les rôles SQL, charge les scripts SQL et les données de départ.
# Lancé par entrypoint.sh à chaque démarrage de l'application ; ne fait rien si l'installation
# est déjà terminée (la base garde la mention « installation terminee »).
# Se lance avec « sh » : aucune permission d'exécution n'est nécessaire.
set -e
export PGHOST="${DB_HOST:-db}" PGPORT="${DB_PORT:-5432}" PGUSER=bd_proprietaire
export PGPASSWORD="$OWNER_DB_PASSWORD" PGDATABASE=factures_devis
export PGOPTIONS="-c client_min_messages=warning"
SQL_DIR="${SQL_DIR:-/srv/app/sql}"

# Attendre que PostgreSQL accepte les connexions (jusqu'à 2 minutes)
essais=0
until pg_isready -q; do
  essais=$((essais + 1))
  if [ "$essais" -ge 60 ]; then echo "PostgreSQL ne répond pas." >&2; exit 1; fi
  sleep 2
done

FAIT=$(psql -tA -c "SELECT COALESCE(shobj_description(oid, 'pg_database'), '') FROM pg_database WHERE datname = current_database()")
if [ "$FAIT" = "installation terminee" ]; then
  echo "Base déjà installée."
  exit 0
fi

echo "Première installation de la base..."
# Rôles de l'application (les mots de passe passent par des variables psql, jamais collés dans le SQL)
psql -v ON_ERROR_STOP=1 -q -v app_pw="$APP_DB_PASSWORD" -v lecture_pw="$LECTURE_DB_PASSWORD" <<'EOSQL'
SELECT 'CREATE ROLE app_factures LOGIN' WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_factures') \gexec
SELECT 'CREATE ROLE lecture_compta LOGIN' WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'lecture_compta') \gexec
SELECT format('ALTER ROLE app_factures PASSWORD %L', :'app_pw') \gexec
SELECT format('ALTER ROLE lecture_compta PASSWORD %L', :'lecture_pw') \gexec
EOSQL

for f in 01_schema 02_contraintes_triggers 03_vues_fonctions 06_roles_droits; do
  echo "  - $f.sql"
  psql -v ON_ERROR_STOP=1 -q -f "$SQL_DIR/$f.sql" > /dev/null
done

if [ "${CHARGER_DEMO:-0}" = "1" ]; then DONNEES=04_donnees_test; else DONNEES=08_donnees_initiales; fi
echo "  - $DONNEES.sql"
psql -v ON_ERROR_STOP=1 -q -f "$SQL_DIR/$DONNEES.sql" > /dev/null

psql -v ON_ERROR_STOP=1 -q -c "COMMENT ON DATABASE factures_devis IS 'installation terminee'"
echo "Installation de la base terminée."
