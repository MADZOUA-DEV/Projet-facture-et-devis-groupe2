\set ON_ERROR_STOP on
-- Supply -v ids=... with the ten IDs of this session.
SELECT 1 / CASE WHEN count(*) = 10
    AND cardinality(string_to_array(:'ids', ',')::integer[]) = 10
    THEN 1 ELSE 0 END AS lot_valide
FROM documents d
JOIN factures f ON f.id_document = d.id_document
WHERE d.id_document = ANY(string_to_array(:'ids', ',')::integer[])
  AND d.type_document = 'facture' AND d.statut = 'brouillon'
  AND EXISTS (SELECT 1 FROM lignes l WHERE l.id_document = d.id_document);

SELECT pg_backend_pid() AS session_pid, clock_timestamp() AS debut_session;
-- Each generated statement is a separate transaction with psql autocommit.
SELECT format(
  'WITH e AS MATERIALIZED (SELECT emettre_document(%s, CURRENT_DATE) AS numero)
   SELECT pg_backend_pid() AS session_pid, %s AS id_document,
          numero, clock_timestamp() AS heure FROM e;',
  id_document, id_document)
FROM documents
WHERE id_document = ANY(string_to_array(:'ids', ',')::integer[])
  AND type_document = 'facture' AND statut = 'brouillon'
ORDER BY id_document
\gexec
SELECT pg_backend_pid() AS session_pid, clock_timestamp() AS fin_session;
