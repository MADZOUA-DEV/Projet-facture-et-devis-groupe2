-- ============================================================================
-- 02_contraintes_triggers.sql : règles métier contrôlées par la base
-- À exécuter après 01_schema.sql (et avant d'insérer des données) :
--   psql -U bd_proprietaire -h localhost -d factures_devis -f sql/02_contraintes_triggers.sql
-- Les déclencheurs de ce script s'appuient sur les vues du script 03 : ils ne
-- servent qu'à l'exécution (règlements), jamais à la création.
-- Rejouable : les fonctions sont remplacées, les déclencheurs recréés.
-- ============================================================================
\encoding UTF8

-- ----------------------------------------------------------------------------
-- RG-15 / EBD-06 : une facture émise est immuable
-- (a) table documents : pas de suppression ; seul le statut peut évoluer
--     (paiements, annulation par avoir), jamais le contenu.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_facture_emise_immuable() RETURNS trigger AS $$
BEGIN
    IF OLD.type_document = 'facture' AND OLD.statut <> 'brouillon' THEN
        IF TG_OP = 'DELETE' THEN
            RAISE EXCEPTION 'Facture % : une facture émise ne peut pas être supprimée (RG-15) ; utilisez un avoir',
                OLD.numero;
        END IF;
        IF OLD.statut = 'annulee_par_avoir'
           OR (NEW.numero, NEW.type_document, NEW.date_creation, NEW.date_emission,
               NEW.taux_remise, NEW.montant_remise, NEW.exonere, NEW.motif_exoneration,
               NEW.id_utilisateur, NEW.code_taux, NEW.code_client,
               NEW.id_adresse_facturation, NEW.id_adresse_execution)
              IS DISTINCT FROM
              (OLD.numero, OLD.type_document, OLD.date_creation, OLD.date_emission,
               OLD.taux_remise, OLD.montant_remise, OLD.exonere, OLD.motif_exoneration,
               OLD.id_utilisateur, OLD.code_taux, OLD.code_client,
               OLD.id_adresse_facturation, OLD.id_adresse_execution)
           OR NEW.statut NOT IN (OLD.statut, 'partiellement_payee', 'payee', 'annulee_par_avoir')
        THEN
            RAISE EXCEPTION 'Facture % : une facture émise est immuable (RG-15) ; utilisez un avoir',
                OLD.numero;
        END IF;
    END IF;
    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_facture_emise_immuable ON documents;
CREATE TRIGGER trg_facture_emise_immuable
    BEFORE UPDATE OR DELETE ON documents
    FOR EACH ROW EXECUTE FUNCTION fn_facture_emise_immuable();

-- (b) tables sections et lignes : ni ajout, ni modification, ni suppression
CREATE OR REPLACE FUNCTION fn_interdit_modif_facture_emise() RETURNS trigger AS $$
DECLARE
    v_id     INTEGER;
    v_type   VARCHAR;
    v_statut VARCHAR;
BEGIN
    IF TG_OP = 'DELETE' THEN
        v_id := OLD.id_document;
    ELSE
        v_id := NEW.id_document;
    END IF;

    SELECT type_document, statut INTO v_type, v_statut
      FROM documents WHERE id_document = v_id;

    IF v_type = 'facture' AND v_statut <> 'brouillon' THEN
        RAISE EXCEPTION 'Facture % émise : ses sections et ses lignes ne peuvent plus être modifiées (RG-15)', v_id;
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_sections_facture_emise ON sections;
CREATE TRIGGER trg_sections_facture_emise
    BEFORE INSERT OR UPDATE OR DELETE ON sections
    FOR EACH ROW EXECUTE FUNCTION fn_interdit_modif_facture_emise();

DROP TRIGGER IF EXISTS trg_lignes_facture_emise ON lignes;
CREATE TRIGGER trg_lignes_facture_emise
    BEFORE INSERT OR UPDATE OR DELETE ON lignes
    FOR EACH ROW EXECUTE FUNCTION fn_interdit_modif_facture_emise();

-- ----------------------------------------------------------------------------
-- RG-18 : un règlement concerne une facture émise, et la somme des règlements
-- ne dépasse jamais le montant TTC. La ligne de la facture est verrouillée pour
-- que deux règlements simultanés ne puissent pas dépasser le total.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_controle_reglement() RETURNS trigger AS $$
DECLARE
    v_type   VARCHAR;
    v_statut VARCHAR;
    v_ttc    NUMERIC;
    v_deja   NUMERIC;
BEGIN
    SELECT d.type_document, d.statut INTO v_type, v_statut
      FROM documents d WHERE d.id_document = NEW.id_facture FOR UPDATE;

    IF NOT FOUND OR v_type <> 'facture' THEN
        RAISE EXCEPTION 'Un règlement doit concerner une facture';
    END IF;
    IF TG_OP = 'INSERT' AND v_statut NOT IN ('emise', 'partiellement_payee') THEN
        RAISE EXCEPTION 'Règlement impossible : la facture est « % »', v_statut;
    END IF;

    SELECT total_ttc INTO v_ttc FROM v_totaux_document WHERE id_document = NEW.id_facture;

    SELECT COALESCE(SUM(montant), 0) INTO v_deja
      FROM reglements
     WHERE id_facture = NEW.id_facture
       AND (TG_OP = 'INSERT' OR num_reglement <> NEW.num_reglement);

    IF v_deja + NEW.montant > v_ttc THEN
        RAISE EXCEPTION 'La somme des règlements (%) dépasse le total TTC de la facture (%) (RG-18)',
            v_deja + NEW.montant, v_ttc;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_reglement_controle ON reglements;
CREATE TRIGGER trg_reglement_controle
    BEFORE INSERT OR UPDATE ON reglements
    FOR EACH ROW EXECUTE FUNCTION fn_controle_reglement();

-- RG-12 : le statut de la facture suit les règlements
CREATE OR REPLACE FUNCTION fn_maj_statut_facture() RETURNS trigger AS $$
DECLARE
    v_reste NUMERIC;
BEGIN
    SELECT reste_a_payer INTO v_reste FROM v_reste_a_payer WHERE id_facture = NEW.id_facture;
    UPDATE documents
       SET statut = CASE WHEN v_reste <= 0 THEN 'payee' ELSE 'partiellement_payee' END
     WHERE id_document = NEW.id_facture;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_reglement_statut ON reglements;
CREATE TRIGGER trg_reglement_statut
    AFTER INSERT ON reglements
    FOR EACH ROW EXECUTE FUNCTION fn_maj_statut_facture();

-- ----------------------------------------------------------------------------
-- RG-12 / RG-15 : un avoir corrige une facture ÉMISE, et une facture est
-- annulée par un seul avoir (avoir total).
-- ----------------------------------------------------------------------------
ALTER TABLE avoirs DROP CONSTRAINT IF EXISTS uq_avoir_facture;
ALTER TABLE avoirs ADD CONSTRAINT uq_avoir_facture UNIQUE (id_facture);

CREATE OR REPLACE FUNCTION fn_controle_avoir() RETURNS trigger AS $$
DECLARE
    v_statut VARCHAR;
BEGIN
    SELECT statut INTO v_statut FROM documents WHERE id_document = NEW.id_facture;
    IF v_statut IS NULL OR v_statut NOT IN ('emise', 'partiellement_payee', 'payee') THEN
        RAISE EXCEPTION 'Un avoir ne peut corriger qu''une facture émise (statut actuel : « % »)', v_statut;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_avoir_controle ON avoirs;
CREATE TRIGGER trg_avoir_controle
    BEFORE INSERT ON avoirs
    FOR EACH ROW EXECUTE FUNCTION fn_controle_avoir();
