-- ============================================================================
-- 08_donnees_initiales.sql : données minimales pour une installation neuve
-- À exécuter après 01, 02 et 03 (et 06), à la place de 04_donnees_test.sql.
--   psql -U bd_proprietaire -h localhost -d factures_devis -f sql/08_donnees_initiales.sql
--
-- Contenu : la fiche de l'entreprise (à compléter ensuite dans l'application,
-- écran « Entreprise »), le taux de TVA, la liste fermée des unités (RG-5) et
-- une famille d'articles. Le premier compte administrateur est créé à part,
-- par scripts/creer_admin.py (le mot de passe ne doit jamais figurer dans un
-- fichier SQL versionné).
-- Les taux et libellés sont à adapter à votre situation fiscale.
-- ============================================================================
\encoding UTF8

INSERT INTO entreprises (id_entreprise, raison_sociale, conditions) VALUES
(1, 'Mon entreprise (à renseigner)', 'Paiement à réception de la facture.')
ON CONFLICT (id_entreprise) DO NOTHING;

INSERT INTO taux_tva (code_taux, libelle_taux, taux, date_effet) VALUES
('TVA19', 'TVA 19,25 %', 19.25, '2026-01-01')
ON CONFLICT (code_taux) DO NOTHING;

INSERT INTO unites (code_unite, libelle_unite) VALUES
('U', 'Unité'), ('ml', 'Mètre linéaire'), ('m2', 'Mètre carré'), ('RQ', 'Rouleau'),
('FF', 'Forfait'), ('kg', 'Kilogramme'), ('h', 'Heure'), ('j', 'Jour')
ON CONFLICT (code_unite) DO NOTHING;

INSERT INTO familles (code_famille, libelle_famille) VALUES
('DIV', 'Divers'), ('MO', 'Main-d''œuvre')
ON CONFLICT (code_famille) DO NOTHING;
