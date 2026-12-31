\set ON_ERROR_STOP on
-- Run only in a dedicated test database. Creates 20 new drafts.
BEGIN;
CREATE TEMP TABLE ct06_lot (
    rang integer PRIMARY KEY,
    id_document integer NOT NULL
) ON COMMIT DROP;

DO $$
DECLARE
    source_id integer;
    nouveau_id integer;
    i integer;
BEGIN
    SELECT f.id_document INTO source_id
    FROM factures f
    JOIN documents d ON d.id_document = f.id_document
    WHERE d.type_document = 'facture'
      AND EXISTS (SELECT 1 FROM lignes l WHERE l.id_document = f.id_document)
    ORDER BY f.id_document
    LIMIT 1;
    IF source_id IS NULL THEN
        RAISE EXCEPTION 'Aucune facture avec lignes disponible comme modele';
    END IF;
    FOR i IN 1..20 LOOP
        INSERT INTO documents (
            type_document, date_creation, statut, taux_remise,
            montant_remise, exonere, motif_exoneration, id_utilisateur,
            code_taux, code_client, id_adresse_facturation, id_adresse_execution
        )
        SELECT 'facture', CURRENT_DATE, 'brouillon', taux_remise,
            montant_remise, exonere, motif_exoneration, id_utilisateur,
            code_taux, code_client, id_adresse_facturation, id_adresse_execution
        FROM documents WHERE id_document = source_id
        RETURNING id_document INTO nouveau_id;
        INSERT INTO factures (id_document, date_echeance, id_devis)
        VALUES (nouveau_id, CURRENT_DATE + 30, NULL);
        INSERT INTO sections (id_document, num_section, titre_section)
        SELECT nouveau_id, num_section, titre_section
        FROM sections WHERE id_document = source_id;
        INSERT INTO lignes (id_document, num_section, num_ligne, libelle_ligne,
                            quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article)
        SELECT nouveau_id, num_section, num_ligne, libelle_ligne,
               quantite, nb_jours, nb_personnes, pu_applique_ht, ref_article
        FROM lignes WHERE id_document = source_id;
        INSERT INTO ct06_lot VALUES (i, nouveau_id);
    END LOOP;
END $$;

SELECT CASE WHEN rang <= 10 THEN 'A' ELSE 'B' END AS session,
       string_agg(id_document::text, ',' ORDER BY rang) AS ids
FROM ct06_lot
GROUP BY CASE WHEN rang <= 10 THEN 'A' ELSE 'B' END
ORDER BY session;
COMMIT;
