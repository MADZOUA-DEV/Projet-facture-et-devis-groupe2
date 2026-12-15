-- ============================================================================
-- 06_roles_droits.sql : rôles SQL et droits (EBD-10)
-- À exécuter après 03_vues_fonctions.sql, avec le propriétaire de la base :
--   psql -U bd_proprietaire -h localhost -d factures_devis -f sql/06_roles_droits.sql
--
-- Trois rôles SQL distincts (créés une fois par l'administrateur PostgreSQL) :
--   bd_proprietaire : propriétaire de la base ; exécute les scripts SQL.
--   app_factures    : compte de l'application. Ni propriétaire, ni super-
--                     utilisateur : il ne peut ni supprimer une table, ni
--                     toucher aux compteurs, ni modifier ou supprimer un
--                     règlement ou une facture.
--   lecture_compta  : lecture seule (export comptable, tableaux de bord).
-- Rappel : les rôles applicatifs de RG-19 (administrateur, commercial,
-- comptable) sont, eux, contrôlés par l'application (EF-14).
-- Rejouable : tout est d'abord retiré, puis redonné.
-- ============================================================================
\encoding UTF8

-- ----------------------------------------------------------------------------
-- Verrouillage général : plus rien n'est accessible par défaut
-- ----------------------------------------------------------------------------
REVOKE ALL ON DATABASE factures_devis FROM PUBLIC;
GRANT CONNECT ON DATABASE factures_devis TO bd_proprietaire, app_factures, lecture_compta;

REVOKE ALL ON SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO app_factures, lecture_compta;

REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC, app_factures, lecture_compta;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC;

-- ----------------------------------------------------------------------------
-- app_factures : le strict nécessaire (principe du moindre privilège)
-- ----------------------------------------------------------------------------
-- Paramétrage et utilisateurs : jamais supprimés par l'application
GRANT SELECT, INSERT, UPDATE ON entreprises, utilisateurs TO app_factures;

-- Catalogue et clients : gestion complète
GRANT SELECT, INSERT, UPDATE, DELETE
    ON taux_tva, unites, familles, articles, clients, adresses TO app_factures;

-- Documents : les brouillons peuvent être supprimés (les déclencheurs protègent
-- les factures émises)
GRANT SELECT, INSERT, UPDATE, DELETE
    ON documents, devis, avoirs, sections, lignes TO app_factures;

-- Une facture n'est jamais supprimée par l'application
GRANT SELECT, INSERT, UPDATE ON factures TO app_factures;

-- Règlements et journal : on ajoute, on ne modifie ni ne supprime jamais
GRANT SELECT, INSERT ON reglements, journal TO app_factures;

-- Vues de calcul
GRANT SELECT ON v_montants_lignes, v_totaux_document, v_reste_a_payer TO app_factures;

-- Numérotation : uniquement par la fonction (SECURITY DEFINER), jamais en direct.
-- La table compteurs n'est donc accessible à aucun rôle applicatif.
GRANT EXECUTE ON FUNCTION emettre_document(INTEGER, DATE) TO app_factures;

-- ----------------------------------------------------------------------------
-- lecture_compta : lecture seule, sans données d'authentification
-- ----------------------------------------------------------------------------
GRANT SELECT
    ON entreprises, taux_tva, unites, familles, articles, clients, adresses,
       documents, devis, factures, avoirs, sections, lignes, reglements
    TO lecture_compta;
GRANT SELECT ON v_montants_lignes, v_totaux_document, v_reste_a_payer TO lecture_compta;
-- Volontairement exclus : utilisateurs (mots de passe hachés), journal, compteurs.
