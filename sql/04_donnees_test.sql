-- ============================================================================
-- 04_donnees_test.sql : jeu de données de test, INTÉGRALEMENT FICTIF (EBD-12)
-- 3 utilisateurs, 25 clients, 80 articles (6 familles), 30 devis, 20 factures,
-- 2 avoirs, 25 règlements. Aucune donnée réelle : noms, NIU, RCCM, téléphones,
-- e-mails (domaine .example) et RIB sont inventés.
-- Exécution (avec le propriétaire de la base) :
--   psql -U bd_proprietaire -h localhost -d factures_devis -f sql/04_donnees_test.sql
-- Rejouable : toutes les données sont d'abord supprimées. Ce script suppose que
-- les scripts 01, 02 et 03 ont été exécutés.
-- Les documents sont créés en brouillon puis émis par la fonction
-- emettre_document(id, date) : numérotation sans trou, déclencheurs actifs.
-- Mots de passe de démonstration (fictifs) : admin / Admin2026,
-- commercial1 / Commercial2026, comptable1 / Comptable2026.
-- ============================================================================
\encoding UTF8
\set ON_ERROR_STOP on
BEGIN;

TRUNCATE journal, reglements, lignes, sections, avoirs, factures, devis, documents, articles,
         adresses, clients, familles, unites, taux_tva, utilisateurs, compteurs, entreprises
         RESTART IDENTITY CASCADE;

-- Entreprise émettrice (12 éléments du §4, tous fictifs)
INSERT INTO entreprises (id_entreprise, raison_sociale, sigle, forme_juridique, capital, slogan, niu, rccm, coordonnees, email, site_web, banque_et_rib, mobile_money, conditions, logo, cachet, signature, signataire_nom, signataire_qualite) VALUES
(1, 'SELG2 SARL', 'SELG2', 'SARL', 1000000, 'Société d''Électricité du Groupe II – Votre confort, notre effort', 'M000000000001A (fictif)', 'CE-YDE-2026-B-00001 (fictif)', E'Société d''Électricité du Groupe II – Votre confort, notre effort\nYaoundé – Cameroun | B.P 144\nTél : +237 600 00 00 01 / +237 600 00 00 02\nE-mail : contact@selg2.example', 'contact@selg2.example', 'www.selg2.example', 'Banque Fictive du Cameroun – RIB : 00000 00000 00000000000 00 (fictif)', '+237 600 00 00 03 (fictif)', E'Validité des devis : 30 jours.\nPaiement à réception de la facture, par espèces, chèque, virement ou Mobile Money.\nPénalités de retard : 1,5 % par mois (fictif).', 'static/logo.png', 'static/cachet.png', 'static/signature.png', 'M. Gérant Fictif', 'Gérant');

-- Utilisateurs (3 rôles)
INSERT INTO utilisateurs (id_utilisateur, login, nom_utilisateur, hash_mot_de_passe, role, actif) VALUES
(1, 'admin', 'Administrateur (fictif)', 'a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1a1$ea26d1827ed3f36bb0184b85705be5128d566353b19c630959c885fa9580202b', 'administrateur', TRUE),
(2, 'commercial1', 'Commercial (fictif)', 'b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2$11c5270663d6f87038d68d50e6fc2f0aced2bb485d9c055696b9b5abdb963801', 'commercial', TRUE),
(3, 'comptable1', 'Comptable (fictif)', 'c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3$cfad68d24df02e99817ec093099bf66aea61bc6b5a8f2a7502899820a9cba533', 'comptable', TRUE);

-- TVA (RG-17), unités (RG-5, liste fermée), familles (RG-6)
INSERT INTO taux_tva (code_taux, libelle_taux, taux, date_effet) VALUES ('TVA19', 'TVA 19,25 %', 19.25, '2026-01-01');
INSERT INTO unites (code_unite, libelle_unite) VALUES
('U', 'Unité'),
('ml', 'Mètre linéaire'),
('m2', 'Mètre carré'),
('RQ', 'Rouleau'),
('FF', 'Forfait'),
('kg', 'Kilogramme'),
('h', 'Heure'),
('j', 'Jour');
INSERT INTO familles (code_famille, libelle_famille) VALUES
('CAB', 'Câblage'),
('APP', 'Appareillage'),
('PRO', 'Protection'),
('ECL', 'Éclairage'),
('TEL', 'Réseaux et télécoms'),
('MO', 'Main-d''œuvre');

-- Articles (RG-4) : 70 fournitures et 10 lignes de main-d'œuvre
INSERT INTO articles (ref_article, designation, nature_article, prix_catalogue_ht, code_unite, code_famille) VALUES
('CAB001', 'Câble TH 1,5 mm² (rouleau de 100 m)', 'fourniture', 18000, 'RQ', 'CAB'),
('CAB002', 'Câble TH 2,5 mm² (rouleau de 100 m)', 'fourniture', 25000, 'RQ', 'CAB'),
('CAB003', 'Câble TH 4 mm² (rouleau de 100 m)', 'fourniture', 38000, 'RQ', 'CAB'),
('CAB004', 'Câble TH 6 mm² (rouleau de 100 m)', 'fourniture', 55000, 'RQ', 'CAB'),
('CAB005', 'Câble U1000 R2V 3G2,5 mm²', 'fourniture', 1200, 'ml', 'CAB'),
('CAB006', 'Câble U1000 R2V 3G6 mm²', 'fourniture', 2800, 'ml', 'CAB'),
('CAB007', 'Câble U1000 R2V 4G16 mm²', 'fourniture', 6500, 'ml', 'CAB'),
('CAB008', 'Gaine ICTA Ø20', 'fourniture', 350, 'ml', 'CAB'),
('CAB009', 'Gaine ICTA Ø25', 'fourniture', 450, 'ml', 'CAB'),
('CAB010', 'Goulotte PVC 40x25', 'fourniture', 1500, 'ml', 'CAB'),
('CAB011', 'Chemin de câbles galvanisé 100 mm', 'fourniture', 4200, 'ml', 'CAB'),
('CAB012', 'Collier de serrage nylon (sachet de 100)', 'fourniture', 1800, 'U', 'CAB'),
('CAB013', 'Cosse à sertir cuivre 16 mm²', 'fourniture', 250, 'U', 'CAB'),
('CAB014', 'Boîte de dérivation étanche 100x100', 'fourniture', 1500, 'U', 'CAB'),
('APP001', 'Interrupteur simple allumage', 'fourniture', 1500, 'U', 'APP'),
('APP002', 'Interrupteur va-et-vient', 'fourniture', 1500, 'U', 'APP'),
('APP003', 'Interrupteur double allumage', 'fourniture', 2200, 'U', 'APP'),
('APP004', 'Poussoir lumineux', 'fourniture', 1800, 'U', 'APP'),
('APP005', 'Prise de courant 2P+T 16 A', 'fourniture', 1500, 'U', 'APP'),
('APP006', 'Prise de courant double 2P+T', 'fourniture', 2800, 'U', 'APP'),
('APP007', 'Prise TV/SAT', 'fourniture', 2500, 'U', 'APP'),
('APP008', 'Prise RJ45 catégorie 6', 'fourniture', 3500, 'U', 'APP'),
('APP009', 'Prise industrielle 32 A', 'fourniture', 12000, 'U', 'APP'),
('APP010', 'Plaque de finition simple', 'fourniture', 500, 'U', 'APP'),
('APP011', 'Plaque de finition double', 'fourniture', 800, 'U', 'APP'),
('APP012', 'Boîte d''encastrement Ø67', 'fourniture', 300, 'U', 'APP'),
('APP013', 'Détecteur de présence 360°', 'fourniture', 15000, 'U', 'APP'),
('APP014', 'Minuterie d''escalier modulaire', 'fourniture', 9500, 'U', 'APP'),
('PRO001', 'Disjoncteur DPN 16 A', 'fourniture', 4500, 'U', 'PRO'),
('PRO002', 'Disjoncteur DPN 20 A', 'fourniture', 4800, 'U', 'PRO'),
('PRO003', 'Disjoncteur DPN 32 A', 'fourniture', 5200, 'U', 'PRO'),
('PRO004', 'Disjoncteur bipolaire 40 A', 'fourniture', 8500, 'U', 'PRO'),
('PRO005', 'Disjoncteur tétrapolaire 63 A', 'fourniture', 32000, 'U', 'PRO'),
('PRO006', 'Interrupteur différentiel 40 A 30 mA', 'fourniture', 18000, 'U', 'PRO'),
('PRO007', 'Interrupteur différentiel 63 A 30 mA', 'fourniture', 26000, 'U', 'PRO'),
('PRO008', 'Parafoudre monophasé type 2', 'fourniture', 45000, 'U', 'PRO'),
('PRO009', 'Coffret modulaire 18 modules', 'fourniture', 22000, 'U', 'PRO'),
('PRO010', 'Coffret modulaire 36 modules', 'fourniture', 38000, 'U', 'PRO'),
('PRO011', 'Peigne de raccordement 12 modules', 'fourniture', 3500, 'U', 'PRO'),
('PRO012', 'Contacteur jour/nuit 25 A', 'fourniture', 14000, 'U', 'PRO'),
('PRO013', 'Fusible cartouche 32 A (boîte de 10)', 'fourniture', 6000, 'U', 'PRO'),
('PRO014', 'Relais thermique 9-13 A', 'fourniture', 21000, 'U', 'PRO'),
('ECL001', 'Hublot LED étanche 18 W', 'fourniture', 9000, 'U', 'ECL'),
('ECL002', 'Spot LED encastré 7 W', 'fourniture', 3500, 'U', 'ECL'),
('ECL003', 'Réglette LED 1,20 m', 'fourniture', 8500, 'U', 'ECL'),
('ECL004', 'Dalle LED 60x60 40 W', 'fourniture', 16000, 'U', 'ECL'),
('ECL005', 'Projecteur LED extérieur 100 W', 'fourniture', 22500, 'U', 'ECL'),
('ECL006', 'Projecteur LED extérieur 50 W', 'fourniture', 14000, 'U', 'ECL'),
('ECL007', 'Lampadaire solaire 60 W', 'fourniture', 85000, 'U', 'ECL'),
('ECL008', 'Ampoule LED E27 12 W', 'fourniture', 1500, 'U', 'ECL'),
('ECL009', 'Ampoule LED GU10 5 W', 'fourniture', 1200, 'U', 'ECL'),
('ECL010', 'Applique murale extérieure LED', 'fourniture', 12500, 'U', 'ECL'),
('ECL011', 'Bandeau LED 5 m avec alimentation', 'fourniture', 11000, 'U', 'ECL'),
('ECL012', 'Lampe de secours autonome 1 h', 'fourniture', 13500, 'U', 'ECL'),
('ECL013', 'Cellule crépusculaire', 'fourniture', 7500, 'U', 'ECL'),
('ECL014', 'Potence d''éclairage public 6 m', 'fourniture', 120000, 'U', 'ECL'),
('TEL001', 'Câble réseau catégorie 6 U/UTP (bobine de 305 m)', 'fourniture', 95000, 'RQ', 'TEL'),
('TEL002', 'Câble coaxial RG6', 'fourniture', 600, 'ml', 'TEL'),
('TEL003', 'Baie de brassage 9U', 'fourniture', 65000, 'U', 'TEL'),
('TEL004', 'Panneau de brassage 24 ports', 'fourniture', 28000, 'U', 'TEL'),
('TEL005', 'Cordon de brassage RJ45 1 m', 'fourniture', 1500, 'U', 'TEL'),
('TEL006', 'Switch 8 ports gigabit', 'fourniture', 35000, 'U', 'TEL'),
('TEL007', 'Point d''accès Wi-Fi', 'fourniture', 48000, 'U', 'TEL'),
('TEL008', 'Onduleur 1000 VA', 'fourniture', 75000, 'U', 'TEL'),
('TEL009', 'Fibre optique monomode 4 brins', 'fourniture', 900, 'ml', 'TEL'),
('TEL010', 'Caméra IP 4 MP', 'fourniture', 42000, 'U', 'TEL'),
('TEL011', 'Enregistreur vidéo 8 voies', 'fourniture', 85000, 'U', 'TEL'),
('TEL012', 'Antenne parabolique 90 cm', 'fourniture', 25000, 'U', 'TEL'),
('TEL013', 'Répartiteur TV 4 sorties', 'fourniture', 3500, 'U', 'TEL'),
('TEL014', 'Coffret de communication 13 modules', 'fourniture', 24000, 'U', 'TEL'),
('MO001', 'Électricien qualifié (prix journalier)', 'main_oeuvre', 12500, 'j', 'MO'),
('MO002', 'Aide-électricien (prix journalier)', 'main_oeuvre', 10000, 'j', 'MO'),
('MO003', 'Chef de chantier électricité (prix journalier)', 'main_oeuvre', 25000, 'j', 'MO'),
('MO004', 'Technicien réseaux et télécoms (prix journalier)', 'main_oeuvre', 20000, 'j', 'MO'),
('MO005', 'Technicien de maintenance industrielle (prix journalier)', 'main_oeuvre', 22000, 'j', 'MO'),
('MO006', 'Ingénieur d''études électricité (prix journalier)', 'main_oeuvre', 50000, 'j', 'MO'),
('MO007', 'Maçon pour saignées et scellements (prix journalier)', 'main_oeuvre', 10000, 'j', 'MO'),
('MO008', 'Manœuvre (prix journalier)', 'main_oeuvre', 6000, 'j', 'MO'),
('MO009', 'Technicien de mise en service et essais (prix journalier)', 'main_oeuvre', 30000, 'j', 'MO'),
('MO010', 'Spécialiste mise à la terre (prix journalier)', 'main_oeuvre', 15000, 'j', 'MO');

