-- ============================================================================
-- 03_vues_fonctions.sql : vues de calcul et fonction d'émission
-- À exécuter après 02_contraintes_triggers.sql :
--   psql -U bd_proprietaire -h localhost -d factures_devis -f sql/03_vues_fonctions.sql
-- Les formules reprennent exactement le §8 du cahier des charges : arrondi à
-- l'unité, demi-unité vers le haut (ROUND sur des nombres positifs), appliqué
-- une seule fois par grandeur.
-- ============================================================================
\encoding UTF8

-- ----------------------------------------------------------------------------
-- Montant de chaque ligne
--   fourniture    : quantité x prix unitaire
--   main-d'oeuvre : jours x personnes x prix journalier
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_montants_lignes AS
SELECT l.id_document,
       l.num_section,
       l.num_ligne,
       ROUND(
           CASE WHEN a.nature_article = 'main_oeuvre'
                THEN COALESCE(l.nb_jours, 0) * COALESCE(l.nb_personnes, 0) * l.pu_applique_ht
                ELSE l.quantite * l.pu_applique_ht
           END, 0) AS montant_ligne
  FROM lignes l
  JOIN articles a ON a.ref_article = l.ref_article;

-- ----------------------------------------------------------------------------
-- EBD-07 : totaux de chaque document (HT brut, remise, HT net, TVA, TTC)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_totaux_document AS
WITH brut AS (
    SELECT d.id_document,
           COALESCE(SUM(m.montant_ligne), 0) AS ht_brut
      FROM documents d
      LEFT JOIN v_montants_lignes m ON m.id_document = d.id_document
     GROUP BY d.id_document
),
calcul AS (
    SELECT d.id_document,
           b.ht_brut,
           CASE WHEN d.montant_remise IS NOT NULL THEN d.montant_remise
                WHEN d.taux_remise    IS NOT NULL THEN ROUND(b.ht_brut * d.taux_remise / 100, 0)
                ELSE 0
           END AS remise,
           CASE WHEN d.exonere THEN 0 ELSE t.taux END AS taux_tva
      FROM documents d
      JOIN brut b     ON b.id_document = d.id_document
      JOIN taux_tva t ON t.code_taux = d.code_taux
)
SELECT id_document,
       ht_brut,
       remise,
       ht_brut - remise AS ht_net,
       taux_tva,
       ROUND((ht_brut - remise) * taux_tva / 100, 0) AS montant_tva,
       (ht_brut - remise) + ROUND((ht_brut - remise) * taux_tva / 100, 0) AS total_ttc
  FROM calcul;

-- ----------------------------------------------------------------------------
-- EBD-07 : reste à payer de chaque facture
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_reste_a_payer AS
SELECT f.id_document AS id_facture,
       d.numero,
       t.total_ttc,
       COALESCE(SUM(r.montant), 0) AS total_regle,
       t.total_ttc - COALESCE(SUM(r.montant), 0) AS reste_a_payer
  FROM factures f
  JOIN documents d          ON d.id_document = f.id_document
  JOIN v_totaux_document t  ON t.id_document = f.id_document
  LEFT JOIN reglements r    ON r.id_facture = f.id_document
 GROUP BY f.id_document, d.numero, t.total_ttc;

-- ----------------------------------------------------------------------------
-- EBD-05 / EBD-08 : émission d'un document
-- Attribue le numéro définitif (DEV-2026-0001, FAC-2026-0001, AV-2026-0001),
-- sans trou et sans doublon, même en cas d'accès simultanés : le compteur est
-- verrouillé (SELECT ... FOR UPDATE) et mis à jour dans la même transaction
-- que l'émission. Si l'émission échoue, le compteur revient en arrière.
-- SECURITY DEFINER : la fonction s'exécute avec les droits du propriétaire, ce
-- qui permet de refuser à l'application tout accès direct à la table compteurs
-- (voir 06_roles_droits.sql).
-- ----------------------------------------------------------------------------
-- La date d'émission est facultative (aujourd'hui par défaut) : le jeu de données
-- l'utilise pour répartir les documents sur l'année.
DROP FUNCTION IF EXISTS emettre_document(INTEGER);
CREATE OR REPLACE FUNCTION emettre_document(p_id_document INTEGER, p_date DATE DEFAULT CURRENT_DATE)
RETURNS VARCHAR AS $$
DECLARE
    v_type      VARCHAR;
    v_statut    VARCHAR;
    v_annee     SMALLINT;
    v_dernier   INTEGER;
    v_prefixe   VARCHAR(3);
    v_numero    VARCHAR(20);
    v_nb_lignes INTEGER;
BEGIN
    v_annee := EXTRACT(YEAR FROM p_date)::SMALLINT;

    SELECT type_document, statut INTO v_type, v_statut
      FROM documents WHERE id_document = p_id_document FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Document % introuvable', p_id_document;
    END IF;
    IF v_statut <> 'brouillon' THEN
        RAISE EXCEPTION 'Seul un brouillon peut être émis (statut actuel : « % »)', v_statut;
    END IF;

    SELECT COUNT(*) INTO v_nb_lignes FROM lignes WHERE id_document = p_id_document;
    IF v_nb_lignes = 0 THEN
        RAISE EXCEPTION 'Un document sans ligne ne peut pas être émis';
    END IF;

    v_prefixe := CASE v_type WHEN 'devis' THEN 'DEV' WHEN 'facture' THEN 'FAC' ELSE 'AV' END;

    INSERT INTO compteurs (type_document, annee, dernier_numero)
    VALUES (v_type, v_annee, 0)
    ON CONFLICT (type_document, annee) DO NOTHING;

    SELECT dernier_numero INTO v_dernier
      FROM compteurs
     WHERE type_document = v_type AND annee = v_annee
       FOR UPDATE;

    v_dernier := v_dernier + 1;
    UPDATE compteurs SET dernier_numero = v_dernier
     WHERE type_document = v_type AND annee = v_annee;

    v_numero := v_prefixe || '-' || v_annee::TEXT || '-' || LPAD(v_dernier::TEXT, 4, '0');

    UPDATE documents
       SET numero = v_numero,
           statut = CASE v_type WHEN 'devis' THEN 'envoye' WHEN 'facture' THEN 'emise' ELSE 'emis' END,
           date_emission = p_date
     WHERE id_document = p_id_document;

    -- RG-12 : l'émission d'un avoir place la facture d'origine « annulée par avoir »
    IF v_type = 'avoir' THEN
        UPDATE documents
           SET statut = 'annulee_par_avoir'
         WHERE id_document = (SELECT id_facture FROM avoirs WHERE id_document = p_id_document);
    END IF;

    RETURN v_numero;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;
