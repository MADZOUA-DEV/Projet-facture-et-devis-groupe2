# Sauvegarde et restauration de la base (EBD-14)

Outils : `pg_dump` et `pg_restore` (installés avec PostgreSQL). Les commandes
s'exécutent dans le terminal, depuis le dossier du projet. Les mots de passe
ci-dessous sont ceux de développement (fictifs).

## 1. Sauvegarde

```
mkdir -p sauvegardes
PGPASSWORD=ProprioDev2026 pg_dump -U bd_proprietaire -h localhost -d factures_devis \
    -Fc -f sauvegardes/factures_devis_$(date +%Y%m%d_%H%M).dump
ls -lh sauvegardes
```

`-Fc` produit un fichier compressé au « format personnalisé », que `pg_restore`
sait relire. Il contient la structure (tables, contraintes, déclencheurs, vues,
fonctions, droits) et les données.

## 2. Vérifier le contenu de la sauvegarde

```
pg_restore -l sauvegardes/factures_devis_AAAAMMJJ_HHMM.dump | head -20
```

## 3. Test de restauration (sur une base vide, sans toucher à la vraie)

```
psql -U postgres -h localhost -d postgres -c "CREATE DATABASE factures_devis_restauration OWNER bd_proprietaire"
PGPASSWORD=ProprioDev2026 pg_restore -U bd_proprietaire -h localhost \
    -d factures_devis_restauration --no-owner sauvegardes/factures_devis_AAAAMMJJ_HHMM.dump
```

Comparer les effectifs des deux bases (les résultats doivent être identiques) :

```
for base in factures_devis factures_devis_restauration; do
  PGPASSWORD=ProprioDev2026 psql -U bd_proprietaire -h localhost -d $base -t -c \
    "SELECT '$base', (SELECT COUNT(*) FROM documents), (SELECT COUNT(*) FROM lignes), (SELECT COUNT(*) FROM reglements)"
done
```

Nettoyage de la base de test :

```
psql -U postgres -h localhost -d postgres -c "DROP DATABASE factures_devis_restauration"
```

## 4. Restauration réelle (après un incident)

1. Arrêter l'application.
2. Recréer une base vide : `DROP DATABASE factures_devis;` puis
   `CREATE DATABASE factures_devis OWNER bd_proprietaire;` (avec le compte
   `postgres`).
3. `pg_restore -U bd_proprietaire -h localhost -d factures_devis --no-owner <fichier.dump>`
4. Relancer l'application et vérifier les effectifs.

## 5. Bonnes pratiques

- Sauvegarder avant chaque changement de schéma et avant chaque rendu.
- Conserver au moins la dernière sauvegarde hors de la machine.
- Les sauvegardes ne sont pas envoyées sur GitHub (dossier `sauvegardes/` dans
  `.gitignore`).