-- Clients (RG-2) et adresses (RG-3)
INSERT INTO clients (code_client, type_client, nom_client, niu_client, telephone, email, archive) VALUES
('CLI001', 'morale', 'Alpha Constructions SARL', 'M100000000001A (fictif)', '+237 600 00 00 11', 'contact@alpha-constructions-sarl.example', FALSE),
('CLI002', 'morale', 'Hôtel Les Palmiers', 'M100000000002A (fictif)', '+237 600 00 00 12', 'contact@hotel-les-palmiers.example', FALSE),
('CLI003', 'morale', 'Clinique Sainte-Aurore', 'M100000000003A (fictif)', '+237 600 00 00 13', 'contact@clinique-sainte-aurore.example', FALSE),
('CLI004', 'morale', 'Complexe Scolaire Horizon', 'M100000000004A (fictif)', '+237 600 00 00 14', 'contact@complexe-scolaire-horizo.example', FALSE),
('CLI005', 'morale', 'Boulangerie Le Fournil Doré', 'M100000000005A (fictif)', '+237 600 00 00 15', 'contact@boulangerie-le-fournil-d.example', FALSE),
('CLI006', 'morale', 'Supermarché Prix Doux', 'M100000000006A (fictif)', '+237 600 00 00 16', 'contact@supermarche-prix-doux.example', FALSE),
('CLI007', 'morale', 'Imprimerie Nouvelle Vague', 'M100000000007A (fictif)', '+237 600 00 00 17', 'contact@imprimerie-nouvelle-vagu.example', FALSE),
('CLI008', 'morale', 'Cabinet d''Architecture Bâti Plus', 'M100000000008A (fictif)', '+237 600 00 00 18', 'contact@cabinet-darchitecture-bâ.example', FALSE),
('CLI009', 'morale', 'Pharmacie du Carrefour', 'M100000000009A (fictif)', '+237 600 00 00 19', 'contact@pharmacie-du-carrefour.example', FALSE),
('CLI010', 'morale', 'Garage Auto Rapide', 'M100000000010A (fictif)', '+237 600 00 00 20', 'contact@garage-auto-rapide.example', FALSE),
('CLI011', 'morale', 'Brasserie du Plateau', 'M100000000011A (fictif)', '+237 600 00 00 21', 'contact@brasserie-du-plateau.example', FALSE),
('CLI012', 'morale', 'Résidence Les Orchidées', 'M100000000012A (fictif)', '+237 600 00 00 22', 'contact@residence-les-orchidees.example', FALSE),
('CLI013', 'morale', 'Station Horizon Énergie', 'M100000000013A (fictif)', '+237 600 00 00 23', 'contact@station-horizon-energie.example', FALSE),
('CLI014', 'morale', 'Centre Commercial Le Marché Bleu', 'M100000000014A (fictif)', '+237 600 00 00 24', 'contact@centre-commercial-le-mar.example', FALSE),
('CLI015', 'morale', 'Agro Fertile SA', 'M100000000015A (fictif)', '+237 600 00 00 25', 'contact@agro-fertile-sa.example', FALSE),
('CLI016', 'morale', 'École Primaire Les Bambins', 'M100000000016A (fictif)', '+237 600 00 00 26', 'contact@ecole-primaire-les-bambi.example', FALSE),
('CLI017', 'morale', 'Société Immobilière Terra Nova', 'M100000000017A (fictif)', '+237 600 00 00 27', 'contact@societe-immobiliere-terr.example', FALSE),
('CLI018', 'physique', 'M. Bertrand Foko (fictif)', NULL, '+237 600 00 00 28', 'm-bertrand-foko-fict@exemple.example', FALSE),
('CLI019', 'physique', 'Mme Clarisse Onana (fictif)', NULL, '+237 600 00 00 29', 'mme-clarisse-onana-f@exemple.example', FALSE),
('CLI020', 'physique', 'M. Samuel Tchoumi (fictif)', NULL, '+237 600 00 00 30', 'm-samuel-tchoumi-fic@exemple.example', FALSE),
('CLI021', 'physique', 'Mme Éliane Mbarga (fictif)', NULL, '+237 600 00 00 31', 'mme-eliane-mbarga-fi@exemple.example', FALSE),
('CLI022', 'physique', 'M. Gaston Ekani (fictif)', NULL, '+237 600 00 00 32', 'm-gaston-ekani-ficti@exemple.example', FALSE),
('CLI023', 'physique', 'Mme Prisca Nkou (fictif)', NULL, '+237 600 00 00 33', 'mme-prisca-nkou-fict@exemple.example', FALSE),
('CLI024', 'physique', 'M. Rodrigue Bekolo (fictif)', NULL, '+237 600 00 00 34', 'm-rodrigue-bekolo-fi@exemple.example', FALSE),
('CLI025', 'physique', 'Mme Sylvie Fouda (fictif)', NULL, '+237 600 00 00 35', 'mme-sylvie-fouda-fic@exemple.example', FALSE);
INSERT INTO adresses (id_adresse, code_client, nature_adresse, rue, quartier, ville, boite_postale) VALUES
(1, 'CLI001', 'facturation', 'Rue 1.107', 'Akwa', 'Douala', '1037'),
(2, 'CLI002', 'facturation', 'Rue 1.114', 'Djeleng', 'Bafoussam', '1074'),
(3, 'CLI002', 'chantier', 'Avenue 22', 'Tamdja', 'Bafoussam', NULL),
(4, 'CLI003', 'facturation', 'Rue 1.121', 'Roumdé Adjia', 'Garoua', '1111'),
(5, 'CLI004', 'facturation', 'Rue 1.128', 'Mokolo', 'Bertoua', '1148'),
(6, 'CLI004', 'chantier', 'Avenue 24', 'Mokolo', 'Bertoua', NULL),
(7, 'CLI005', 'facturation', 'Rue 1.135', 'Mendong', 'Yaoundé', '1185'),
(8, 'CLI006', 'facturation', 'Rue 1.142', 'Bonanjo', 'Douala', '1222'),
(9, 'CLI006', 'chantier', 'Avenue 26', 'Akwa', 'Douala', NULL),
(10, 'CLI007', 'facturation', 'Rue 1.149', 'Tamdja', 'Bafoussam', '1259'),
(11, 'CLI008', 'facturation', 'Rue 1.156', 'Roumdé Adjia', 'Garoua', '1296'),
(12, 'CLI008', 'chantier', 'Avenue 28', 'Roumdé Adjia', 'Garoua', NULL),
(13, 'CLI009', 'facturation', 'Rue 1.163', 'Mokolo', 'Bertoua', '1333'),
(14, 'CLI010', 'facturation', 'Rue 1.170', 'Nlongkak', 'Yaoundé', '1370'),
(15, 'CLI010', 'chantier', 'Avenue 30', 'Nlongkak', 'Yaoundé', NULL),
(16, 'CLI011', 'facturation', 'Rue 1.177', 'Bonamoussadi', 'Douala', '1407'),
(17, 'CLI012', 'facturation', 'Rue 1.184', 'Djeleng', 'Bafoussam', '1444'),
(18, 'CLI012', 'chantier', 'Avenue 32', 'Djeleng', 'Bafoussam', NULL),
(19, 'CLI013', 'facturation', 'Rue 1.191', 'Roumdé Adjia', 'Garoua', '1481'),
(20, 'CLI014', 'facturation', 'Rue 1.198', 'Mokolo', 'Bertoua', '1518'),
(21, 'CLI014', 'chantier', 'Avenue 34', 'Mokolo', 'Bertoua', NULL),
(22, 'CLI015', 'facturation', 'Rue 1.205', 'Bastos', 'Yaoundé', '1555'),
(23, 'CLI016', 'facturation', 'Rue 1.212', 'Bonanjo', 'Douala', '1592'),
(24, 'CLI016', 'chantier', 'Avenue 36', 'Bonapriso', 'Douala', NULL),
(25, 'CLI017', 'facturation', 'Rue 1.219', 'Djeleng', 'Bafoussam', '1629'),
(26, 'CLI018', 'facturation', 'Rue 1.226', 'Roumdé Adjia', 'Garoua', '1666'),
(27, 'CLI018', 'chantier', 'Avenue 38', 'Roumdé Adjia', 'Garoua', NULL),
(28, 'CLI019', 'facturation', 'Rue 1.233', 'Mokolo', 'Bertoua', '1703'),
(29, 'CLI020', 'facturation', 'Rue 1.240', 'Nlongkak', 'Yaoundé', '1740'),
(30, 'CLI020', 'chantier', 'Avenue 40', 'Nlongkak', 'Yaoundé', NULL),
(31, 'CLI021', 'facturation', 'Rue 1.247', 'Akwa', 'Douala', '1777'),
(32, 'CLI022', 'facturation', 'Rue 1.254', 'Tamdja', 'Bafoussam', '1814'),
(33, 'CLI022', 'chantier', 'Avenue 42', 'Djeleng', 'Bafoussam', NULL),
(34, 'CLI023', 'facturation', 'Rue 1.261', 'Roumdé Adjia', 'Garoua', '1851'),
(35, 'CLI024', 'facturation', 'Rue 1.268', 'Mokolo', 'Bertoua', '1888'),
(36, 'CLI024', 'chantier', 'Avenue 44', 'Mokolo', 'Bertoua', NULL),
(37, 'CLI025', 'facturation', 'Rue 1.275', 'Bastos', 'Yaoundé', '1925');

-- ============================================================================
-- Documents, dans l'ordre chronologique (la numérotation suit l'ordre d'émission)
-- ============================================================================

