# RAPPORT DE RECETTE DE LA BASE DE DONNÉES

## Projet Factures & Devis — Groupe 2

**Établissement**  
ENSPY

**Auteur**  
Joël DOMENI

**Domaine**  
Base de données et validation des règles de gestion

**Environnement**  
Windows, Docker Desktop, PostgreSQL, Python

**Date**  
À compléter

---

## 1. Introduction

Dans le cadre du projet collectif de gestion des factures et devis du groupe 2, notre contribution porte sur la validation de certaines règles de gestion du système.

Ce travail présente les procédures de recette, les résultats obtenus et les éléments de preuve associés aux cas CT-02 et CT-06.

La recette vise à vérifier la conversion des montants en lettres et la fiabilité de la numérotation des factures lors d’émissions concurrentes.

## 2. Objectifs

Les objectifs de cette contribution sont les suivants.

- Vérifier la conversion des montants numériques en lettres.
- Contrôler les cas particuliers de l’écriture des nombres en français.
- Vérifier l’unicité des numéros de facture.
- Examiner la continuité de la numérotation.
- Conserver les résultats nécessaires à la validation par le groupe.

## 3. CT-02 — Conversion du montant en lettres

### 3.1. Objectif

Vérifier que la fonction de conversion produit les formes littérales attendues pour différents montants.

### 3.2. Méthode

Une recette automatisée a été préparée dans le fichier `tests/ct02_montants.py`.

Elle utilise la fonction `nombre_en_lettres` du module `app/calculs.py`.

Chaque valeur obtenue est comparée à une valeur attendue. Le programme affiche un verdict pour chaque cas.

### 3.3. Résultats

| Nombre | Résultat attendu | Verdict |
|---:|---|---|
| 0 | zéro | OK |
| 1 | un | OK |
| 19 | dix-neuf | OK |
| 21 | vingt et un | OK |
| 70 | soixante-dix | OK |
| 71 | soixante et onze | OK |
| 80 | quatre-vingts | OK |
| 81 | quatre-vingt-un | OK |
| 91 | quatre-vingt-onze | OK |
| 100 | cent | OK |
| 200 | deux cents | OK |
| 1 000 | mille | OK |
| 200 000 | deux cent mille | OK |
| 1 000 000 | un million | OK |

### 3.4. Bilan

| Indicateur | Résultat |
|---|---:|
| Cas exécutés | 14 |
| Cas réussis | 14 |
| Cas échoués | 0 |
| Taux de réussite | 100 % |

**Verdict CT-02 — Réussi pour les 14 cas exécutés.**

### 3.5. Preuve

Le fichier `tests/resultats_ct02.txt` contient la sortie de la recette.

## 4. CT-06 — Numérotation des factures en concurrence

### 4.1. Objectif

Vérifier que plusieurs émissions de factures ne produisent pas de numéros identiques et que la séquence attribuée au lot contrôlé est continue.

### 4.2. Méthode

La recette utilise trois scripts SQL.

| Fichier | Rôle |
|---|---|
| `tests/preparer_ct06.sql` | Préparer un lot de 20 factures de test |
| `tests/session_ct06.sql` | Émettre les factures d’une session |
| `tests/verifier_ct06.sql` | Contrôler les numéros et le compteur |

Les deux sessions A et B sont lancées dans des fenêtres distinctes.

Les sorties permettent de relever les heures de début et de fin et les numéros attribués.

### 4.3. Résultats du lot contrôlé

| Indicateur | Résultat observé |
|---|---:|
| Factures contrôlées | 20 |
| Factures numérotées | 20 |
| Numéros distincts | 20 |
| Années concernées | 1 |
| Premier numéro de la séquence | 1 |
| Dernier numéro de la séquence | 20 |
| Continuité | Vraie |

Le bilan enregistré indique également un compteur de facture égal à 20 pour l’année 2026.

### 4.4. Validation de la concurrence

Le chevauchement des sessions doit être confirmé à partir des heures enregistrées dans `session_A.txt` et `session_B.txt`.

**Chevauchement constaté**  
À compléter après lecture des deux journaux.

### 4.5. Verdict

Les contrôles d’unicité et de continuité du lot sont réussis.

Le verdict complet de CT-06 dépend également de la confirmation du chevauchement des sessions.

### 4.6. Éléments de preuve

- `session_A.txt`
- `session_B.txt`
- `bilan_ct06.txt`

## 5. Synthèse

| Cas | Objet | État |
|---|---|---|
| CT-02 | Montant en lettres | Réussi, 14/14 |
| CT-06 | Numérotation des factures | Unicité et continuité validées |
| EBD-14 | Sauvegarde et restauration | À réaliser |

## 6. Conclusion

La recette CT-02 confirme la conformité des résultats pour les quatorze valeurs sélectionnées.

Le lot CT-06 présente vingt factures numérotées avec vingt numéros distincts et une séquence continue.

La validation complète du scénario concurrent doit être confirmée par l’examen des journaux des deux sessions.

La prochaine étape concerne la sauvegarde et la restauration de la base de données dans le cadre de EBD-14.

---

## 7. Annexes

### Annexe A — Résultats CT-02

![Résultats des 14 cas CT-02](annexes_ct02_ct06/ct02.png)

### Annexe B — Résultats CT-06

![Bilan des 20 factures CT-06](annexes_ct02_ct06/ct06.png)

**Rédigé par Joël DOMENI**  
Projet Factures & Devis — Groupe 2