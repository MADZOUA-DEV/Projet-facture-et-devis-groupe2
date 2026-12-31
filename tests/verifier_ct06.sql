\set ON_ERROR_STOP on
-- Supply -v ids=... with all twenty IDs, separated by commas.
SELECT d.id_document, d.numero, d.statut
FROM documents d
WHERE d.id_document = ANY(string_to_array(:'ids', ',')::integer[])
ORDER BY d.numero;

WITH lot AS (
    SELECT numero, statut
    FROM documents
    WHERE id_document = ANY(string_to_array(:'ids', ',')::integer[])
      AND type_document = 'facture'
), bilan AS (
    SELECT count(*) AS factures, count(numero) AS numerotees,
           count(DISTINCT numero) AS distincts,
           count(DISTINCT split_part(numero, '-', 2)) AS annees,
           min(split_part(numero, '-', 3)::integer) AS premier,
           max(split_part(numero, '-', 3)::integer) AS dernier,
           bool_and(statut <> 'brouillon') AS toutes_emises
    FROM lot
)
SELECT *, (factures = 20 AND numerotees = 20 AND distincts = 20
           AND annees = 1 AND dernier - premier + 1 = 20
           AND toutes_emises) AS continuite_ok
FROM bilan;

SELECT type_document, annee, dernier_numero
FROM compteurs
WHERE type_document = 'facture'
ORDER BY annee;
