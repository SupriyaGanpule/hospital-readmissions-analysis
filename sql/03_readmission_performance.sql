-- =====================================================================
-- 03_readmission_performance.sql
-- Skills: CASE WHEN inside aggregates, derived metrics, CTEs (WITH),
--         window functions (ROW_NUMBER, SUM() OVER)
--
-- Key derived metric used from here on:
--   excess readmissions = discharges * (predicted_rate - expected_rate) / 100
-- = roughly how many more patients came back within 30 days than would have
--   at an average hospital treating the same kind of patients.
-- It needs the discharge count, so rows with hidden counts (small numbers)
-- are left out of the excess totals.
-- =====================================================================


-- name: share_worse_than_expected
-- What share of hospitals do worse than expected (ERR > 1) per condition?
SELECT c.condition_name,
       COUNT(*)                          AS hospitals,
       SUM(r.err > 1)                    AS worse_than_expected,
       ROUND(100.0 * AVG(r.err > 1), 1)  AS pct_worse
FROM readmissions AS r
JOIN conditions   AS c ON c.condition_code = r.condition_code
WHERE r.err IS NOT NULL
GROUP BY c.condition_name
ORDER BY pct_worse DESC;


-- name: hospitals_with_any_excess
-- How many hospitals are worse than expected on at least one condition?
-- Under the program, this is what can trigger a Medicare payment cut.
WITH per_hospital AS (
    SELECT facility_id,
           MAX(err > 1) AS any_worse
    FROM readmissions
    WHERE err IS NOT NULL
    GROUP BY facility_id
)
SELECT COUNT(*)                         AS hospitals_with_a_ratio,
       SUM(any_worse)                   AS worse_on_at_least_one,
       ROUND(100.0 * AVG(any_worse), 1) AS pct
FROM per_hospital;


-- name: excess_by_condition
-- Where do the excess readmissions come from?
-- Only results worse than expected (ERR > 1) are counted as "excess".
WITH excess AS (
    SELECT condition_code,
           discharges * (predicted_rate - expected_rate) / 100.0 AS excess_readmissions
    FROM readmissions
    WHERE err > 1 AND discharges IS NOT NULL
)
SELECT c.condition_name,
       c.category,
       ROUND(SUM(e.excess_readmissions))  AS excess_readmissions,
       ROUND(100.0 * SUM(e.excess_readmissions)
             / SUM(SUM(e.excess_readmissions)) OVER (), 1) AS pct_of_total
FROM excess AS e
JOIN conditions AS c ON c.condition_code = e.condition_code
GROUP BY c.condition_name, c.category
ORDER BY excess_readmissions DESC;


-- name: excess_concentration
-- Are excess readmissions spread evenly, or concentrated in a few hospitals?
-- Rank hospitals by their total excess, then take a running total.
WITH per_hospital AS (
    SELECT facility_id,
           SUM(discharges * (predicted_rate - expected_rate) / 100.0) AS excess
    FROM readmissions
    WHERE err > 1 AND discharges IS NOT NULL
    GROUP BY facility_id
),
ranked AS (
    SELECT facility_id,
           excess,
           ROW_NUMBER() OVER (ORDER BY excess DESC)  AS hospital_rank,
           COUNT(*)     OVER ()                      AS total_hospitals,
           SUM(excess)  OVER (ORDER BY excess DESC)  AS running_excess,
           SUM(excess)  OVER ()                      AS total_excess
    FROM per_hospital
)
SELECT hospital_rank,
       ROUND(100.0 * hospital_rank / total_hospitals, 1) AS pct_of_hospitals,
       ROUND(100.0 * running_excess / total_excess, 1)   AS pct_of_excess
FROM ranked
ORDER BY hospital_rank;


-- name: conditions_worse_per_hospital
-- For hospitals measured on all 6 conditions: on how many are they worse?
-- If problems were random, few hospitals would be bad on 5 or 6.
WITH per_hospital AS (
    SELECT facility_id,
           COUNT(*)      AS conditions_measured,
           SUM(err > 1)  AS conditions_worse
    FROM readmissions
    WHERE err IS NOT NULL
    GROUP BY facility_id
)
SELECT conditions_worse,
       COUNT(*) AS hospitals
FROM per_hospital
WHERE conditions_measured = 6
GROUP BY conditions_worse
ORDER BY conditions_worse;


-- name: size_trap
-- A data trap: results by hospital volume for one condition.
-- The smallest group looks terrible, but only because CMS publishes
-- the counts for small hospitals when readmissions reach 11 or more,
-- i.e. mostly when their rate is high. Hidden ones look better.
SELECT CASE
         WHEN discharges IS NULL THEN '0: counts hidden'
         WHEN discharges <= 50   THEN '1: 1-50'
         WHEN discharges <= 100  THEN '2: 51-100'
         WHEN discharges <= 250  THEN '3: 101-250'
         WHEN discharges <= 500  THEN '4: 251-500'
         ELSE                         '5: 500+'
       END                               AS discharge_band,
       COUNT(*)                          AS results,
       ROUND(AVG(err), 3)                AS avg_err,
       ROUND(100.0 * AVG(err > 1), 1)    AS pct_worse
FROM readmissions
WHERE err IS NOT NULL
GROUP BY discharge_band
ORDER BY discharge_band;
