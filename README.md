# Factures & Devis

Application web de gestion des **clients, articles, devis, factures, règlements et avoirs**, avec PDF imprimable (modèle SELG2), calcul « au franc près » (FCFA), numérotation sans doublon et factures émises non modifiables. Projet pédagogique de l'ENSPY (groupe 2).

- **Back end** : Python, FastAPI, SQLAlchemy, PostgreSQL (les règles de gestion sont dans la base : contraintes, déclencheurs, vues)
- **Front end** : HTML, CSS, JavaScript (aucune compilation), servi par le même serveur
- **Données** : stockées sur **votre** ordinateur ; rien n'est envoyé à un service extérieur

> **Avertissement.** Logiciel fourni « tel quel » (licence MIT), issu d'un projet d'étude. Avant tout usage professionnel, vérifiez que les mentions de vos factures, le taux de TVA et vos obligations comptables correspondent à votre réglementation. Faites des sauvegardes.

## 0. Installation rapide (lanceur)

Prérequis : seulement **Docker Desktop** (https://www.docker.com/products/docker-desktop/). Ni PostgreSQL ni Python à installer.

1. Téléchargez le projet (bouton vert « Code » > « Download ZIP ») et décompressez-le **dans un dossier à part**.
2. Lancez le lanceur :
   - **Mac / Linux** : dans le Terminal, `bash lancer.command`.
   - **Windows** : double-clic sur `lancer.bat`.
3. Les secrets techniques sont générés au hasard dans `.env` (ne jamais partager ce fichier).
4. Le premier lancement **construit** l'application : comptez plusieurs minutes et une connexion Internet stable. Le navigateur s'ouvre ensuite sur http://127.0.0.1:8000/interface/ : au **premier lancement**, un assistant en deux étapes demande les informations de votre entreprise, puis le compte administrateur (identifiant et mot de passe de votre choix).

Arrêt : `docker compose stop`. Relance : le même lanceur (vos données sont conservées).

## 1. Installation avec Docker (recommandée)

**Prérequis** : [Docker Desktop](https://www.docker.com/products/docker-desktop/) installé et lancé (Windows, Mac ou Linux), et le projet téléchargé (bouton *Code → Download ZIP* sur GitHub, ou `git clone`).

1. Ouvrez un terminal dans le dossier du projet.
2. Copiez le fichier de réglages :
   - Mac / Linux : `cp .env.example .env`
   - Windows (PowerShell) : `copy .env.example .env`
3. Ouvrez `.env` dans un éditeur et **remplacez toutes les valeurs** : mots de passe, clé secrète (32 caractères minimum), mot de passe du premier administrateur. Évitez `@ : / # ? %` dans les mots de passe.
   Pour générer une clé secrète : `python3 -c "import secrets; print(secrets.token_urlsafe(48))"`
4. Lancez :
   ```
   docker compose up --build
   ```
   La première fois, le téléchargement et la création de la base prennent quelques minutes.
5. Ouvrez **http://127.0.0.1:8000/interface/** puis suivez l'assistant de premier lancement (entreprise, puis compte administrateur). Si vous avez renseigné `ADMIN_PASSWORD` dans `.env`, le compte est déjà créé : connectez-vous avec `ADMIN_LOGIN` / `ADMIN_PASSWORD`.
6. Dans l'application : renseignez votre entreprise (écran **Entreprise**), vos familles et articles, puis créez les comptes de vos collaborateurs (écran **Utilisateurs**, rôles : administrateur, commercial, comptable).

Commandes utiles :

| Action | Commande |
|---|---|
| Arrêter (les données sont conservées) | `docker compose stop` |
| Redémarrer | `docker compose up -d` |
| Voir les messages du serveur | `docker compose logs -f app` |
| Mettre à jour après un nouveau téléchargement du projet | `docker compose up --build -d` |
| **Tout effacer, données comprises** | `docker compose down -v` |

Documentation interactive de l'API (pour développeurs) : http://127.0.0.1:8000/docs

### Essayer avec des données fictives
Dans `.env`, mettez `CHARGER_DEMO=1`, puis (base neuve) `docker compose down -v` et `docker compose up --build`. Le compte `admin` / `Admin2026` est alors créé avec 25 clients, 80 articles, des devis et des factures fictifs. **N'utilisez jamais ce mode pour de vraies données** : le mot de passe est public.

### Sauvegarde et restauration
```
docker compose exec -T db pg_dump -U bd_proprietaire factures_devis > sauvegarde.sql
```
Conservez ce fichier ailleurs (il contient vos données ; ne le publiez jamais). Voir aussi `docs/sauvegarde_restauration.md`.

### Accès depuis d'autres ordinateurs
Par défaut, l'application n'est accessible que depuis **votre** ordinateur (`127.0.0.1`). Pour l'ouvrir à un réseau local, remplacez dans `docker-compose.yml` la ligne `"127.0.0.1:8000:8000"` par `"8000:8000"`. Ne l'exposez pas sur Internet sans HTTPS (reverse proxy comme Caddy ou Nginx) et sans mots de passe solides.

## 2. Installation manuelle (sans Docker)

Prérequis : Python 3.9 ou plus, PostgreSQL 16 ou plus.

```bash
python3 -m venv venv && source venv/bin/activate      # Windows : venv\Scripts\activate
pip install -r requirements.txt
```

Créez la base et les rôles (dans `psql`, en administrateur PostgreSQL) :

```sql
CREATE ROLE bd_proprietaire LOGIN PASSWORD '...';
CREATE ROLE app_factures    LOGIN PASSWORD '...';
CREATE ROLE lecture_compta  LOGIN PASSWORD '...';
CREATE DATABASE factures_devis OWNER bd_proprietaire;
```

Chargez les scripts, dans cet ordre, avec le propriétaire :

```bash
for f in 01_schema 02_contraintes_triggers 03_vues_fonctions 06_roles_droits 08_donnees_initiales; do
  psql -U bd_proprietaire -h localhost -d factures_devis -f sql/$f.sql
done
```

Créez le fichier `.env` (modèle : `.env.example`) avec au minimum `DATABASE_URL` et `SECRET_KEY`, puis le premier administrateur et lancez le serveur :

```bash
ADMIN_PASSWORD='un mot de passe solide' python scripts/creer_admin.py
python -m uvicorn app.main:app
```

Ouvrez http://127.0.0.1:8000/interface/

> `01_schema.sql` **efface** les tables existantes : ne le relancez jamais sur une base qui contient des données.

## 3. Polices des PDF
Les PDF utilisent Liberation Sans (licence libre SIL OFL), fournie dans `static/polices/`. Sans ces fichiers, le programme se rabat sur Helvetica.

## 4. Structure du projet

| Dossier | Contenu |
|---|---|
| `app/` | API FastAPI : routes, calculs, PDF, authentification, droits |
| `frontend/` | Interface web (HTML, CSS, JavaScript) |
| `sql/` | Scripts de la base : schéma (01), règles (02), vues et émission (03), données de test (04), requêtes (05), droits (06), index (07), données initiales (08) |
| `static/` | Logo, cachet, signature, polices |
| `scripts/` | `creer_admin.py` : premier administrateur |
| `docker/`, `Dockerfile`, `docker-compose.yml` | Installation en une commande |
| `tests/`, `docs/` | Recette (CT-01 à CT-06) et documentation |

## 5. Tests de recette
```bash
python tests/ct01_ct02_calculs.py     # calculs et montant en lettres (CT-01, CT-02)
bash tests/recette_ct.sh              # règles de la base (CT-01, CT-03 à CT-06), sur une base jetable
```
Détails : `docs/recette_CT.md`.

## 6. Sécurité : l'essentiel
- Ne publiez jamais `.env` ni vos sauvegardes.
- Changez tous les mots de passe d'exemple ; supprimez les comptes inutiles.
- Une facture émise ne peut plus être modifiée ni supprimée (règle RG-15) ; on la corrige par un avoir.
- Trois rôles : administrateur (tout), commercial (devis), comptable (factures, règlements, avoirs, exports).

## 7. Licence
MIT : voir le fichier `LICENSE`.
