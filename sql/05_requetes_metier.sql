-- ============================================================================
-- 05_requetes_metier.sql : dix requêtes métier commentées (EBD-13)
-- Exécution :
--   psql -U bd_proprietaire -h localhost -d factures_devis -f sql/05_requetes_metier.sql
-- Définitions utilisées :
--   « facture valide » = facture émise, partiellement payée ou payée
--                        (ni brouillon, ni annulée par avoir) ;
--   montants en FCFA entiers, calculés par les vues v_totaux_document,
--   v_montants_lignes et v_reste_a_payer (script 03, règles du §8).
-- ============================================================================
\encoding UTF8

-- ----------------------------------------------------------------------------
-- Q1. Chiffre d'affaires mensuel
-- Question : combien facturons-nous chaque mois (HT net, TVA, TTC) ?
-- Utilité  : tableau de bord (EF-15), suivi de l'activité.
-- ----------------------------------------------------------------------------
SELECT to_char(d.date_emission, 'YYYY-MM') AS mois,
       COUNT(*)                            AS nb_factures,
       SUM(t.ht_net)                       AS ca_ht,
       SUM(t.montant_tva)                  AS tva,
       SUM(t.total_ttc)                    AS ca_ttc
  FROM documents d
  JOIN v_totaux_document t ON t.id_document = d.id_document
 WHERE d.type_document = 'facture'
   AND d.statut IN ('emise', 'partiellement_payee', 'payee')
 GROUP BY to_char(d.date_emission, 'YYYY-MM')
 ORDER BY mois;

-- ----------------------------------------------------------------------------
-- Q2. Chiffre d'affaires par client et par mois
-- Question : quel client a été facturé de quel montant, mois par mois ?
-- Utilité  : relation commerciale, relances ciblées.
-- ----------------------------------------------------------------------------
SELECT c.code_client,
       c.nom_client,
       to_char(d.date_emission, 'YYYY-MM') AS mois,
       SUM(t.total_ttc)                    AS ca_ttc
  FROM documents d
  JOIN clients c           ON c.code_client = d.code_client
  JOIN v_totaux_document t ON t.id_document = d.id_document
 WHERE d.type_document = 'facture'
   AND d.statut IN ('emise', 'partiellement_payee', 'payee')
 GROUP BY c.code_client, c.nom_client, to_char(d.date_emission, 'YYYY-MM')
 ORDER BY mois, ca_ttc DESC;

-- ----------------------------------------------------------------------------
-- Q3. Les cinq meilleurs clients
-- Question : qui rapporte le plus (TTC facturé sur la période) ?
-- Utilité  : tableau de bord (EF-15, « top 5 clients »).
-- ----------------------------------------------------------------------------
SELECT c.code_client,
       c.nom_client,
       COUNT(*)         AS nb_factures,
       SUM(t.total_ttc) AS ca_ttc
  FROM documents d
  JOIN clients c           ON c.code_client = d.code_client
  JOIN v_totaux_document t ON t.id_document = d.id_document
 WHERE d.type_document = 'facture'
   AND d.statut IN ('emise', 'partiellement_payee', 'payee')
 GROUP BY c.code_client, c.nom_client
 ORDER BY ca_ttc DESC
 LIMIT 5;

