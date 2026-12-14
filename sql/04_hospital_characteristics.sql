-- =====================================================================
-- 04_hospital_characteristics.sql
-- Skills: INNER JOIN across tables, GROUP BY on joined columns, HAVING
--
-- Which kinds of hospitals do better or worse?
-- =====================================================================


-- name: by_star_rating
-- Does the CMS overall star rating line up with readmission performance?
SELECT COALESCE(CAST(h.overall_rating AS TEXT), 'Not rated') AS star_rating,
       COUNT(DISTINCT r.facility_id)    AS hospitals,
       ROUND(AVG(r.err), 3)             AS avg_err,
       ROUND(100.0 * AVG(r.err > 1), 1) AS pct_results_worse
FROM readmissions AS r
JOIN hospitals    AS h ON h.facility_id = r.facility_id
WHERE r.err IS NOT NULL
GROUP BY star_rating
ORDER BY star_rating;


-- name: by_ownership_group
-- For-profit vs non-profit vs government.
SELECT h.ownership_group,
       COUNT(DISTINCT r.facility_id)    AS hospitals,
       ROUND(AVG(r.err), 3)             AS avg_err,
       ROUND(100.0 * AVG(r.err > 1), 1) AS pct_results_worse
FROM readmissions AS r
JOIN hospitals    AS h ON h.facility_id = r.facility_id
WHERE r.err IS NOT NULL
GROUP BY h.ownership_group
ORDER BY avg_err DESC;


-- name: by_ownership_detail
-- The same, with the original 12 ownership categories.
-- HAVING drops tiny groups whose averages would be unreliable.
SELECT h.ownership,
       COUNT(DISTINCT r.facility_id)    AS hospitals,
       ROUND(AVG(r.err), 3)             AS avg_err,
       ROUND(100.0 * AVG(r.err > 1), 1) AS pct_results_worse
FROM readmissions AS r
JOIN hospitals    AS h ON h.facility_id = r.facility_id
WHERE r.err IS NOT NULL
GROUP BY h.ownership
HAVING COUNT(DISTINCT r.facility_id) >= 20
ORDER BY avg_err DESC;


-- name: by_state
-- State ranking. Only states with at least 10 hospitals, so one or two
-- hospitals cannot swing the result.
SELECT r.state,
       COUNT(DISTINCT r.facility_id)    AS hospitals,
       ROUND(AVG(r.err), 3)             AS avg_err,
       ROUND(100.0 * AVG(r.err > 1), 1) AS pct_results_worse,
       ROUND(SUM(CASE WHEN r.err > 1
                      THEN r.discharges * (r.predicted_rate - r.expected_rate) / 100.0
                 END))                  AS excess_readmissions
FROM readmissions AS r
WHERE r.err IS NOT NULL
GROUP BY r.state
HAVING COUNT(DISTINCT r.facility_id) >= 10
ORDER BY avg_err DESC;


-- name: by_emergency_services
-- Do hospitals with an emergency department differ?
SELECT CASE WHEN h.emergency_services = 1 THEN 'Has ED' ELSE 'No ED' END AS emergency_dept,
       COUNT(DISTINCT r.facility_id)    AS hospitals,
       ROUND(AVG(r.err), 3)             AS avg_err,
       ROUND(100.0 * AVG(r.err > 1), 1) AS pct_results_worse
FROM readmissions AS r
JOIN hospitals    AS h ON h.facility_id = r.facility_id
WHERE r.err IS NOT NULL
GROUP BY emergency_dept;
