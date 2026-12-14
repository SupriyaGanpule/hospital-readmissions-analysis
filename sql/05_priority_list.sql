-- =====================================================================
-- 05_priority_list.sql
-- Skills: multi-step CTEs, RANK() and PARTITION BY, combining metrics
--         into a decision-ready list
--
-- The question a decision maker asks: "Where should we act first?"
-- =====================================================================


-- name: priority_hospitals
-- Top 25 hospitals by excess readmissions, with the number of conditions
-- they are worse on and their star rating. These are where a readmission
-- reduction program would prevent the most return visits.
WITH per_hospital AS (
    SELECT facility_id,
           MAX(facility_name)                         AS facility_name,
           MAX(state)                                 AS state,
           COUNT(err)                                 AS conditions_measured,
           SUM(err > 1)                               AS conditions_worse,
           SUM(CASE WHEN err > 1
                    THEN discharges * (predicted_rate - expected_rate) / 100.0
               END)                                   AS excess_readmissions
    FROM readmissions
    WHERE err IS NOT NULL
    GROUP BY facility_id
)
SELECT RANK() OVER (ORDER BY p.excess_readmissions DESC) AS priority,
       p.facility_name,
       p.state,
       h.ownership_group,
       h.overall_rating                          AS stars,
       p.conditions_worse || ' of ' || p.conditions_measured AS conditions_worse,
       ROUND(p.excess_readmissions)              AS excess_readmissions
FROM per_hospital AS p
LEFT JOIN hospitals AS h ON h.facility_id = p.facility_id
WHERE p.excess_readmissions IS NOT NULL
ORDER BY priority
LIMIT 25;


-- name: worst_hospital_per_condition
-- For each condition, the 3 hospitals with the most excess readmissions.
-- PARTITION BY restarts the ranking for every condition.
WITH scored AS (
    SELECT c.condition_name,
           r.facility_name,
           r.state,
           r.err,
           r.discharges * (r.predicted_rate - r.expected_rate) / 100.0 AS excess,
           RANK() OVER (PARTITION BY r.condition_code
                        ORDER BY r.discharges * (r.predicted_rate - r.expected_rate) DESC) AS rnk
    FROM readmissions AS r
    JOIN conditions   AS c ON c.condition_code = r.condition_code
    WHERE r.err > 1 AND r.discharges IS NOT NULL
)
SELECT condition_name, rnk AS rank_in_condition, facility_name, state,
       ROUND(err, 3) AS err, ROUND(excess) AS excess_readmissions
FROM scored
WHERE rnk <= 3
ORDER BY condition_name, rnk;


-- name: high_rated_but_struggling
-- 4- and 5-star hospitals that are still worse on 4+ conditions.
-- Their star rating hides a readmission problem worth a closer look.
WITH per_hospital AS (
    SELECT facility_id,
           COUNT(err)   AS conditions_measured,
           SUM(err > 1) AS conditions_worse,
           ROUND(AVG(err), 3) AS avg_err
    FROM readmissions
    WHERE err IS NOT NULL
    GROUP BY facility_id
)
SELECT h.facility_name, h.city, h.state, h.overall_rating AS stars,
       p.conditions_worse || ' of ' || p.conditions_measured AS conditions_worse,
       p.avg_err
FROM per_hospital AS p
JOIN hospitals    AS h ON h.facility_id = p.facility_id
WHERE h.overall_rating >= 4
  AND p.conditions_worse >= 4
ORDER BY p.conditions_worse DESC, p.avg_err DESC;


-- name: role_models
-- Large hospitals that beat expectations on every condition measured
-- (at least 4). Good candidates to learn from.
WITH per_hospital AS (
    SELECT facility_id,
           MAX(facility_name) AS facility_name,
           MAX(state)         AS state,
           COUNT(err)         AS conditions_measured,
           SUM(err > 1)       AS conditions_worse,
           SUM(discharges)    AS total_discharges,
           ROUND(AVG(err), 3) AS avg_err
    FROM readmissions
    WHERE err IS NOT NULL
    GROUP BY facility_id
)
SELECT facility_name, state, conditions_measured, total_discharges, avg_err
FROM per_hospital
WHERE conditions_worse = 0
  AND conditions_measured >= 4
ORDER BY total_discharges DESC
LIMIT 15;