-- Devis n°1 (accepte) – 2026-01-08
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(1, 'devis', '2026-01-05', 'brouillon', NULL, NULL, FALSE, NULL, 2, 'TVA19', 'CLI002', 2, 3);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (1, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(1, 1, 'I – Fournitures'),
(1, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(1, 1, 1, 'Gaine ICTA Ø20', 100, NULL, NULL, 350, 'CAB008'),
(1, 1, 2, 'Boîte d''encastrement Ø67', 12, NULL, NULL, 300, 'APP012'),
(1, 1, 3, 'Poussoir lumineux', 4, NULL, NULL, 1800, 'APP004'),
(1, 1, 4, 'Interrupteur simple allumage', 3, NULL, NULL, 1500, 'APP001'),
(1, 1, 5, 'Cosse à sertir cuivre 16 mm²', 12, NULL, NULL, 250, 'CAB013'),
(1, 1, 6, 'Projecteur LED extérieur 50 W', 30, NULL, NULL, 14200, 'ECL006'),
(1, 2, 1, 'Chef de chantier électricité (prix journalier)', 1, 10, 1, 25000, 'MO003'),
(1, 2, 2, 'Technicien réseaux et télécoms (prix journalier)', 1, 5, 3, 20000, 'MO004'),
(1, 2, 3, 'Ingénieur d''études électricité (prix journalier)', 1, 2, 1, 50000, 'MO006');
DO $$ BEGIN PERFORM emettre_document(1, '2026-01-08'); END $$;
UPDATE documents SET statut = 'accepte' WHERE id_document = 1;

-- Devis n°2 (accepte) – 2026-01-23
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(2, 'devis', '2026-01-19', 'brouillon', NULL, 150000, FALSE, NULL, 2, 'TVA19', 'CLI005', 7, NULL);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (2, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(2, 1, 'I – Fournitures'),
(2, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(2, 1, 1, 'Antenne parabolique 90 cm', 6, NULL, NULL, 25000, 'TEL012'),
(2, 1, 2, 'Enregistreur vidéo 8 voies', 30, NULL, NULL, 85000, 'TEL011'),
(2, 1, 3, 'Prise TV/SAT', 10, NULL, NULL, 2500, 'APP007'),
(2, 1, 4, 'Prise RJ45 catégorie 6', 15, NULL, NULL, 3500, 'APP008'),
(2, 2, 1, 'Électricien qualifié (prix journalier)', 1, 3, 2, 12500, 'MO001'),
(2, 2, 2, 'Spécialiste mise à la terre (prix journalier)', 1, 5, 2, 15000, 'MO010');
DO $$ BEGIN PERFORM emettre_document(2, '2026-01-23'); END $$;
UPDATE documents SET statut = 'accepte' WHERE id_document = 2;

-- Facture n°31 (classe P) – 2026-01-26
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(31, 'facture', '2026-01-26', 'brouillon', NULL, NULL, FALSE, NULL, 3, 'TVA19', 'CLI002', 2, 3);
INSERT INTO factures (id_document, date_echeance, id_devis) VALUES (31, '2026-02-25', 1);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(31, 1, 'I – Fournitures'),
(31, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(31, 1, 1, 'Gaine ICTA Ø20', 100, NULL, NULL, 350, 'CAB008'),
(31, 1, 2, 'Boîte d''encastrement Ø67', 12, NULL, NULL, 300, 'APP012'),
(31, 1, 3, 'Poussoir lumineux', 4, NULL, NULL, 1800, 'APP004'),
(31, 1, 4, 'Interrupteur simple allumage', 3, NULL, NULL, 1500, 'APP001'),
(31, 1, 5, 'Cosse à sertir cuivre 16 mm²', 12, NULL, NULL, 250, 'CAB013'),
(31, 1, 6, 'Projecteur LED extérieur 50 W', 30, NULL, NULL, 14200, 'ECL006'),
(31, 2, 1, 'Chef de chantier électricité (prix journalier)', 1, 10, 1, 25000, 'MO003'),
(31, 2, 2, 'Technicien réseaux et télécoms (prix journalier)', 1, 5, 3, 20000, 'MO004'),
(31, 2, 3, 'Ingénieur d''études électricité (prix journalier)', 1, 2, 1, 50000, 'MO006');
DO $$ BEGIN PERFORM emettre_document(31, '2026-01-26'); END $$;

-- Devis n°3 (expire) – 2026-01-30
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(3, 'devis', '2026-01-30', 'brouillon', NULL, 32000, FALSE, NULL, 2, 'TVA19', 'CLI003', 4, NULL);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (3, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(3, 1, 'I – Fournitures'),
(3, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(3, 1, 1, 'Prise RJ45 catégorie 6', 12, NULL, NULL, 3500, 'APP008'),
(3, 1, 2, 'Cosse à sertir cuivre 16 mm²', 30, NULL, NULL, 200, 'CAB013'),
(3, 1, 3, 'Disjoncteur DPN 20 A', 1, NULL, NULL, 4800, 'PRO002'),
(3, 2, 1, 'Technicien de maintenance industrielle (prix journalier)', 1, 4, 1, 21800, 'MO005'),
(3, 2, 2, 'Ingénieur d''études électricité (prix journalier)', 1, 10, 1, 50000, 'MO006');
DO $$ BEGIN PERFORM emettre_document(3, '2026-01-30'); END $$;
UPDATE documents SET statut = 'expire' WHERE id_document = 3;

-- Règlement de la facture n°31 – 2026-02-01
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (31, '2026-02-01', 404007, 'virement', 'VIR-2026-0001');

-- Facture n°32 (classe P) – 2026-02-12
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(32, 'facture', '2026-02-12', 'brouillon', NULL, 150000, FALSE, NULL, 3, 'TVA19', 'CLI005', 7, NULL);
INSERT INTO factures (id_document, date_echeance, id_devis) VALUES (32, '2026-03-14', 2);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(32, 1, 'I – Fournitures'),
(32, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(32, 1, 1, 'Antenne parabolique 90 cm', 6, NULL, NULL, 25000, 'TEL012'),
(32, 1, 2, 'Enregistreur vidéo 8 voies', 30, NULL, NULL, 85000, 'TEL011'),
(32, 1, 3, 'Prise TV/SAT', 10, NULL, NULL, 2500, 'APP007'),
(32, 1, 4, 'Prise RJ45 catégorie 6', 15, NULL, NULL, 3500, 'APP008'),
(32, 2, 1, 'Électricien qualifié (prix journalier)', 1, 3, 2, 12500, 'MO001'),
(32, 2, 2, 'Spécialiste mise à la terre (prix journalier)', 1, 5, 2, 15000, 'MO010');
DO $$ BEGIN PERFORM emettre_document(32, '2026-02-12'); END $$;

-- Règlement de la facture n°32 – 2026-02-15
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (32, '2026-02-15', 3401606, 'cheque', 'CHQ-2026-0003');

-- Devis n°4 (refuse) – 2026-02-18
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(4, 'devis', '2026-02-18', 'brouillon', NULL, NULL, TRUE, 'Exonération : organisme à but non lucratif (fictif)', 2, 'TVA19', 'CLI003', 4, NULL);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (4, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(4, 1, 'I – Fournitures'),
(4, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(4, 1, 1, 'Coffret modulaire 18 modules', 24, NULL, NULL, 22800, 'PRO009'),
(4, 1, 2, 'Prise de courant 2P+T 16 A', 6, NULL, NULL, 1500, 'APP005'),
(4, 1, 3, 'Antenne parabolique 90 cm', 3, NULL, NULL, 25000, 'TEL012'),
(4, 1, 4, 'Ampoule LED GU10 5 W', 20, NULL, NULL, 1200, 'ECL009'),
(4, 1, 5, 'Relais thermique 9-13 A', 3, NULL, NULL, 21000, 'PRO014'),
(4, 1, 6, 'Boîte d''encastrement Ø67', 1, NULL, NULL, 300, 'APP012'),
(4, 2, 1, 'Électricien qualifié (prix journalier)', 1, 3, 2, 12500, 'MO001'),
(4, 2, 2, 'Manœuvre (prix journalier)', 1, 7, 4, 6300, 'MO008');
DO $$ BEGIN PERFORM emettre_document(4, '2026-02-18'); END $$;
UPDATE documents SET statut = 'refuse' WHERE id_document = 4;

-- Règlement de la facture n°31 – 2026-02-18
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (31, '2026-02-18', 942683, 'especes', 'ESP-2026-0002');

-- Facture n°33 (classe A) – 2026-02-27
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(33, 'facture', '2026-02-27', 'brouillon', 2, NULL, FALSE, NULL, 3, 'TVA19', 'CLI008', 11, 12);
INSERT INTO factures (id_document, date_echeance, id_devis) VALUES (33, '2026-03-29', NULL);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(33, 1, 'I – Fournitures'),
(33, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(33, 1, 1, 'Collier de serrage nylon (sachet de 100)', 2, NULL, NULL, 1600, 'CAB012'),
(33, 1, 2, 'Coffret modulaire 18 modules', 20, NULL, NULL, 22000, 'PRO009'),
(33, 1, 3, 'Disjoncteur DPN 32 A', 12, NULL, NULL, 5200, 'PRO003'),
(33, 1, 4, 'Cellule crépusculaire', 12, NULL, NULL, 7700, 'ECL013'),
(33, 1, 5, 'Ampoule LED GU10 5 W', 2, NULL, NULL, 1200, 'ECL009'),
(33, 2, 1, 'Technicien réseaux et télécoms (prix journalier)', 1, 8, 1, 20000, 'MO004'),
(33, 2, 2, 'Manœuvre (prix journalier)', 1, 6, 3, 6000, 'MO008'),
(33, 2, 3, 'Électricien qualifié (prix journalier)', 1, 4, 1, 12500, 'MO001');
DO $$ BEGIN PERFORM emettre_document(33, '2026-02-27'); END $$;

-- Devis n°5 (accepte) – 2026-03-03
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(5, 'devis', '2026-02-27', 'brouillon', NULL, NULL, FALSE, NULL, 2, 'TVA19', 'CLI011', 16, NULL);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (5, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(5, 1, 'Prestation de maintenance');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(5, 1, 1, 'Technicien de mise en service et essais (prix journalier)', 1, 10, 2, 30000, 'MO009'),
(5, 1, 2, 'Spécialiste mise à la terre (prix journalier)', 1, 10, 5, 15000, 'MO010'),
(5, 1, 3, 'Manœuvre (prix journalier)', 1, 1, 3, 6000, 'MO008'),
(5, 1, 4, 'Potence d''éclairage public 6 m', 10, NULL, NULL, 120000, 'ECL014');
DO $$ BEGIN PERFORM emettre_document(5, '2026-03-03'); END $$;
UPDATE documents SET statut = 'accepte' WHERE id_document = 5;

-- Devis n°6 (expire) – 2026-03-10
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(6, 'devis', '2026-03-08', 'brouillon', NULL, NULL, TRUE, 'Exonération : organisme à but non lucratif (fictif)', 2, 'TVA19', 'CLI008', 11, 12);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (6, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(6, 1, 'I – Fournitures'),
(6, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(6, 1, 1, 'Coffret modulaire 18 modules', 10, NULL, NULL, 22000, 'PRO009'),
(6, 1, 2, 'Câble U1000 R2V 3G6 mm²', 50, NULL, NULL, 2800, 'CAB006'),
(6, 1, 3, 'Projecteur LED extérieur 100 W', 6, NULL, NULL, 22500, 'ECL005'),
(6, 1, 4, 'Disjoncteur bipolaire 40 A', 2, NULL, NULL, 8500, 'PRO004'),
(6, 1, 5, 'Câble TH 2,5 mm² (rouleau de 100 m)', 8, NULL, NULL, 25000, 'CAB002'),
(6, 1, 6, 'Câble TH 1,5 mm² (rouleau de 100 m)', 9, NULL, NULL, 18000, 'CAB001'),
(6, 2, 1, 'Spécialiste mise à la terre (prix journalier)', 1, 3, 5, 15000, 'MO010'),
(6, 2, 2, 'Aide-électricien (prix journalier)', 1, 7, 2, 10000, 'MO002'),
(6, 2, 3, 'Électricien qualifié (prix journalier)', 1, 7, 1, 12500, 'MO001');
DO $$ BEGIN PERFORM emettre_document(6, '2026-03-10'); END $$;
UPDATE documents SET statut = 'expire' WHERE id_document = 6;

-- Avoir n°51 sur la facture n°33 – 2026-03-10
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(51, 'avoir', '2026-03-10', 'brouillon', 2, NULL, FALSE, NULL, 3, 'TVA19', 'CLI008', 11, 12);
INSERT INTO avoirs (id_document, motif_avoir, id_facture) VALUES (51, 'Erreur de facturation : prix unitaire erroné (fictif)', 33);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(51, 1, 'I – Fournitures'),
(51, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(51, 1, 1, 'Collier de serrage nylon (sachet de 100)', 2, NULL, NULL, 1600, 'CAB012'),
(51, 1, 2, 'Coffret modulaire 18 modules', 20, NULL, NULL, 22000, 'PRO009'),
(51, 1, 3, 'Disjoncteur DPN 32 A', 12, NULL, NULL, 5200, 'PRO003'),
(51, 1, 4, 'Cellule crépusculaire', 12, NULL, NULL, 7700, 'ECL013'),
(51, 1, 5, 'Ampoule LED GU10 5 W', 2, NULL, NULL, 1200, 'ECL009'),
(51, 2, 1, 'Technicien réseaux et télécoms (prix journalier)', 1, 8, 1, 20000, 'MO004'),
(51, 2, 2, 'Manœuvre (prix journalier)', 1, 6, 3, 6000, 'MO008'),
(51, 2, 3, 'Électricien qualifié (prix journalier)', 1, 4, 1, 12500, 'MO001');
DO $$ BEGIN PERFORM emettre_document(51, '2026-03-10'); END $$;

-- Devis n°7 (accepte) – 2026-03-12
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(7, 'devis', '2026-03-09', 'brouillon', NULL, NULL, FALSE, NULL, 2, 'TVA19', 'CLI014', 20, 21);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (7, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(7, 1, 'I – Fournitures'),
(7, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(7, 1, 1, 'Potence d''éclairage public 6 m', 2, NULL, NULL, 120800, 'ECL014'),
(7, 1, 2, 'Poussoir lumineux', 15, NULL, NULL, 1700, 'APP004'),
(7, 1, 3, 'Coffret modulaire 18 modules', 4, NULL, NULL, 22000, 'PRO009'),
(7, 1, 4, 'Switch 8 ports gigabit', 15, NULL, NULL, 34500, 'TEL006'),
(7, 1, 5, 'Enregistreur vidéo 8 voies', 6, NULL, NULL, 85000, 'TEL011'),
(7, 1, 6, 'Boîte de dérivation étanche 100x100', 6, NULL, NULL, 1500, 'CAB014'),
(7, 2, 1, 'Manœuvre (prix journalier)', 1, 7, 5, 6000, 'MO008'),
(7, 2, 2, 'Technicien réseaux et télécoms (prix journalier)', 1, 6, 1, 20000, 'MO004');
DO $$ BEGIN PERFORM emettre_document(7, '2026-03-12'); END $$;
UPDATE documents SET statut = 'accepte' WHERE id_document = 7;

-- Facture n°34 (classe P) – 2026-03-18
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(34, 'facture', '2026-03-18', 'brouillon', NULL, NULL, FALSE, NULL, 3, 'TVA19', 'CLI011', 16, NULL);
INSERT INTO factures (id_document, date_echeance, id_devis) VALUES (34, '2026-04-17', 5);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(34, 1, 'Prestation de maintenance');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(34, 1, 1, 'Technicien de mise en service et essais (prix journalier)', 1, 10, 2, 30000, 'MO009'),
(34, 1, 2, 'Spécialiste mise à la terre (prix journalier)', 1, 10, 5, 15000, 'MO010'),
(34, 1, 3, 'Manœuvre (prix journalier)', 1, 1, 3, 6000, 'MO008'),
(34, 1, 4, 'Potence d''éclairage public 6 m', 10, NULL, NULL, 120000, 'ECL014');
DO $$ BEGIN PERFORM emettre_document(34, '2026-03-18'); END $$;

-- Règlement de la facture n°34 – 2026-03-25
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (34, '2026-03-25', 1531170, 'cheque', 'CHQ-2026-0004');

-- Facture n°35 (classe P) – 2026-04-06
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(35, 'facture', '2026-04-06', 'brouillon', NULL, NULL, FALSE, NULL, 3, 'TVA19', 'CLI014', 20, 21);
INSERT INTO factures (id_document, date_echeance, id_devis) VALUES (35, '2026-05-06', 7);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(35, 1, 'I – Fournitures'),
(35, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(35, 1, 1, 'Potence d''éclairage public 6 m', 2, NULL, NULL, 120800, 'ECL014'),
(35, 1, 2, 'Poussoir lumineux', 15, NULL, NULL, 1700, 'APP004'),
(35, 1, 3, 'Coffret modulaire 18 modules', 4, NULL, NULL, 22000, 'PRO009'),
(35, 1, 4, 'Switch 8 ports gigabit', 15, NULL, NULL, 34500, 'TEL006'),
(35, 1, 5, 'Enregistreur vidéo 8 voies', 6, NULL, NULL, 85000, 'TEL011'),
(35, 1, 6, 'Boîte de dérivation étanche 100x100', 6, NULL, NULL, 1500, 'CAB014'),
(35, 2, 1, 'Manœuvre (prix journalier)', 1, 7, 5, 6000, 'MO008'),
(35, 2, 2, 'Technicien réseaux et télécoms (prix journalier)', 1, 6, 1, 20000, 'MO004');
DO $$ BEGIN PERFORM emettre_document(35, '2026-04-06'); END $$;

-- Devis n°8 (accepte) – 2026-04-11
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(8, 'devis', '2026-04-11', 'brouillon', NULL, NULL, FALSE, NULL, 2, 'TVA19', 'CLI017', 25, NULL);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (8, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(8, 1, 'I – Bâtiment principal'),
(8, 2, 'II – Éclairage extérieur'),
(8, 3, 'III – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(8, 1, 1, 'Câble TH 4 mm² (rouleau de 100 m)', 1, NULL, NULL, 38000, 'CAB003'),
(8, 1, 2, 'Disjoncteur DPN 32 A', 12, NULL, NULL, 5200, 'PRO003'),
(8, 1, 3, 'Coffret de communication 13 modules', 8, NULL, NULL, 24000, 'TEL014'),
(8, 1, 4, 'Point d''accès Wi-Fi', 24, NULL, NULL, 48000, 'TEL007'),
(8, 1, 5, 'Boîte d''encastrement Ø67', 3, NULL, NULL, 300, 'APP012'),
(8, 2, 1, 'Applique murale extérieure LED', 8, NULL, NULL, 12500, 'ECL010'),
(8, 2, 2, 'Cellule crépusculaire', 10, NULL, NULL, 8000, 'ECL013'),
(8, 2, 3, 'Lampe de secours autonome 1 h', 4, NULL, NULL, 13500, 'ECL012'),
(8, 3, 1, 'Technicien de mise en service et essais (prix journalier)', 1, 9, 1, 30000, 'MO009');
DO $$ BEGIN PERFORM emettre_document(8, '2026-04-11'); END $$;
UPDATE documents SET statut = 'accepte' WHERE id_document = 8;

-- Règlement de la facture n°34 – 2026-04-13
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (34, '2026-04-13', 1531170, 'cheque', 'CHQ-2026-0005');

-- Règlement de la facture n°35 – 2026-04-18
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (35, '2026-04-18', 2053008, 'virement', 'VIR-2026-0006');

-- Facture n°36 (classe P) – 2026-04-23
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(36, 'facture', '2026-04-23', 'brouillon', NULL, NULL, FALSE, NULL, 3, 'TVA19', 'CLI017', 25, NULL);
INSERT INTO factures (id_document, date_echeance, id_devis) VALUES (36, '2026-05-23', 8);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(36, 1, 'I – Bâtiment principal'),
(36, 2, 'II – Éclairage extérieur'),
(36, 3, 'III – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(36, 1, 1, 'Câble TH 4 mm² (rouleau de 100 m)', 1, NULL, NULL, 38000, 'CAB003'),
(36, 1, 2, 'Disjoncteur DPN 32 A', 12, NULL, NULL, 5200, 'PRO003'),
(36, 1, 3, 'Coffret de communication 13 modules', 8, NULL, NULL, 24000, 'TEL014'),
(36, 1, 4, 'Point d''accès Wi-Fi', 24, NULL, NULL, 48000, 'TEL007'),
(36, 1, 5, 'Boîte d''encastrement Ø67', 3, NULL, NULL, 300, 'APP012'),
(36, 2, 1, 'Applique murale extérieure LED', 8, NULL, NULL, 12500, 'ECL010'),
(36, 2, 2, 'Cellule crépusculaire', 10, NULL, NULL, 8000, 'ECL013'),
(36, 2, 3, 'Lampe de secours autonome 1 h', 4, NULL, NULL, 13500, 'ECL012'),
(36, 3, 1, 'Technicien de mise en service et essais (prix journalier)', 1, 9, 1, 30000, 'MO009');
DO $$ BEGIN PERFORM emettre_document(36, '2026-04-23'); END $$;

-- Règlement de la facture n°36 – 2026-04-23
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (36, '2026-04-23', 697362, 'especes', NULL);

-- Devis n°9 (expire) – 2026-04-28
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(9, 'devis', '2026-04-27', 'brouillon', NULL, NULL, FALSE, NULL, 2, 'TVA19', 'CLI013', 19, NULL);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (9, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(9, 1, 'I – Bâtiment principal'),
(9, 2, 'II – Éclairage extérieur'),
(9, 3, 'III – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(9, 1, 1, 'Enregistreur vidéo 8 voies', 2, NULL, NULL, 85000, 'TEL011'),
(9, 1, 2, 'Fibre optique monomode 4 brins', 150, NULL, NULL, 900, 'TEL009'),
(9, 1, 3, 'Interrupteur simple allumage', 24, NULL, NULL, 1500, 'APP001'),
(9, 1, 4, 'Câble U1000 R2V 4G16 mm²', 12.50, NULL, NULL, 6500, 'CAB007'),
(9, 2, 1, 'Lampe de secours autonome 1 h', 12, NULL, NULL, 13500, 'ECL012'),
(9, 2, 2, 'Bandeau LED 5 m avec alimentation', 12, NULL, NULL, 11000, 'ECL011'),
(9, 2, 3, 'Hublot LED étanche 18 W', 10, NULL, NULL, 9000, 'ECL001'),
(9, 3, 1, 'Électricien qualifié (prix journalier)', 1, 9, 5, 12500, 'MO001'),
(9, 3, 2, 'Maçon pour saignées et scellements (prix journalier)', 1, 10, 2, 10000, 'MO007'),
(9, 3, 3, 'Aide-électricien (prix journalier)', 1, 9, 2, 10000, 'MO002');
DO $$ BEGIN PERFORM emettre_document(9, '2026-04-28'); END $$;
UPDATE documents SET statut = 'expire' WHERE id_document = 9;

-- Devis n°10 (refuse) – 2026-05-05
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(10, 'devis', '2026-05-03', 'brouillon', NULL, NULL, FALSE, NULL, 2, 'TVA19', 'CLI008', 11, 12);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (10, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(10, 1, 'I – Fournitures'),
(10, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(10, 1, 1, 'Prise de courant 2P+T 16 A', 20, NULL, NULL, 1500, 'APP005'),
(10, 1, 2, 'Peigne de raccordement 12 modules', 3, NULL, NULL, 3500, 'PRO011'),
(10, 1, 3, 'Disjoncteur DPN 16 A', 30, NULL, NULL, 4300, 'PRO001'),
(10, 2, 1, 'Spécialiste mise à la terre (prix journalier)', 1, 3, 2, 15000, 'MO010');
DO $$ BEGIN PERFORM emettre_document(10, '2026-05-05'); END $$;
UPDATE documents SET statut = 'refuse' WHERE id_document = 10;

-- Devis n°11 (accepte) – 2026-05-07
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(11, 'devis', '2026-05-04', 'brouillon', NULL, NULL, FALSE, NULL, 2, 'TVA19', 'CLI023', 34, NULL);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (11, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(11, 1, 'I – Bâtiment principal'),
(11, 2, 'II – Éclairage extérieur'),
(11, 3, 'III – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(11, 1, 1, 'Enregistreur vidéo 8 voies', 2, NULL, NULL, 85000, 'TEL011'),
(11, 1, 2, 'Disjoncteur tétrapolaire 63 A', 15, NULL, NULL, 32000, 'PRO005'),
(11, 1, 3, 'Câble réseau catégorie 6 U/UTP (bobine de 305 m)', 3, NULL, NULL, 104000, 'TEL001'),
(11, 1, 4, 'Câble TH 2,5 mm² (rouleau de 100 m)', 5, NULL, NULL, 25000, 'CAB002'),
(11, 1, 5, 'Interrupteur différentiel 40 A 30 mA', 30, NULL, NULL, 18000, 'PRO006'),
(11, 2, 1, 'Dalle LED 60x60 40 W', 1, NULL, NULL, 16800, 'ECL004'),
(11, 2, 2, 'Projecteur LED extérieur 100 W', 8, NULL, NULL, 22500, 'ECL005'),
(11, 2, 3, 'Projecteur LED extérieur 50 W', 12, NULL, NULL, 14000, 'ECL006'),
(11, 3, 1, 'Maçon pour saignées et scellements (prix journalier)', 1, 9, 3, 10000, 'MO007');
DO $$ BEGIN PERFORM emettre_document(11, '2026-05-07'); END $$;
UPDATE documents SET statut = 'accepte' WHERE id_document = 11;

-- Facture n°37 (classe A) – 2026-05-14
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(37, 'facture', '2026-05-14', 'brouillon', 2, NULL, FALSE, NULL, 3, 'TVA19', 'CLI020', 29, 30);
INSERT INTO factures (id_document, date_echeance, id_devis) VALUES (37, '2026-06-13', NULL);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(37, 1, 'I – Fournitures'),
(37, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(37, 1, 1, 'Plaque de finition simple', 8, NULL, NULL, 500, 'APP010'),
(37, 1, 2, 'Onduleur 1000 VA', 8, NULL, NULL, 74700, 'TEL008'),
(37, 1, 3, 'Disjoncteur bipolaire 40 A', 6, NULL, NULL, 7700, 'PRO004'),
(37, 1, 4, 'Hublot LED étanche 18 W', 24, NULL, NULL, 9000, 'ECL001'),
(37, 1, 5, 'Switch 8 ports gigabit', 2, NULL, NULL, 35000, 'TEL006'),
(37, 2, 1, 'Maçon pour saignées et scellements (prix journalier)', 1, 2, 4, 10000, 'MO007');
DO $$ BEGIN PERFORM emettre_document(37, '2026-05-14'); END $$;

-- Devis n°12 (accepte) – 2026-05-17
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(12, 'devis', '2026-05-14', 'brouillon', NULL, NULL, FALSE, NULL, 2, 'TVA19', 'CLI001', 1, NULL);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (12, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(12, 1, 'I – Bâtiment principal'),
(12, 2, 'II – Éclairage extérieur'),
(12, 3, 'III – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(12, 1, 1, 'Prise de courant 2P+T 16 A', 24, NULL, NULL, 1500, 'APP005'),
(12, 1, 2, 'Disjoncteur tétrapolaire 63 A', 15, NULL, NULL, 31700, 'PRO005'),
(12, 1, 3, 'Disjoncteur DPN 20 A', 30, NULL, NULL, 4800, 'PRO002'),
(12, 2, 1, 'Réglette LED 1,20 m', 15, NULL, NULL, 8500, 'ECL003'),
(12, 2, 2, 'Potence d''éclairage public 6 m', 20, NULL, NULL, 112900, 'ECL014'),
(12, 2, 3, 'Applique murale extérieure LED', 4, NULL, NULL, 13600, 'ECL010'),
(12, 2, 4, 'Dalle LED 60x60 40 W', 10, NULL, NULL, 16000, 'ECL004'),
(12, 3, 1, 'Aide-électricien (prix journalier)', 1, 7, 3, 10000, 'MO002'),
(12, 3, 2, 'Ingénieur d''études électricité (prix journalier)', 1, 1, 2, 50000, 'MO006');
DO $$ BEGIN PERFORM emettre_document(12, '2026-05-17'); END $$;
UPDATE documents SET statut = 'accepte' WHERE id_document = 12;

-- Règlement de la facture n°36 – 2026-05-17
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (36, '2026-05-17', 1627178, 'mobile_money', 'MM-2026-0008');

-- Avoir n°52 sur la facture n°37 – 2026-05-28
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(52, 'avoir', '2026-05-28', 'brouillon', 2, NULL, FALSE, NULL, 3, 'TVA19', 'CLI020', 29, 30);
INSERT INTO avoirs (id_document, motif_avoir, id_facture) VALUES (52, 'Annulation de la commande par le client (fictif)', 37);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(52, 1, 'I – Fournitures'),
(52, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(52, 1, 1, 'Plaque de finition simple', 8, NULL, NULL, 500, 'APP010'),
(52, 1, 2, 'Onduleur 1000 VA', 8, NULL, NULL, 74700, 'TEL008'),
(52, 1, 3, 'Disjoncteur bipolaire 40 A', 6, NULL, NULL, 7700, 'PRO004'),
(52, 1, 4, 'Hublot LED étanche 18 W', 24, NULL, NULL, 9000, 'ECL001'),
(52, 1, 5, 'Switch 8 ports gigabit', 2, NULL, NULL, 35000, 'TEL006'),
(52, 2, 1, 'Maçon pour saignées et scellements (prix journalier)', 1, 2, 4, 10000, 'MO007');
DO $$ BEGIN PERFORM emettre_document(52, '2026-05-28'); END $$;

-- Facture n°38 (classe P) – 2026-05-29
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(38, 'facture', '2026-05-29', 'brouillon', NULL, NULL, FALSE, NULL, 3, 'TVA19', 'CLI023', 34, NULL);
INSERT INTO factures (id_document, date_echeance, id_devis) VALUES (38, '2026-06-28', 11);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(38, 1, 'I – Bâtiment principal'),
(38, 2, 'II – Éclairage extérieur'),
(38, 3, 'III – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(38, 1, 1, 'Enregistreur vidéo 8 voies', 2, NULL, NULL, 85000, 'TEL011'),
(38, 1, 2, 'Disjoncteur tétrapolaire 63 A', 15, NULL, NULL, 32000, 'PRO005'),
(38, 1, 3, 'Câble réseau catégorie 6 U/UTP (bobine de 305 m)', 3, NULL, NULL, 104000, 'TEL001'),
(38, 1, 4, 'Câble TH 2,5 mm² (rouleau de 100 m)', 5, NULL, NULL, 25000, 'CAB002'),
(38, 1, 5, 'Interrupteur différentiel 40 A 30 mA', 30, NULL, NULL, 18000, 'PRO006'),
(38, 2, 1, 'Dalle LED 60x60 40 W', 1, NULL, NULL, 16800, 'ECL004'),
(38, 2, 2, 'Projecteur LED extérieur 100 W', 8, NULL, NULL, 22500, 'ECL005'),
(38, 2, 3, 'Projecteur LED extérieur 50 W', 12, NULL, NULL, 14000, 'ECL006'),
(38, 3, 1, 'Maçon pour saignées et scellements (prix journalier)', 1, 9, 3, 10000, 'MO007');
DO $$ BEGIN PERFORM emettre_document(38, '2026-05-29'); END $$;

-- Règlement de la facture n°38 – 2026-05-31
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (38, '2026-05-31', 2697197, 'especes', NULL);

-- Devis n°13 (expire) – 2026-06-12
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(13, 'devis', '2026-06-08', 'brouillon', NULL, NULL, TRUE, 'Exonération : organisme à but non lucratif (fictif)', 2, 'TVA19', 'CLI018', 26, 27);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (13, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(13, 1, 'I – Fournitures'),
(13, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(13, 1, 1, 'Enregistreur vidéo 8 voies', 1, NULL, NULL, 85000, 'TEL011'),
(13, 1, 2, 'Répartiteur TV 4 sorties', 15, NULL, NULL, 3500, 'TEL013'),
(13, 1, 3, 'Câble réseau catégorie 6 U/UTP (bobine de 305 m)', 3, NULL, NULL, 88400, 'TEL001'),
(13, 1, 4, 'Ampoule LED GU10 5 W', 15, NULL, NULL, 1200, 'ECL009'),
(13, 2, 1, 'Ingénieur d''études électricité (prix journalier)', 1, 9, 1, 50000, 'MO006');
DO $$ BEGIN PERFORM emettre_document(13, '2026-06-12'); END $$;
UPDATE documents SET statut = 'expire' WHERE id_document = 13;

-- Devis n°14 (accepte) – 2026-06-16
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(14, 'devis', '2026-06-14', 'brouillon', NULL, NULL, FALSE, NULL, 2, 'TVA19', 'CLI004', 5, 6);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (14, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(14, 1, 'Prestation de maintenance');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(14, 1, 1, 'Technicien réseaux et télécoms (prix journalier)', 1, 5, 4, 21600, 'MO004'),
(14, 1, 2, 'Spécialiste mise à la terre (prix journalier)', 1, 7, 2, 15000, 'MO010'),
(14, 1, 3, 'Ingénieur d''études électricité (prix journalier)', 1, 5, 5, 50000, 'MO006'),
(14, 1, 4, 'Bandeau LED 5 m avec alimentation', 12, NULL, NULL, 11000, 'ECL011'),
(14, 1, 5, 'Câble coaxial RG6', 100, NULL, NULL, 600, 'TEL002');
DO $$ BEGIN PERFORM emettre_document(14, '2026-06-16'); END $$;
UPDATE documents SET statut = 'accepte' WHERE id_document = 14;

-- Facture n°39 (classe P) – 2026-06-16
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(39, 'facture', '2026-06-16', 'brouillon', NULL, NULL, FALSE, NULL, 3, 'TVA19', 'CLI001', 1, NULL);
INSERT INTO factures (id_document, date_echeance, id_devis) VALUES (39, '2026-07-16', 12);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(39, 1, 'I – Bâtiment principal'),
(39, 2, 'II – Éclairage extérieur'),
(39, 3, 'III – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(39, 1, 1, 'Prise de courant 2P+T 16 A', 24, NULL, NULL, 1500, 'APP005'),
(39, 1, 2, 'Disjoncteur tétrapolaire 63 A', 15, NULL, NULL, 31700, 'PRO005'),
(39, 1, 3, 'Disjoncteur DPN 20 A', 30, NULL, NULL, 4800, 'PRO002'),
(39, 2, 1, 'Réglette LED 1,20 m', 15, NULL, NULL, 8500, 'ECL003'),
(39, 2, 2, 'Potence d''éclairage public 6 m', 20, NULL, NULL, 112900, 'ECL014'),
(39, 2, 3, 'Applique murale extérieure LED', 4, NULL, NULL, 13600, 'ECL010'),
(39, 2, 4, 'Dalle LED 60x60 40 W', 10, NULL, NULL, 16000, 'ECL004'),
(39, 3, 1, 'Aide-électricien (prix journalier)', 1, 7, 3, 10000, 'MO002'),
(39, 3, 2, 'Ingénieur d''études électricité (prix journalier)', 1, 1, 2, 50000, 'MO006');
DO $$ BEGIN PERFORM emettre_document(39, '2026-06-16'); END $$;

-- Règlement de la facture n°39 – 2026-06-16
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (39, '2026-06-16', 2125870, 'cheque', 'CHQ-2026-0010');

-- Facture n°40 (classe P) – 2026-07-03
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(40, 'facture', '2026-07-03', 'brouillon', NULL, NULL, FALSE, NULL, 3, 'TVA19', 'CLI004', 5, 6);
INSERT INTO factures (id_document, date_echeance, id_devis) VALUES (40, '2026-08-02', 14);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(40, 1, 'Prestation de maintenance');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(40, 1, 1, 'Technicien réseaux et télécoms (prix journalier)', 1, 5, 4, 21600, 'MO004'),
(40, 1, 2, 'Spécialiste mise à la terre (prix journalier)', 1, 7, 2, 15000, 'MO010'),
(40, 1, 3, 'Ingénieur d''études électricité (prix journalier)', 1, 5, 5, 50000, 'MO006'),
(40, 1, 4, 'Bandeau LED 5 m avec alimentation', 12, NULL, NULL, 11000, 'ECL011'),
(40, 1, 5, 'Câble coaxial RG6', 100, NULL, NULL, 600, 'TEL002');
DO $$ BEGIN PERFORM emettre_document(40, '2026-07-03'); END $$;

-- Règlement de la facture n°40 – 2026-07-07
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (40, '2026-07-07', 2485170, 'virement', 'VIR-2026-0012');

-- Devis n°15 (refuse) – 2026-07-14
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(15, 'devis', '2026-07-14', 'brouillon', NULL, NULL, FALSE, NULL, 2, 'TVA19', 'CLI013', 19, NULL);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (15, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(15, 1, 'I – Fournitures'),
(15, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(15, 1, 1, 'Hublot LED étanche 18 W', 6, NULL, NULL, 9000, 'ECL001'),
(15, 1, 2, 'Câble réseau catégorie 6 U/UTP (bobine de 305 m)', 9, NULL, NULL, 95000, 'TEL001'),
(15, 1, 3, 'Détecteur de présence 360°', 24, NULL, NULL, 15000, 'APP013'),
(15, 1, 4, 'Goulotte PVC 40x25', 12.50, NULL, NULL, 1500, 'CAB010'),
(15, 2, 1, 'Maçon pour saignées et scellements (prix journalier)', 1, 9, 5, 10000, 'MO007'),
(15, 2, 2, 'Technicien de mise en service et essais (prix journalier)', 1, 3, 5, 30000, 'MO009');
DO $$ BEGIN PERFORM emettre_document(15, '2026-07-14'); END $$;
UPDATE documents SET statut = 'refuse' WHERE id_document = 15;

-- Règlement de la facture n°39 – 2026-07-18
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (39, '2026-07-18', 2125870, 'cheque', 'CHQ-2026-0011');

-- Facture n°41 (classe P) – 2026-07-21
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(41, 'facture', '2026-07-21', 'brouillon', NULL, NULL, FALSE, NULL, 3, 'TVA19', 'CLI007', 10, NULL);
INSERT INTO factures (id_document, date_echeance, id_devis) VALUES (41, '2026-08-20', NULL);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(41, 1, 'I – Bâtiment principal'),
(41, 2, 'II – Éclairage extérieur'),
(41, 3, 'III – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(41, 1, 1, 'Câble TH 6 mm² (rouleau de 100 m)', 6, NULL, NULL, 55000, 'CAB004'),
(41, 1, 2, 'Câble réseau catégorie 6 U/UTP (bobine de 305 m)', 7, NULL, NULL, 89500, 'TEL001'),
(41, 1, 3, 'Cordon de brassage RJ45 1 m', 24, NULL, NULL, 1500, 'TEL005'),
(41, 1, 4, 'Gaine ICTA Ø25', 50, NULL, NULL, 400, 'CAB009'),
(41, 2, 1, 'Hublot LED étanche 18 W', 30, NULL, NULL, 9000, 'ECL001'),
(41, 2, 2, 'Applique murale extérieure LED', 30, NULL, NULL, 13400, 'ECL010'),
(41, 3, 1, 'Aide-électricien (prix journalier)', 1, 2, 4, 11000, 'MO002'),
(41, 3, 2, 'Manœuvre (prix journalier)', 1, 4, 4, 6000, 'MO008'),
(41, 3, 3, 'Technicien de mise en service et essais (prix journalier)', 1, 1, 2, 30000, 'MO009');
DO $$ BEGIN PERFORM emettre_document(41, '2026-07-21'); END $$;

-- Règlement de la facture n°41 – 2026-07-23
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (41, '2026-07-23', 919894, 'virement', 'VIR-2026-0013');

-- Devis n°16 (accepte) – 2026-07-24
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(16, 'devis', '2026-07-24', 'brouillon', NULL, NULL, FALSE, NULL, 2, 'TVA19', 'CLI010', 14, 15);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (16, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(16, 1, 'I – Bâtiment principal'),
(16, 2, 'II – Éclairage extérieur'),
(16, 3, 'III – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(16, 1, 1, 'Switch 8 ports gigabit', 6, NULL, NULL, 35000, 'TEL006'),
(16, 1, 2, 'Boîte d''encastrement Ø67', 3, NULL, NULL, 300, 'APP012'),
(16, 1, 3, 'Gaine ICTA Ø20', 30, NULL, NULL, 300, 'CAB008'),
(16, 1, 4, 'Câble TH 1,5 mm² (rouleau de 100 m)', 3, NULL, NULL, 19600, 'CAB001'),
(16, 1, 5, 'Câble coaxial RG6', 150, NULL, NULL, 600, 'TEL002'),
(16, 2, 1, 'Spot LED encastré 7 W', 30, NULL, NULL, 3500, 'ECL002'),
(16, 2, 2, 'Dalle LED 60x60 40 W', 20, NULL, NULL, 16000, 'ECL004'),
(16, 2, 3, 'Hublot LED étanche 18 W', 6, NULL, NULL, 9000, 'ECL001'),
(16, 2, 4, 'Bandeau LED 5 m avec alimentation', 3, NULL, NULL, 11000, 'ECL011'),
(16, 3, 1, 'Technicien de mise en service et essais (prix journalier)', 1, 8, 5, 27900, 'MO009'),
(16, 3, 2, 'Aide-électricien (prix journalier)', 1, 1, 5, 10000, 'MO002');
DO $$ BEGIN PERFORM emettre_document(16, '2026-07-24'); END $$;
UPDATE documents SET statut = 'accepte' WHERE id_document = 16;

-- Facture n°42 (classe P) – 2026-08-07
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(42, 'facture', '2026-08-07', 'brouillon', NULL, NULL, FALSE, NULL, 3, 'TVA19', 'CLI010', 14, 15);
INSERT INTO factures (id_document, date_echeance, id_devis) VALUES (42, '2026-09-06', 16);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(42, 1, 'I – Bâtiment principal'),
(42, 2, 'II – Éclairage extérieur'),
(42, 3, 'III – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(42, 1, 1, 'Switch 8 ports gigabit', 6, NULL, NULL, 35000, 'TEL006'),
(42, 1, 2, 'Boîte d''encastrement Ø67', 3, NULL, NULL, 300, 'APP012'),
(42, 1, 3, 'Gaine ICTA Ø20', 30, NULL, NULL, 300, 'CAB008'),
(42, 1, 4, 'Câble TH 1,5 mm² (rouleau de 100 m)', 3, NULL, NULL, 19600, 'CAB001'),
(42, 1, 5, 'Câble coaxial RG6', 150, NULL, NULL, 600, 'TEL002'),
(42, 2, 1, 'Spot LED encastré 7 W', 30, NULL, NULL, 3500, 'ECL002'),
(42, 2, 2, 'Dalle LED 60x60 40 W', 20, NULL, NULL, 16000, 'ECL004'),
(42, 2, 3, 'Hublot LED étanche 18 W', 6, NULL, NULL, 9000, 'ECL001'),
(42, 2, 4, 'Bandeau LED 5 m avec alimentation', 3, NULL, NULL, 11000, 'ECL011'),
(42, 3, 1, 'Technicien de mise en service et essais (prix journalier)', 1, 8, 5, 27900, 'MO009'),
(42, 3, 2, 'Aide-électricien (prix journalier)', 1, 1, 5, 10000, 'MO002');
DO $$ BEGIN PERFORM emettre_document(42, '2026-08-07'); END $$;

-- Règlement de la facture n°42 – 2026-08-10
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (42, '2026-08-10', 2440690, 'virement', 'VIR-2026-0015');

-- Devis n°17 (accepte) – 2026-08-11
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(17, 'devis', '2026-08-10', 'brouillon', NULL, NULL, FALSE, NULL, 2, 'TVA19', 'CLI016', 23, 24);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (17, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(17, 1, 'I – Fournitures'),
(17, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(17, 1, 1, 'Cordon de brassage RJ45 1 m', 4, NULL, NULL, 1500, 'TEL005'),
(17, 1, 2, 'Peigne de raccordement 12 modules', 2, NULL, NULL, 3500, 'PRO011'),
(17, 1, 3, 'Poussoir lumineux', 30, NULL, NULL, 1800, 'APP004'),
(17, 2, 1, 'Technicien de mise en service et essais (prix journalier)', 1, 7, 5, 27100, 'MO009'),
(17, 2, 2, 'Technicien réseaux et télécoms (prix journalier)', 1, 5, 1, 20000, 'MO004'),
(17, 2, 3, 'Aide-électricien (prix journalier)', 1, 10, 3, 10000, 'MO002');
DO $$ BEGIN PERFORM emettre_document(17, '2026-08-11'); END $$;
UPDATE documents SET statut = 'accepte' WHERE id_document = 17;

-- Règlement de la facture n°41 – 2026-08-17
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (41, '2026-08-17', 1379842, 'cheque', 'CHQ-2026-0014');

-- Devis n°18 (expire) – 2026-08-20
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(18, 'devis', '2026-08-20', 'brouillon', NULL, 74500, TRUE, 'Exonération : organisme à but non lucratif (fictif)', 2, 'TVA19', 'CLI023', 34, NULL);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (18, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(18, 1, 'I – Fournitures'),
(18, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(18, 1, 1, 'Poussoir lumineux', 24, NULL, NULL, 1800, 'APP004'),
(18, 1, 2, 'Minuterie d''escalier modulaire', 2, NULL, NULL, 9500, 'APP014'),
(18, 1, 3, 'Point d''accès Wi-Fi', 4, NULL, NULL, 48000, 'TEL007'),
(18, 2, 1, 'Aide-électricien (prix journalier)', 1, 5, 2, 10000, 'MO002'),
(18, 2, 2, 'Technicien de maintenance industrielle (prix journalier)', 1, 4, 2, 22100, 'MO005'),
(18, 2, 3, 'Technicien de mise en service et essais (prix journalier)', 1, 8, 4, 30000, 'MO009');
DO $$ BEGIN PERFORM emettre_document(18, '2026-08-20'); END $$;
UPDATE documents SET statut = 'expire' WHERE id_document = 18;

-- Facture n°43 (classe P) – 2026-08-25
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(43, 'facture', '2026-08-25', 'brouillon', NULL, 57000, FALSE, NULL, 3, 'TVA19', 'CLI013', 19, NULL);
INSERT INTO factures (id_document, date_echeance, id_devis) VALUES (43, '2026-09-24', NULL);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(43, 1, 'Prestation de maintenance');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(43, 1, 1, 'Technicien de maintenance industrielle (prix journalier)', 1, 6, 1, 22000, 'MO005'),
(43, 1, 2, 'Technicien réseaux et télécoms (prix journalier)', 1, 6, 5, 20000, 'MO004'),
(43, 1, 3, 'Ingénieur d''études électricité (prix journalier)', 1, 7, 1, 55000, 'MO006'),
(43, 1, 4, 'Coffret modulaire 18 modules', 1, NULL, NULL, 22600, 'PRO009');
DO $$ BEGIN PERFORM emettre_document(43, '2026-08-25'); END $$;

-- Règlement de la facture n°43 – 2026-08-30
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (43, '2026-08-30', 774601, 'cheque', 'CHQ-2026-0016');

-- Facture n°44 (classe R) – 2026-09-08
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(44, 'facture', '2026-09-08', 'brouillon', NULL, NULL, FALSE, NULL, 3, 'TVA19', 'CLI016', 23, 24);
INSERT INTO factures (id_document, date_echeance, id_devis) VALUES (44, '2026-10-08', 17);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(44, 1, 'I – Fournitures'),
(44, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(44, 1, 1, 'Cordon de brassage RJ45 1 m', 4, NULL, NULL, 1500, 'TEL005'),
(44, 1, 2, 'Peigne de raccordement 12 modules', 2, NULL, NULL, 3500, 'PRO011'),
(44, 1, 3, 'Poussoir lumineux', 30, NULL, NULL, 1800, 'APP004'),
(44, 2, 1, 'Technicien de mise en service et essais (prix journalier)', 1, 7, 5, 27100, 'MO009'),
(44, 2, 2, 'Technicien réseaux et télécoms (prix journalier)', 1, 5, 1, 20000, 'MO004'),
(44, 2, 3, 'Aide-électricien (prix journalier)', 1, 10, 3, 10000, 'MO002');
DO $$ BEGIN PERFORM emettre_document(44, '2026-09-08'); END $$;

-- Devis n°19 (accepte) – 2026-09-15
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(19, 'devis', '2026-09-11', 'brouillon', NULL, 18500, FALSE, NULL, 2, 'TVA19', 'CLI022', 32, 33);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (19, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(19, 1, 'I – Fournitures'),
(19, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(19, 1, 1, 'Interrupteur va-et-vient', 3, NULL, NULL, 1500, 'APP002'),
(19, 1, 2, 'Disjoncteur DPN 16 A', 1, NULL, NULL, 4500, 'PRO001'),
(19, 1, 3, 'Boîte de dérivation étanche 100x100', 24, NULL, NULL, 1500, 'CAB014'),
(19, 1, 4, 'Spot LED encastré 7 W', 1, NULL, NULL, 3800, 'ECL002'),
(19, 1, 5, 'Cellule crépusculaire', 24, NULL, NULL, 7500, 'ECL013'),
(19, 1, 6, 'Câble U1000 R2V 3G2,5 mm²', 80, NULL, NULL, 1200, 'CAB005'),
(19, 2, 1, 'Électricien qualifié (prix journalier)', 1, 2, 2, 12500, 'MO001');
DO $$ BEGIN PERFORM emettre_document(19, '2026-09-15'); END $$;
UPDATE documents SET statut = 'accepte' WHERE id_document = 19;

-- Devis n°20 (refuse) – 2026-09-16
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(20, 'devis', '2026-09-12', 'brouillon', NULL, NULL, FALSE, NULL, 2, 'TVA19', 'CLI018', 26, 27);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (20, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(20, 1, 'I – Fournitures'),
(20, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(20, 1, 1, 'Baie de brassage 9U', 20, NULL, NULL, 67900, 'TEL003'),
(20, 1, 2, 'Enregistreur vidéo 8 voies', 30, NULL, NULL, 78800, 'TEL011'),
(20, 1, 3, 'Plaque de finition simple', 8, NULL, NULL, 500, 'APP010'),
(20, 1, 4, 'Potence d''éclairage public 6 m', 20, NULL, NULL, 120000, 'ECL014'),
(20, 1, 5, 'Coffret de communication 13 modules', 2, NULL, NULL, 24000, 'TEL014'),
(20, 1, 6, 'Cordon de brassage RJ45 1 m', 24, NULL, NULL, 1500, 'TEL005'),
(20, 2, 1, 'Chef de chantier électricité (prix journalier)', 1, 9, 5, 25000, 'MO003'),
(20, 2, 2, 'Ingénieur d''études électricité (prix journalier)', 1, 6, 3, 49500, 'MO006');
DO $$ BEGIN PERFORM emettre_document(20, '2026-09-16'); END $$;
UPDATE documents SET statut = 'refuse' WHERE id_document = 20;

-- Règlement de la facture n°44 – 2026-09-16
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (44, '2026-09-16', 590794, 'mobile_money', 'MM-2026-0018');

-- Règlement de la facture n°43 – 2026-09-20
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (43, '2026-09-20', 516400, 'especes', NULL);

-- Facture n°45 (classe R) – 2026-09-24
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(45, 'facture', '2026-09-24', 'brouillon', NULL, NULL, FALSE, NULL, 3, 'TVA19', 'CLI019', 28, NULL);
INSERT INTO factures (id_document, date_echeance, id_devis) VALUES (45, '2026-10-24', NULL);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(45, 1, 'I – Fournitures'),
(45, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(45, 1, 1, 'Potence d''éclairage public 6 m', 10, NULL, NULL, 120000, 'ECL014'),
(45, 1, 2, 'Peigne de raccordement 12 modules', 1, NULL, NULL, 3500, 'PRO011'),
(45, 1, 3, 'Interrupteur simple allumage', 24, NULL, NULL, 1500, 'APP001'),
(45, 1, 4, 'Répartiteur TV 4 sorties', 24, NULL, NULL, 3500, 'TEL013'),
(45, 2, 1, 'Manœuvre (prix journalier)', 1, 10, 3, 5900, 'MO008'),
(45, 2, 2, 'Électricien qualifié (prix journalier)', 1, 9, 5, 12500, 'MO001');
DO $$ BEGIN PERFORM emettre_document(45, '2026-09-24'); END $$;

-- Règlement de la facture n°45 – 2026-09-29
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (45, '2026-09-29', 984051, 'virement', 'VIR-2026-0020');

-- Facture n°46 (classe R) – 2026-10-06
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(46, 'facture', '2026-10-06', 'brouillon', NULL, 18500, FALSE, NULL, 3, 'TVA19', 'CLI022', 32, 33);
INSERT INTO factures (id_document, date_echeance, id_devis) VALUES (46, '2026-11-05', 19);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(46, 1, 'I – Fournitures'),
(46, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(46, 1, 1, 'Interrupteur va-et-vient', 3, NULL, NULL, 1500, 'APP002'),
(46, 1, 2, 'Disjoncteur DPN 16 A', 1, NULL, NULL, 4500, 'PRO001'),
(46, 1, 3, 'Boîte de dérivation étanche 100x100', 24, NULL, NULL, 1500, 'CAB014'),
(46, 1, 4, 'Spot LED encastré 7 W', 1, NULL, NULL, 3800, 'ECL002'),
(46, 1, 5, 'Cellule crépusculaire', 24, NULL, NULL, 7500, 'ECL013'),
(46, 1, 6, 'Câble U1000 R2V 3G2,5 mm²', 80, NULL, NULL, 1200, 'CAB005'),
(46, 2, 1, 'Électricien qualifié (prix journalier)', 1, 2, 2, 12500, 'MO001');
DO $$ BEGIN PERFORM emettre_document(46, '2026-10-06'); END $$;

-- Règlement de la facture n°46 – 2026-10-09
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (46, '2026-10-09', 127466, 'especes', 'ESP-2026-0022');

-- Règlement de la facture n°44 – 2026-10-10
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (44, '2026-10-10', 337597, 'cheque', 'CHQ-2026-0019');

-- Facture n°47 (classe R) – 2026-10-14
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(47, 'facture', '2026-10-14', 'brouillon', NULL, NULL, FALSE, NULL, 3, 'TVA19', 'CLI025', 37, NULL);
INSERT INTO factures (id_document, date_echeance, id_devis) VALUES (47, '2026-11-13', NULL);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(47, 1, 'I – Fournitures'),
(47, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(47, 1, 1, 'Lampe de secours autonome 1 h', 20, NULL, NULL, 13500, 'ECL012'),
(47, 1, 2, 'Contacteur jour/nuit 25 A', 20, NULL, NULL, 14000, 'PRO012'),
(47, 1, 3, 'Relais thermique 9-13 A', 6, NULL, NULL, 21000, 'PRO014'),
(47, 2, 1, 'Chef de chantier électricité (prix journalier)', 1, 1, 1, 26000, 'MO003'),
(47, 2, 2, 'Électricien qualifié (prix journalier)', 1, 8, 2, 12500, 'MO001');
DO $$ BEGIN PERFORM emettre_document(47, '2026-10-14'); END $$;

-- Règlement de la facture n°45 – 2026-10-18
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (45, '2026-10-18', 369019, 'virement', 'VIR-2026-0021');

-- Facture n°48 (classe N) – 2026-10-21
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(48, 'facture', '2026-10-21', 'brouillon', 5, NULL, FALSE, NULL, 3, 'TVA19', 'CLI003', 4, NULL);
INSERT INTO factures (id_document, date_echeance, id_devis) VALUES (48, '2026-11-20', NULL);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(48, 1, 'I – Fournitures'),
(48, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(48, 1, 1, 'Interrupteur va-et-vient', 24, NULL, NULL, 1500, 'APP002'),
(48, 1, 2, 'Cordon de brassage RJ45 1 m', 3, NULL, NULL, 1500, 'TEL005'),
(48, 1, 3, 'Spot LED encastré 7 W', 12, NULL, NULL, 3500, 'ECL002'),
(48, 1, 4, 'Boîte de dérivation étanche 100x100', 6, NULL, NULL, 1500, 'CAB014'),
(48, 1, 5, 'Fibre optique monomode 4 brins', 12.50, NULL, NULL, 900, 'TEL009'),
(48, 1, 6, 'Câble U1000 R2V 4G16 mm²', 200, NULL, NULL, 6500, 'CAB007'),
(48, 2, 1, 'Spécialiste mise à la terre (prix journalier)', 1, 1, 5, 15000, 'MO010'),
(48, 2, 2, 'Technicien réseaux et télécoms (prix journalier)', 1, 5, 4, 20200, 'MO004');
DO $$ BEGIN PERFORM emettre_document(48, '2026-10-21'); END $$;

-- Règlement de la facture n°47 – 2026-10-22
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (47, '2026-10-22', 376472, 'virement', 'VIR-2026-0024');

-- Facture n°49 (classe N) – 2026-10-28
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(49, 'facture', '2026-10-28', 'brouillon', 5, NULL, TRUE, 'Exonération : organisme à but non lucratif (fictif)', 3, 'TVA19', 'CLI006', 8, 9);
INSERT INTO factures (id_document, date_echeance, id_devis) VALUES (49, '2026-11-27', NULL);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(49, 1, 'I – Fournitures'),
(49, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(49, 1, 1, 'Câble U1000 R2V 4G16 mm²', 150, NULL, NULL, 6500, 'CAB007'),
(49, 1, 2, 'Détecteur de présence 360°', 30, NULL, NULL, 15000, 'APP013'),
(49, 1, 3, 'Ampoule LED E27 12 W', 20, NULL, NULL, 1600, 'ECL008'),
(49, 1, 4, 'Câble U1000 R2V 3G6 mm²', 12.50, NULL, NULL, 2800, 'CAB006'),
(49, 1, 5, 'Contacteur jour/nuit 25 A', 20, NULL, NULL, 14000, 'PRO012'),
(49, 1, 6, 'Hublot LED étanche 18 W', 20, NULL, NULL, 9000, 'ECL001'),
(49, 2, 1, 'Électricien qualifié (prix journalier)', 1, 6, 1, 12500, 'MO001'),
(49, 2, 2, 'Aide-électricien (prix journalier)', 1, 7, 5, 10000, 'MO002'),
(49, 2, 3, 'Technicien de mise en service et essais (prix journalier)', 1, 10, 1, 30000, 'MO009');
DO $$ BEGIN PERFORM emettre_document(49, '2026-10-28'); END $$;

-- Règlement de la facture n°46 – 2026-10-30
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (46, '2026-10-30', 106222, 'mobile_money', 'MM-2026-0023');

-- Règlement de la facture n°47 – 2026-11-05
INSERT INTO reglements (id_facture, date_reglement, montant, mode_paiement, reference_paiement) VALUES (47, '2026-11-05', 268909, 'cheque', 'CHQ-2026-0025');

-- Devis n°21 (envoye) – 2026-11-12
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(21, 'devis', '2026-11-08', 'brouillon', NULL, NULL, FALSE, NULL, 2, 'TVA19', 'CLI023', 34, NULL);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (21, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(21, 1, 'Prestation de maintenance');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(21, 1, 1, 'Manœuvre (prix journalier)', 1, 7, 1, 6000, 'MO008'),
(21, 1, 2, 'Technicien réseaux et télécoms (prix journalier)', 1, 5, 5, 20000, 'MO004'),
(21, 1, 3, 'Cordon de brassage RJ45 1 m', 24, NULL, NULL, 1500, 'TEL005'),
(21, 1, 4, 'Interrupteur simple allumage', 1, NULL, NULL, 1500, 'APP001');
DO $$ BEGIN PERFORM emettre_document(21, '2026-11-12'); END $$;

-- Devis n°22 (envoye) – 2026-11-16
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(22, 'devis', '2026-11-14', 'brouillon', NULL, NULL, FALSE, NULL, 2, 'TVA19', 'CLI003', 4, NULL);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (22, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(22, 1, 'I – Bâtiment principal'),
(22, 2, 'II – Éclairage extérieur'),
(22, 3, 'III – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(22, 1, 1, 'Point d''accès Wi-Fi', 6, NULL, NULL, 48000, 'TEL007'),
(22, 1, 2, 'Câble U1000 R2V 4G16 mm²', 50, NULL, NULL, 6500, 'CAB007'),
(22, 1, 3, 'Disjoncteur DPN 16 A', 1, NULL, NULL, 4500, 'PRO001'),
(22, 2, 1, 'Ampoule LED GU10 5 W', 2, NULL, NULL, 1200, 'ECL009'),
(22, 2, 2, 'Spot LED encastré 7 W', 30, NULL, NULL, 3500, 'ECL002'),
(22, 2, 3, 'Hublot LED étanche 18 W', 20, NULL, NULL, 9000, 'ECL001'),
(22, 2, 4, 'Ampoule LED E27 12 W', 10, NULL, NULL, 1500, 'ECL008'),
(22, 3, 1, 'Technicien de mise en service et essais (prix journalier)', 1, 5, 3, 30000, 'MO009'),
(22, 3, 2, 'Technicien réseaux et télécoms (prix journalier)', 1, 3, 3, 20000, 'MO004');
DO $$ BEGIN PERFORM emettre_document(22, '2026-11-16'); END $$;

-- Devis n°23 (envoye) – 2026-11-19
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(23, 'devis', '2026-11-18', 'brouillon', NULL, NULL, FALSE, NULL, 2, 'TVA19', 'CLI008', 11, 12);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (23, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(23, 1, 'I – Fournitures'),
(23, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(23, 1, 1, 'Prise TV/SAT', 20, NULL, NULL, 2500, 'APP007'),
(23, 1, 2, 'Plaque de finition simple', 3, NULL, NULL, 500, 'APP010'),
(23, 1, 3, 'Minuterie d''escalier modulaire', 3, NULL, NULL, 9500, 'APP014'),
(23, 1, 4, 'Chemin de câbles galvanisé 100 mm', 30, NULL, NULL, 4000, 'CAB011'),
(23, 2, 1, 'Technicien de mise en service et essais (prix journalier)', 1, 3, 5, 31600, 'MO009'),
(23, 2, 2, 'Manœuvre (prix journalier)', 1, 9, 4, 5600, 'MO008');
DO $$ BEGIN PERFORM emettre_document(23, '2026-11-19'); END $$;

-- Facture n°50 (classe N) – 2026-11-25
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(50, 'facture', '2026-11-25', 'brouillon', NULL, NULL, TRUE, 'Exonération : organisme à but non lucratif (fictif)', 3, 'TVA19', 'CLI009', 13, NULL);
INSERT INTO factures (id_document, date_echeance, id_devis) VALUES (50, '2026-12-25', NULL);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(50, 1, 'I – Bâtiment principal'),
(50, 2, 'II – Éclairage extérieur'),
(50, 3, 'III – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(50, 1, 1, 'Disjoncteur DPN 20 A', 2, NULL, NULL, 4800, 'PRO002'),
(50, 1, 2, 'Coffret modulaire 36 modules', 20, NULL, NULL, 39600, 'PRO010'),
(50, 1, 3, 'Cordon de brassage RJ45 1 m', 12, NULL, NULL, 1500, 'TEL005'),
(50, 1, 4, 'Contacteur jour/nuit 25 A', 24, NULL, NULL, 14000, 'PRO012'),
(50, 2, 1, 'Potence d''éclairage public 6 m', 6, NULL, NULL, 120000, 'ECL014'),
(50, 2, 2, 'Ampoule LED GU10 5 W', 12, NULL, NULL, 1200, 'ECL009'),
(50, 3, 1, 'Aide-électricien (prix journalier)', 1, 4, 5, 10000, 'MO002');
DO $$ BEGIN PERFORM emettre_document(50, '2026-11-25'); END $$;

-- Devis n°24 (envoye) – 2026-11-27
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(24, 'devis', '2026-11-26', 'brouillon', 10, NULL, FALSE, NULL, 2, 'TVA19', 'CLI013', 19, NULL);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (24, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(24, 1, 'I – Bâtiment principal'),
(24, 2, 'II – Éclairage extérieur'),
(24, 3, 'III – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(24, 1, 1, 'Disjoncteur DPN 20 A', 6, NULL, NULL, 4800, 'PRO002'),
(24, 1, 2, 'Poussoir lumineux', 15, NULL, NULL, 1800, 'APP004'),
(24, 1, 3, 'Fusible cartouche 32 A (boîte de 10)', 30, NULL, NULL, 6000, 'PRO013'),
(24, 1, 4, 'Câble TH 6 mm² (rouleau de 100 m)', 2, NULL, NULL, 55000, 'CAB004'),
(24, 1, 5, 'Panneau de brassage 24 ports', 4, NULL, NULL, 28000, 'TEL004'),
(24, 2, 1, 'Projecteur LED extérieur 50 W', 12, NULL, NULL, 12900, 'ECL006'),
(24, 2, 2, 'Projecteur LED extérieur 100 W', 15, NULL, NULL, 22500, 'ECL005'),
(24, 3, 1, 'Technicien de maintenance industrielle (prix journalier)', 1, 8, 1, 23300, 'MO005'),
(24, 3, 2, 'Ingénieur d''études électricité (prix journalier)', 1, 6, 1, 50000, 'MO006'),
(24, 3, 3, 'Maçon pour saignées et scellements (prix journalier)', 1, 3, 1, 10600, 'MO007');
DO $$ BEGIN PERFORM emettre_document(24, '2026-11-27'); END $$;

-- Devis n°27 (brouillon) – 2026-11-30
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(27, 'devis', '2026-11-30', 'brouillon', NULL, NULL, FALSE, NULL, 2, 'TVA19', 'CLI003', 4, NULL);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (27, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(27, 1, 'I – Bâtiment principal'),
(27, 2, 'II – Éclairage extérieur'),
(27, 3, 'III – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(27, 1, 1, 'Collier de serrage nylon (sachet de 100)', 8, NULL, NULL, 1800, 'CAB012'),
(27, 1, 2, 'Disjoncteur DPN 20 A', 2, NULL, NULL, 4800, 'PRO002'),
(27, 1, 3, 'Interrupteur simple allumage', 24, NULL, NULL, 1500, 'APP001'),
(27, 2, 1, 'Applique murale extérieure LED', 24, NULL, NULL, 12500, 'ECL010'),
(27, 2, 2, 'Lampe de secours autonome 1 h', 3, NULL, NULL, 13500, 'ECL012'),
(27, 2, 3, 'Spot LED encastré 7 W', 20, NULL, NULL, 3500, 'ECL002'),
(27, 2, 4, 'Ampoule LED E27 12 W', 6, NULL, NULL, 1500, 'ECL008'),
(27, 3, 1, 'Manœuvre (prix journalier)', 1, 10, 2, 6000, 'MO008');

-- Devis n°25 (envoye) – 2026-12-01
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(25, 'devis', '2026-12-01', 'brouillon', NULL, NULL, TRUE, 'Exonération : organisme à but non lucratif (fictif)', 2, 'TVA19', 'CLI018', 26, 27);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (25, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(25, 1, 'Prestation de maintenance');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(25, 1, 1, 'Chef de chantier électricité (prix journalier)', 1, 7, 3, 23700, 'MO003'),
(25, 1, 2, 'Technicien de maintenance industrielle (prix journalier)', 1, 6, 3, 22000, 'MO005'),
(25, 1, 3, 'Aide-électricien (prix journalier)', 1, 10, 1, 10000, 'MO002'),
(25, 1, 4, 'Panneau de brassage 24 ports', 20, NULL, NULL, 28000, 'TEL004'),
(25, 1, 5, 'Boîte d''encastrement Ø67', 3, NULL, NULL, 300, 'APP012');
DO $$ BEGIN PERFORM emettre_document(25, '2026-12-01'); END $$;

-- Devis n°26 (envoye) – 2026-12-02
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(26, 'devis', '2026-12-01', 'brouillon', NULL, NULL, FALSE, NULL, 2, 'TVA19', 'CLI023', 34, NULL);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (26, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(26, 1, 'I – Bâtiment principal'),
(26, 2, 'II – Éclairage extérieur'),
(26, 3, 'III – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(26, 1, 1, 'Disjoncteur DPN 32 A', 24, NULL, NULL, 5200, 'PRO003'),
(26, 1, 2, 'Enregistreur vidéo 8 voies', 12, NULL, NULL, 85000, 'TEL011'),
(26, 1, 3, 'Switch 8 ports gigabit', 3, NULL, NULL, 35000, 'TEL006'),
(26, 2, 1, 'Spot LED encastré 7 W', 3, NULL, NULL, 3500, 'ECL002'),
(26, 2, 2, 'Applique murale extérieure LED', 10, NULL, NULL, 12000, 'ECL010'),
(26, 2, 3, 'Ampoule LED GU10 5 W', 12, NULL, NULL, 1100, 'ECL009'),
(26, 2, 4, 'Lampe de secours autonome 1 h', 6, NULL, NULL, 13500, 'ECL012'),
(26, 3, 1, 'Maçon pour saignées et scellements (prix journalier)', 1, 3, 5, 10000, 'MO007'),
(26, 3, 2, 'Électricien qualifié (prix journalier)', 1, 5, 4, 12500, 'MO001');
DO $$ BEGIN PERFORM emettre_document(26, '2026-12-02'); END $$;

-- Devis n°28 (brouillon) – 2026-12-02
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(28, 'devis', '2026-12-02', 'brouillon', NULL, NULL, FALSE, NULL, 2, 'TVA19', 'CLI008', 11, 12);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (28, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(28, 1, 'I – Fournitures'),
(28, 2, 'II – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(28, 1, 1, 'Poussoir lumineux', 8, NULL, NULL, 1800, 'APP004'),
(28, 1, 2, 'Gaine ICTA Ø20', 200, NULL, NULL, 300, 'CAB008'),
(28, 1, 3, 'Gaine ICTA Ø25', 80, NULL, NULL, 500, 'CAB009'),
(28, 1, 4, 'Chemin de câbles galvanisé 100 mm', 50, NULL, NULL, 4300, 'CAB011'),
(28, 2, 1, 'Technicien de mise en service et essais (prix journalier)', 1, 10, 1, 30000, 'MO009'),
(28, 2, 2, 'Manœuvre (prix journalier)', 1, 3, 3, 6000, 'MO008'),
(28, 2, 3, 'Technicien réseaux et télécoms (prix journalier)', 1, 10, 2, 20000, 'MO004');

-- Devis n°29 (brouillon) – 2026-12-03
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(29, 'devis', '2026-12-03', 'brouillon', NULL, 79500, FALSE, NULL, 2, 'TVA19', 'CLI013', 19, NULL);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (29, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(29, 1, 'I – Bâtiment principal'),
(29, 2, 'II – Éclairage extérieur'),
(29, 3, 'III – Main-d''œuvre');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(29, 1, 1, 'Prise de courant double 2P+T', 15, NULL, NULL, 2800, 'APP006'),
(29, 1, 2, 'Détecteur de présence 360°', 20, NULL, NULL, 15000, 'APP013'),
(29, 1, 3, 'Cordon de brassage RJ45 1 m', 20, NULL, NULL, 1500, 'TEL005'),
(29, 1, 4, 'Coffret de communication 13 modules', 30, NULL, NULL, 23300, 'TEL014'),
(29, 2, 1, 'Cellule crépusculaire', 12, NULL, NULL, 7100, 'ECL013'),
(29, 2, 2, 'Applique murale extérieure LED', 24, NULL, NULL, 12500, 'ECL010'),
(29, 3, 1, 'Technicien réseaux et télécoms (prix journalier)', 1, 2, 3, 21600, 'MO004');

-- Devis n°30 (brouillon) – 2026-12-04
INSERT INTO documents (id_document, type_document, date_creation, statut, taux_remise, montant_remise, exonere, motif_exoneration, id_utilisateur, code_taux, code_client, id_adresse_facturation, id_adresse_execution) VALUES
(30, 'devis', '2026-12-04', 'brouillon', NULL, NULL, FALSE, NULL, 2, 'TVA19', 'CLI018', 26, 27);
INSERT INTO devis (id_document, duree_validite_jours) VALUES (30, 30);
INSERT INTO sections (id_document, num_section, titre_section) VALUES
(30, 1, 'Prestation de maintenance');
INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne, quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article) VALUES
(30, 1, 1, 'Électricien qualifié (prix journalier)', 1, 1, 2, 12700, 'MO001'),
(30, 1, 2, 'Technicien de mise en service et essais (prix journalier)', 1, 6, 5, 30000, 'MO009'),
(30, 1, 3, 'Spot LED encastré 7 W', 24, NULL, NULL, 3500, 'ECL002'),
(30, 1, 4, 'Potence d''éclairage public 6 m', 20, NULL, NULL, 120000, 'ECL014');

-- Remise à niveau des séquences après les insertions à identifiants explicites
SELECT setval(pg_get_serial_sequence('utilisateurs', 'id_utilisateur'), (SELECT MAX(id_utilisateur) FROM utilisateurs));
SELECT setval(pg_get_serial_sequence('adresses', 'id_adresse'), (SELECT MAX(id_adresse) FROM adresses));
SELECT setval(pg_get_serial_sequence('documents', 'id_document'), (SELECT MAX(id_document) FROM documents));

COMMIT;

-- Contrôle : effectifs attendus
SELECT 'utilisateurs' AS table_, COUNT(*) AS nb FROM utilisateurs
UNION ALL SELECT 'clients', COUNT(*) FROM clients
UNION ALL SELECT 'familles', COUNT(*) FROM familles
UNION ALL SELECT 'articles', COUNT(*) FROM articles
UNION ALL SELECT 'devis', COUNT(*) FROM devis
UNION ALL SELECT 'factures', COUNT(*) FROM factures
UNION ALL SELECT 'avoirs', COUNT(*) FROM avoirs
UNION ALL SELECT 'reglements', COUNT(*) FROM reglements;

