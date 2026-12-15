-- ============================================================================
-- 07_index_explain.sql : index justifiés par EXPLAIN (EBD-09)
-- Exécution :
--   psql -U bd_proprietaire -h localhost -d factures_devis -f sql/07_index_explain.sql
--
-- Démarche : le jeu de test est trop petit (quelques dizaines de lignes) pour
-- que PostgreSQL ait besoin d'index. Pour chaque index, on reproduit donc la
-- table concernée sous forme TEMPORAIRE avec un volume réaliste (300 000 à
-- 500 000 lignes), on lit le plan SANS l'index, on crée l'index, puis on lit le
-- plan AVEC l'index. Les tables temporaires disparaissent à la fin de la session.
-- À la fin, les index sont créés pour de bon sur les vraies tables.
-- À conserver pour le rapport : les lignes « Seq Scan » (avant) et « Index Scan »
-- ou « Bitmap Index Scan » (après), avec les temps d'exécution (Execution Time).
-- ============================================================================
\encoding UTF8
SELECT setseed(0.42);

-- ----------------------------------------------------------------------------
-- Index 1 : reglements (id_facture)
-- Requête : somme des règlements d'une facture. Elle sert au déclencheur
-- fn_controle_reglement (à chaque règlement) et à la vue v_reste_a_payer.
-- PostgreSQL ne crée pas d'index sur une clé étrangère : sans lui, chaque
-- règlement parcourt toute la table.
-- ----------------------------------------------------------------------------
CREATE TEMP TABLE bench_reglements AS
SELECT g AS num_reglement,
       1 + (random() * 20000)::int AS id_facture,
       DATE '2026-01-01' + (random() * 300)::int AS date_reglement,
       (1000 + (random() * 900000)::int)::numeric(14,0) AS montant
  FROM generate_series(1, 300000) AS g;
ANALYZE bench_reglements;

\echo '=== Index 1 : AVANT (sans index) ==='
EXPLAIN (ANALYZE)
SELECT COALESCE(SUM(montant), 0) FROM bench_reglements WHERE id_facture = 4242;

CREATE INDEX bench_idx_reglements_facture ON bench_reglements (id_facture);
ANALYZE bench_reglements;

\echo '=== Index 1 : APRÈS (index sur id_facture) ==='
EXPLAIN (ANALYZE)
SELECT COALESCE(SUM(montant), 0) FROM bench_reglements WHERE id_facture = 4242;

-- ----------------------------------------------------------------------------
-- Index 2 : documents (code_client, type_document, date_emission)
-- Requête : historique des factures d'un client, du plus récent au plus ancien
-- (fiche client, chiffre d'affaires par client). L'index composite filtre sur
-- le client et le type, et fournit déjà le tri par date : aucun tri à faire.
-- ----------------------------------------------------------------------------
CREATE TEMP TABLE bench_documents AS
SELECT g AS id_document,
       'CLI' || lpad((1 + (random() * 1999)::int)::text, 4, '0') AS code_client,
       (ARRAY['devis', 'facture', 'facture', 'avoir'])[1 + (random() * 3)::int] AS type_document,
       CASE WHEN random() < 0.02 THEN 'envoye'
            ELSE (ARRAY['brouillon', 'accepte', 'emise', 'payee', 'payee', 'payee'])[1 + (random() * 5)::int]
       END AS statut,
       DATE '2024-01-01' + (random() * 1000)::int AS date_emission
  FROM generate_series(1, 300000) AS g;
ANALYZE bench_documents;

\echo '=== Index 2 : AVANT (sans index) ==='
EXPLAIN (ANALYZE)
SELECT id_document, date_emission, statut
  FROM bench_documents
 WHERE code_client = 'CLI0420' AND type_document = 'facture'
 ORDER BY date_emission DESC;

CREATE INDEX bench_idx_documents_client ON bench_documents (code_client, type_document, date_emission);
ANALYZE bench_documents;

\echo '=== Index 2 : APRÈS (index composite) ==='
EXPLAIN (ANALYZE)
SELECT id_document, date_emission, statut
  FROM bench_documents
 WHERE code_client = 'CLI0420' AND type_document = 'facture'
 ORDER BY date_emission DESC;

-- ----------------------------------------------------------------------------
-- Index 3 : lignes (ref_article)
-- Requête : « cet article est-il utilisé dans un document ? » (refus de
-- suppression d'un article du catalogue) et statistiques de vente par article.
-- Pour un article jamais utilisé, sans index, il faut lire toute la table.
-- ----------------------------------------------------------------------------
CREATE TEMP TABLE bench_lignes AS
SELECT 1 + (random() * 50000)::int AS id_document,
       'ART' || lpad((1 + (random() * 79)::int)::text, 3, '0') AS ref_article,
       (1 + (random() * 20)::int)::numeric(12,2) AS quantite
  FROM generate_series(1, 500000);
ANALYZE bench_lignes;

\echo '=== Index 3 : AVANT (sans index) ==='
EXPLAIN (ANALYZE)
SELECT 1 FROM bench_lignes WHERE ref_article = 'ART999' LIMIT 1;

CREATE INDEX bench_idx_lignes_article ON bench_lignes (ref_article);
ANALYZE bench_lignes;

\echo '=== Index 3 : APRÈS (index sur ref_article) ==='
EXPLAIN (ANALYZE)
SELECT 1 FROM bench_lignes WHERE ref_article = 'ART999' LIMIT 1;

-- ----------------------------------------------------------------------------
-- Index 4 : index PARTIEL sur les devis envoyés
-- Requête : devis à relancer (EF-15). Seuls les devis « envoyés » intéressent
-- cette requête : l'index partiel n'en contient que quelques pour cent, reste
-- petit et rapide à tenir à jour, et renvoie les lignes déjà triées par date.
-- ----------------------------------------------------------------------------
\echo '=== Index 4 : AVANT (sans index partiel) ==='
EXPLAIN (ANALYZE)
SELECT id_document, date_emission
  FROM bench_documents
 WHERE type_document = 'devis' AND statut = 'envoye' AND date_emission < CURRENT_DATE - 15
 ORDER BY date_emission;

CREATE INDEX bench_idx_devis_a_relancer ON bench_documents (date_emission)
 WHERE type_document = 'devis' AND statut = 'envoye';
ANALYZE bench_documents;

\echo '=== Index 4 : APRÈS (index partiel) ==='
EXPLAIN (ANALYZE)
SELECT id_document, date_emission
  FROM bench_documents
 WHERE type_document = 'devis' AND statut = 'envoye' AND date_emission < CURRENT_DATE - 15
 ORDER BY date_emission;

-- ----------------------------------------------------------------------------
-- Création des index sur les vraies tables
-- ----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_reglements_facture
    ON reglements (id_facture);
CREATE INDEX IF NOT EXISTS idx_documents_client_type_date
    ON documents (code_client, type_document, date_emission);
CREATE INDEX IF NOT EXISTS idx_lignes_article
    ON lignes (ref_article);
CREATE INDEX IF NOT EXISTS idx_documents_devis_a_relancer
    ON documents (date_emission)
 WHERE type_document = 'devis' AND statut = 'envoye';

\echo '=== Index créés sur la base ==='
SELECT indexname, indexdef
  FROM pg_indexes
 WHERE schemaname = 'public' AND indexname LIKE 'idx\_%'
 ORDER BY indexname;