-- ----------------------------------------------------------------------------
-- Q4. Les dix articles les plus vendus
-- Question : quels articles génèrent le plus de chiffre d'affaires ?
-- Règle    : quantité vendue = quantité (fourniture) ou jours x personnes
--            (main-d'oeuvre) ; montant HT avant remise globale.
-- ----------------------------------------------------------------------------
SELECT a.ref_article,
       a.designation,
       SUM(CASE WHEN a.nature_article = 'main_oeuvre'
                THEN COALESCE(l.nb_jours, 0) * COALESCE(l.nb_personnes, 0)
                ELSE l.quantite END) AS quantite_vendue,
       SUM(m.montant_ligne)          AS montant_ht
  FROM lignes l
  JOIN v_montants_lignes m ON m.id_document = l.id_document
                          AND m.num_section = l.num_section
                          AND m.num_ligne   = l.num_ligne
  JOIN articles a  ON a.ref_article = l.ref_article
  JOIN documents d ON d.id_document = l.id_document
 WHERE d.type_document = 'facture'
   AND d.statut IN ('emise', 'partiellement_payee', 'payee')
 GROUP BY a.ref_article, a.designation
 ORDER BY montant_ht DESC
 LIMIT 10;

-- ----------------------------------------------------------------------------
-- Q5. Répartition du chiffre d'affaires par famille d'articles
-- Question : quelle part représente chaque famille (câblage, éclairage...) ?
-- Utilité  : orientation du catalogue et des achats.
-- ----------------------------------------------------------------------------
SELECT f.libelle_famille,
       SUM(m.montant_ligne) AS ca_ht,
       ROUND(100.0 * SUM(m.montant_ligne) / SUM(SUM(m.montant_ligne)) OVER (), 1) AS part_pct
  FROM lignes l
  JOIN v_montants_lignes m ON m.id_document = l.id_document
                          AND m.num_section = l.num_section
                          AND m.num_ligne   = l.num_ligne
  JOIN articles a  ON a.ref_article = l.ref_article
  JOIN familles f  ON f.code_famille = a.code_famille
  JOIN documents d ON d.id_document = l.id_document
 WHERE d.type_document = 'facture'
   AND d.statut IN ('emise', 'partiellement_payee', 'payee')
 GROUP BY f.libelle_famille
 ORDER BY ca_ht DESC;

-- ----------------------------------------------------------------------------
-- Q6. Devis à relancer
-- Question : quels devis envoyés depuis plus de 15 jours attendent encore une
--            réponse du client ?
-- Utilité  : tableau de bord (EF-15, « devis en attente de plus de 15 jours »).
-- ----------------------------------------------------------------------------
SELECT d.numero,
       c.nom_client,
       d.date_emission,
       CURRENT_DATE - d.date_emission AS jours_attente,
       t.total_ttc
  FROM documents d
  JOIN clients c           ON c.code_client = d.code_client
  JOIN v_totaux_document t ON t.id_document = d.id_document
 WHERE d.type_document = 'devis'
   AND d.statut = 'envoye'
   AND d.date_emission < CURRENT_DATE - 15
 ORDER BY d.date_emission;

-- ----------------------------------------------------------------------------
-- Q7. Factures impayées échues
-- Question : quelles factures ont dépassé leur échéance sans être soldées, et
--            combien reste-t-il à payer ?
-- Utilité  : relance des clients (EF-15).
-- ----------------------------------------------------------------------------
SELECT r.numero,
       c.nom_client,
       f.date_echeance,
       CURRENT_DATE - f.date_echeance AS jours_de_retard,
       r.total_ttc,
       r.total_regle,
       r.reste_a_payer
  FROM v_reste_a_payer r
  JOIN factures f  ON f.id_document = r.id_facture
  JOIN documents d ON d.id_document = r.id_facture
  JOIN clients c   ON c.code_client = d.code_client
 WHERE d.statut IN ('emise', 'partiellement_payee')
   AND f.date_echeance < CURRENT_DATE
   AND r.reste_a_payer > 0
 ORDER BY jours_de_retard DESC;

-- ----------------------------------------------------------------------------
-- Q8. Taux de transformation devis -> facture
-- Question : quelle part des devis émis donne lieu à au moins une facture ?
-- ----------------------------------------------------------------------------
SELECT COUNT(DISTINCT d.id_document)                                   AS devis_emis,
       COUNT(DISTINCT d.id_document) FILTER (WHERE d.statut = 'accepte') AS devis_acceptes,
       COUNT(DISTINCT f.id_devis)                                       AS devis_factures,
       ROUND(100.0 * COUNT(DISTINCT f.id_devis)
             / NULLIF(COUNT(DISTINCT d.id_document), 0), 1)             AS taux_transformation_pct
  FROM documents d
  LEFT JOIN factures f ON f.id_devis = d.id_document
 WHERE d.type_document = 'devis'
   AND d.statut <> 'brouillon';

-- ----------------------------------------------------------------------------
-- Q9. Créances par client
-- Question : combien chaque client nous doit-il encore (factures ouvertes) ?
-- ----------------------------------------------------------------------------
SELECT c.code_client,
       c.nom_client,
       COUNT(*)              AS nb_factures_ouvertes,
       SUM(r.reste_a_payer)  AS reste_a_payer
  FROM v_reste_a_payer r
  JOIN documents d ON d.id_document = r.id_facture
  JOIN clients c   ON c.code_client = d.code_client
 WHERE d.statut IN ('emise', 'partiellement_payee')
   AND r.reste_a_payer > 0
 GROUP BY c.code_client, c.nom_client
 ORDER BY reste_a_payer DESC;

-- ----------------------------------------------------------------------------
-- Q10. Délai moyen de paiement
-- Question : en combien de jours, en moyenne, une facture est-elle soldée
--            (du jour d'émission au dernier règlement) ?
-- ----------------------------------------------------------------------------
SELECT COUNT(*)                                          AS nb_factures_payees,
       ROUND(AVG(p.dernier_reglement - d.date_emission), 1) AS delai_moyen_jours
  FROM (SELECT id_facture, MAX(date_reglement) AS dernier_reglement
          FROM reglements
         GROUP BY id_facture) p
  JOIN documents d ON d.id_document = p.id_facture
 WHERE d.statut = 'payee';
