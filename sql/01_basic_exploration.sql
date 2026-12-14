-- =====================================================================
-- 01_basic_exploration.sql
-- Skills: SELECT, WHERE, ORDER BY, LIMIT, COUNT, AVG, GROUP BY
--
-- Each query starts with a "-- name:" line. The notebook uses that name
-- to run the query. You can also paste any query into a SQLite tool
-- (e.g. DB Browser for SQLite) opened on Data/hrrp.db.
-- =====================================================================


-- name: preview_rows
-- What does one row look like? (Always look at the raw data first.)
SELECT *
FROM readmissions
LIMIT 10;


-- name: table_sizes
-- How big is each table?
SELECT 'hospitals' AS table_name, COUNT(*) AS row_count FROM hospitals
UNION ALL
SELECT 'readmissions', COUNT(*) FROM readmissions
UNION ALL
SELECT 'conditions', COUNT(*) FROM conditions;


-- name: reporting_period
-- Which time period does the data cover? (Every row should be the same.)
SELECT start_date, end_date, COUNT(*) AS row_count
FROM readmissions
GROUP BY start_date, end_date;


-- name: hospitals_per_state
-- Which states have the most hospitals in the program?
SELECT state,
       COUNT(DISTINCT facility_id) AS hospitals
FROM readmissions
GROUP BY state
ORDER BY hospitals DESC
LIMIT 10;


-- name: condition_summary
-- The average Excess Readmission Ratio (ERR) for each condition.
-- ERR = hospital's predicted readmissions / expected for an average hospital
-- with the same kind of patients. 1.00 = as expected, above 1 = worse.
SELECT c.condition_name,
       COUNT(r.err)                  AS hospitals_with_ratio,
       ROUND(AVG(r.err), 3)          AS avg_err,
       ROUND(MIN(r.err), 3)          AS best_err,
       ROUND(MAX(r.err), 3)          AS worst_err,
       ROUND(AVG(r.predicted_rate), 1) AS avg_readmission_rate_pct
FROM readmissions AS r
JOIN conditions   AS c ON c.condition_code = r.condition_code
WHERE r.err IS NOT NULL
GROUP BY c.condition_name
ORDER BY avg_readmission_rate_pct DESC;


-- name: worst_single_results
-- The 10 worst individual results (one hospital, one condition).
SELECT r.facility_name, r.state, c.condition_name,
       r.err, r.discharges, r.readmissions
FROM readmissions AS r
JOIN conditions   AS c ON c.condition_code = r.condition_code
WHERE r.err IS NOT NULL
ORDER BY r.err DESC
LIMIT 10;


-- name: hospitals_by_type
-- What kinds of hospitals are in the general information file?
SELECT hospital_type, COUNT(*) AS hospitals
FROM hospitals
GROUP BY hospital_type
ORDER BY hospitals DESC;
