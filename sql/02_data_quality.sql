-- =====================================================================
-- 02_data_quality.sql
-- Skills: NULL handling, CASE WHEN, LEFT JOIN to find unmatched rows
--
-- Before trusting any insight, check what is missing and why.
-- =====================================================================


-- name: missing_ratio_by_footnote
-- Rows without a ratio, explained by their CMS footnote code.
--   1  = too few cases to report a ratio
--   5  = results not available for this period
--   7  = no cases met the criteria
--   29 = ratio IS reported, but based on partial data (we keep these)
SELECT COALESCE(CAST(footnote AS TEXT), 'none') AS footnote,
       COUNT(*)                                AS row_count,
       SUM(err IS NOT NULL)                    AS rows_with_ratio,
       SUM(err IS NULL)                        AS rows_without_ratio
FROM readmissions
GROUP BY footnote
ORDER BY row_count DESC;


-- name: usable_rows_by_condition
-- How many hospitals have a usable ratio for each condition?
-- Surgical conditions (CABG, hip/knee) are only done at some hospitals.
SELECT c.condition_name,
       COUNT(*)                                             AS hospitals_listed,
       SUM(r.err IS NOT NULL)                               AS with_ratio,
       ROUND(100.0 * SUM(r.err IS NOT NULL) / COUNT(*), 1)  AS pct_usable
FROM readmissions AS r
JOIN conditions   AS c ON c.condition_code = r.condition_code
GROUP BY c.condition_name
ORDER BY pct_usable DESC;


-- name: hidden_counts
-- When readmissions are fewer than 11, CMS hides the counts for privacy
-- ("Too Few to Report"). The ratio is still published.
SELECT CASE WHEN readmissions_too_few = 1 THEN 'Hidden (too few)'
            ELSE 'Published' END       AS readmission_count,
       COUNT(*)                        AS rows_with_ratio,
       SUM(discharges IS NULL)         AS discharges_missing
FROM readmissions
WHERE err IS NOT NULL
GROUP BY readmission_count;


-- name: unmatched_hospitals
-- Hospitals in the readmissions file that have no match in the
-- hospital information file. LEFT JOIN keeps every readmissions row;
-- where there is no match, the hospitals columns are NULL.
SELECT DISTINCT r.facility_id, r.facility_name, r.state
FROM readmissions AS r
LEFT JOIN hospitals AS h ON h.facility_id = r.facility_id
WHERE h.facility_id IS NULL
ORDER BY r.state;


-- name: match_rate
-- What share of program hospitals can we join to hospital information?
SELECT COUNT(DISTINCT r.facility_id)                          AS program_hospitals,
       COUNT(DISTINCT h.facility_id)                          AS matched,
       ROUND(100.0 * COUNT(DISTINCT h.facility_id)
                   / COUNT(DISTINCT r.facility_id), 1)        AS pct_matched
FROM readmissions AS r
LEFT JOIN hospitals AS h ON h.facility_id = r.facility_id;
