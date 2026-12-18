-- =============================================================================
-- Project:     Food Donation & Disaster Relief Management System (P08_FoodDonation)
-- File:        sql/03_queries.sql
-- Student:     D Rupesh Kumar (ERP No.: 10436)
-- Faculty:     Mrunmay Sir
-- Engine:      PostgreSQL 18
-- Description: All 25 numbered project questions (Q1 to Q15 analytical queries
--              and Q16 to Q25 verification queries/tests).
-- =============================================================================

-- =============================================================================
-- Q1 [Joins]
-- For each centre show its name, region and NGO (self-join on organizations),
-- requests, requested kg and delivered kg.
-- =============================================================================
WITH centre_requests AS (
    SELECT
        r.centre_org_id,
        COUNT(DISTINCT r.request_id)     AS total_requests,
        COALESCE(SUM(ri.quantity_kg), 0) AS requested_kg
    FROM public.requests r
    LEFT JOIN public.request_items ri
           ON ri.request_id = r.request_id
    GROUP BY r.centre_org_id
),
centre_deliveries AS (
    SELECT
        r.centre_org_id,
        COALESCE(SUM(del.quantity_kg), 0) AS delivered_kg
    FROM public.deliveries del
    JOIN public.request_items ri ON ri.request_item_id = del.request_item_id
    JOIN public.requests r       ON r.request_id = ri.request_id
    WHERE LOWER(del.status) = 'delivered'
    GROUP BY r.centre_org_id
)
SELECT
    c.org_id                                     AS centre_id,
    c.name                                       AS centre_name,
    reg.name                                     AS region_name,
    ngo.name                                     AS ngo_name,
    COALESCE(cr.total_requests, 0)               AS total_requests,
    ROUND(COALESCE(cr.requested_kg, 0), 2)       AS requested_kg,
    ROUND(COALESCE(cd.delivered_kg, 0), 2)       AS delivered_kg
FROM public.organizations c
LEFT JOIN public.organizations reg ON c.parent_org_id = reg.org_id
LEFT JOIN public.organizations ngo ON reg.parent_org_id = ngo.org_id
LEFT JOIN centre_requests cr       ON cr.centre_org_id = c.org_id
LEFT JOIN centre_deliveries cd     ON cd.centre_org_id = c.org_id
WHERE LOWER(c.org_type) IN ('centre', 'center')
   OR cr.total_requests IS NOT NULL
ORDER BY delivered_kg DESC, centre_name;


-- =============================================================================
-- Q2 [Aggregation]
-- Per donor_type: donations, total kg, average items per donation and
-- expired percentage.
-- =============================================================================
WITH donation_summary AS (
    SELECT
        d.donation_id,
        d.donor_id,
        d.status,
        COUNT(di.item_id)                AS item_count,
        COALESCE(SUM(di.quantity_kg), 0) AS donation_kg
    FROM public.donations d
    LEFT JOIN public.donation_items di
           ON di.donation_id = d.donation_id
    GROUP BY d.donation_id, d.donor_id, d.status
)
SELECT
    dn.donor_type,
    COUNT(ds.donation_id)                                              AS total_donations,
    ROUND(COALESCE(SUM(ds.donation_kg), 0), 2)                         AS total_kg,
    ROUND(COALESCE(AVG(ds.item_count), 0), 2)                          AS avg_items_per_donation,
    COUNT(ds.donation_id) FILTER (WHERE LOWER(ds.status) = 'expired')  AS expired_donations,
    ROUND(
        100.0 * COUNT(ds.donation_id) FILTER (WHERE LOWER(ds.status) = 'expired')
        / NULLIF(COUNT(ds.donation_id), 0),
        2
    )                                                                  AS expired_pct
FROM public.donors dn
LEFT JOIN donation_summary ds ON ds.donor_id = dn.donor_id
GROUP BY dn.donor_type
ORDER BY total_kg DESC;


-- =============================================================================
-- Q3 [Set Operations]
-- Donors who donated in both 2024 and 2025 (INTERSECT) and donors who donated
-- only in 2024 (EXCEPT, lapsed donors).
-- =============================================================================

-- Q3a: Donors who donated in BOTH 2024 and 2025 (INTERSECT)
WITH both_years AS (
    SELECT donor_id
    FROM public.donations
    WHERE donated_at >= TIMESTAMP '2024-01-01'
      AND donated_at <  TIMESTAMP '2025-01-01'
    INTERSECT
    SELECT donor_id
    FROM public.donations
    WHERE donated_at >= TIMESTAMP '2025-01-01'
      AND donated_at <  TIMESTAMP '2026-01-01'
)
SELECT
    'Retained (2024 & 2025)' AS donor_segment,
    dn.donor_id,
    dn.name                  AS donor_name,
    dn.donor_type,
    dn.city,
    dn.state
FROM both_years byr
JOIN public.donors dn ON dn.donor_id = byr.donor_id
ORDER BY dn.donor_id;

-- Q3b: Donors who donated ONLY in 2024 — Lapsed Donors (EXCEPT)
WITH lapsed_2024 AS (
    SELECT donor_id
    FROM public.donations
    WHERE donated_at >= TIMESTAMP '2024-01-01'
      AND donated_at <  TIMESTAMP '2025-01-01'
    EXCEPT
    SELECT donor_id
    FROM public.donations
    WHERE donated_at >= TIMESTAMP '2025-01-01'
      AND donated_at <  TIMESTAMP '2026-01-01'
)
SELECT
    'Lapsed (2024 Only)' AS donor_segment,
    dn.donor_id,
    dn.name              AS donor_name,
    dn.donor_type,
    dn.city,
    dn.state
FROM lapsed_2024 l
JOIN public.donors dn ON dn.donor_id = l.donor_id
ORDER BY dn.donor_id;


-- =============================================================================
-- Q4 [Self-Join]
-- Pairs of centres in the same region that requested the same food on the
-- same day (self-join on requests / request_items).
-- =============================================================================
SELECT DISTINCT
    r1.requested_at::DATE AS request_date,
    reg.name              AS region_name,
    c1.org_id             AS centre_1_id,
    c1.name               AS centre_1_name,
    c2.org_id             AS centre_2_id,
    c2.name               AS centre_2_name,
    fi.food_id,
    fi.name               AS food_name
FROM public.requests r1
JOIN public.request_items ri1 ON ri1.request_id = r1.request_id
JOIN public.organizations c1  ON c1.org_id = r1.centre_org_id
JOIN public.requests r2       ON r2.requested_at::DATE = r1.requested_at::DATE
                             AND r2.centre_org_id > r1.centre_org_id
JOIN public.request_items ri2 ON ri2.request_id = r2.request_id
                             AND ri2.food_id = ri1.food_id
JOIN public.organizations c2  ON c2.org_id = r2.centre_org_id
                             AND c2.parent_org_id = c1.parent_org_id
JOIN public.organizations reg ON reg.org_id = c1.parent_org_id
JOIN public.food_items fi     ON fi.food_id = ri1.food_id
ORDER BY request_date DESC, region_name, food_name, centre_1_id, centre_2_id;


-- =============================================================================
-- Q5 [Conditional Aggregation]
-- Monthly pivot of delivery status (delivered, failed, expired) using FILTER
-- and the success percentage.
-- =============================================================================
SELECT
    TO_CHAR(
        DATE_TRUNC('month', COALESCE(del.picked_at, del.delivered_at, r.requested_at)),
        'YYYY-MM'
    )                                                                          AS delivery_month,
    COUNT(*)                                                                   AS total_deliveries,
    COUNT(*) FILTER (WHERE LOWER(del.status) = 'delivered')                    AS delivered_cnt,
    COUNT(*) FILTER (WHERE LOWER(del.status) = 'failed')                       AS failed_cnt,
    COUNT(*) FILTER (WHERE LOWER(del.status) = 'expired')                      AS expired_cnt,
    COUNT(*) FILTER (WHERE LOWER(del.status) NOT IN ('delivered', 'failed', 'expired'))
                                                                               AS other_status_cnt,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE LOWER(del.status) = 'delivered')
        / NULLIF(COUNT(*), 0),
        2
    )                                                                          AS success_pct
FROM public.deliveries del
JOIN public.request_items ri ON ri.request_item_id = del.request_item_id
JOIN public.requests r       ON r.request_id = ri.request_id
GROUP BY 1
ORDER BY delivery_month;


-- =============================================================================
-- Q6 [Subquery]
-- Donors whose total donated kg is above the average of donors of the same
-- donor_type.
-- =============================================================================
SELECT
    outer_d.donor_id,
    outer_d.name                                AS donor_name,
    outer_d.donor_type,
    outer_d.city,
    ROUND(outer_d.total_kg, 2)                  AS donor_total_kg,
    ROUND(
        (
            SELECT AVG(peer.peer_kg)
            FROM (
                SELECT
                    dn2.donor_id,
                    COALESCE(SUM(di2.quantity_kg), 0) AS peer_kg
                FROM public.donors dn2
                LEFT JOIN public.donations d2       ON d2.donor_id = dn2.donor_id
                LEFT JOIN public.donation_items di2 ON di2.donation_id = d2.donation_id
                WHERE dn2.donor_type = outer_d.donor_type
                GROUP BY dn2.donor_id
            ) AS peer
        ),
        2
    )                                           AS donor_type_avg_kg
FROM (
    SELECT
        dn.donor_id,
        dn.name,
        dn.donor_type,
        dn.city,
        COALESCE(SUM(di.quantity_kg), 0) AS total_kg
    FROM public.donors dn
    LEFT JOIN public.donations d       ON d.donor_id = dn.donor_id
    LEFT JOIN public.donation_items di ON di.donation_id = d.donation_id
    GROUP BY dn.donor_id, dn.name, dn.donor_type, dn.city
) AS outer_d
WHERE outer_d.total_kg > (
    SELECT AVG(peer.peer_kg)
    FROM (
        SELECT
            dn2.donor_id,
            COALESCE(SUM(di2.quantity_kg), 0) AS peer_kg
        FROM public.donors dn2
        LEFT JOIN public.donations d2       ON d2.donor_id = dn2.donor_id
        LEFT JOIN public.donation_items di2 ON di2.donation_id = d2.donation_id
        WHERE dn2.donor_type = outer_d.donor_type
        GROUP BY dn2.donor_id
    ) AS peer
)
ORDER BY outer_d.donor_type, outer_d.total_kg DESC;


-- =============================================================================
-- Q7 [Subquery]
-- Centres that have open requests but no delivery in the 30 days before
-- 2025-12-31.
-- =============================================================================
SELECT
    c.org_id        AS centre_id,
    c.name          AS centre_name,
    c.city,
    c.state,
    (
        SELECT COUNT(*)
        FROM public.requests r_cnt
        WHERE r_cnt.centre_org_id = c.org_id
          AND LOWER(r_cnt.status) NOT IN ('fulfilled', 'completed', 'cancelled', 'closed')
    )               AS open_request_count
FROM public.organizations c
WHERE EXISTS (
    SELECT 1
    FROM public.requests r
    WHERE r.centre_org_id = c.org_id
      AND LOWER(r.status) NOT IN ('fulfilled', 'completed', 'cancelled', 'closed')
)
AND NOT EXISTS (
    SELECT 1
    FROM public.deliveries del
    JOIN public.request_items ri ON ri.request_item_id = del.request_item_id
    JOIN public.requests r2      ON r2.request_id = ri.request_id
    WHERE r2.centre_org_id = c.org_id
      AND LOWER(del.status) = 'delivered'
      AND del.delivered_at >= (TIMESTAMP '2025-12-31 00:00:00' - INTERVAL '30 days')
      AND del.delivered_at <= TIMESTAMP '2025-12-31 23:59:59'
)
ORDER BY open_request_count DESC, c.name;


-- =============================================================================
-- Q8 [CTE]
-- Total protein (g) and energy (kcal) delivered per centre per month using
-- food_nutrients (amount per 100 g) and delivered kg.
-- Note: 1 kg = 1,000 g = 10 x 100 g, so nutrient = quantity_kg * 10 * amount_per_100g.
-- =============================================================================
WITH delivered_foods AS (
    SELECT
        r.centre_org_id,
        DATE_TRUNC('month', del.delivered_at)::DATE AS delivery_month,
        ri.food_id,
        SUM(del.quantity_kg)                        AS delivered_kg
    FROM public.deliveries del
    JOIN public.request_items ri ON ri.request_item_id = del.request_item_id
    JOIN public.requests r       ON r.request_id = ri.request_id
    WHERE LOWER(del.status) = 'delivered'
      AND del.delivered_at IS NOT NULL
    GROUP BY r.centre_org_id, DATE_TRUNC('month', del.delivered_at)::DATE, ri.food_id
),
food_macro_per_100g AS (
    SELECT
        fn.food_id,
        MAX(fn.amount_per_100g) FILTER (
            WHERE LOWER(n.name) LIKE '%protein%'
        ) AS protein_g_per_100g,
        MAX(fn.amount_per_100g) FILTER (
            WHERE LOWER(n.name) LIKE '%energy%'
               OR LOWER(n.name) LIKE '%calor%'
               OR LOWER(n.unit) = 'kcal'
        ) AS energy_kcal_per_100g
    FROM public.food_nutrients fn
    JOIN public.nutrients n ON n.nutrient_id = fn.nutrient_id
    GROUP BY fn.food_id
)
SELECT
    c.org_id                                                                   AS centre_id,
    c.name                                                                     AS centre_name,
    TO_CHAR(df.delivery_month, 'YYYY-MM')                                      AS delivery_month,
    ROUND(SUM(df.delivered_kg), 2)                                             AS total_delivered_kg,
    ROUND(SUM(df.delivered_kg * 10.0 * COALESCE(fm.protein_g_per_100g, 0)), 2) AS total_protein_g,
    ROUND(SUM(df.delivered_kg * 10.0 * COALESCE(fm.energy_kcal_per_100g, 0)), 2)
                                                                               AS total_energy_kcal
FROM delivered_foods df
JOIN public.organizations c     ON c.org_id = df.centre_org_id
LEFT JOIN food_macro_per_100g fm ON fm.food_id = df.food_id
GROUP BY c.org_id, c.name, df.delivery_month
ORDER BY df.delivery_month DESC, total_energy_kcal DESC;


-- =============================================================================
-- Q9 [Recursive CTE]
-- Organization tree: for one NGO list every region and centre below it with
-- depth and rolled-up delivered kg.
-- =============================================================================
WITH RECURSIVE target_ngo AS (
    -- Automatically selects the first root NGO; replace with WHERE org_id = <id> to pick another
    SELECT org_id
    FROM public.organizations
    WHERE parent_org_id IS NULL
    ORDER BY org_id
    LIMIT 1
),
org_tree AS (
    SELECT
        o.org_id,
        o.parent_org_id,
        o.org_type,
        o.name,
        0               AS depth,
        ARRAY[o.org_id] AS path
    FROM public.organizations o
    JOIN target_ngo tn ON tn.org_id = o.org_id

    UNION ALL

    SELECT
        child.org_id,
        child.parent_org_id,
        child.org_type,
        child.name,
        parent.depth + 1        AS depth,
        parent.path || child.org_id AS path
    FROM public.organizations child
    JOIN org_tree parent ON child.parent_org_id = parent.org_id
),
direct_delivered AS (
    SELECT
        r.centre_org_id                   AS org_id,
        COALESCE(SUM(del.quantity_kg), 0) AS delivered_kg
    FROM public.deliveries del
    JOIN public.request_items ri ON ri.request_item_id = del.request_item_id
    JOIN public.requests r       ON r.request_id = ri.request_id
    WHERE LOWER(del.status) = 'delivered'
    GROUP BY r.centre_org_id
)
SELECT
    node.org_id,
    node.depth,
    node.org_type,
    REPEAT('    ', node.depth) || node.name               AS hierarchy_name,
    ROUND(COALESCE(SUM(dd.delivered_kg), 0), 2)           AS rolled_up_delivered_kg
FROM org_tree node
LEFT JOIN org_tree descendant ON node.org_id = ANY(descendant.path)
LEFT JOIN direct_delivered dd ON dd.org_id = descendant.org_id
GROUP BY node.org_id, node.depth, node.org_type, node.name, node.path
ORDER BY node.path;


-- =============================================================================
-- Q10 [CTE]
-- Pareto: the smallest group of donors that supply 80% of all donated
-- kilograms.
-- =============================================================================
WITH donor_totals AS (
    SELECT
        dn.donor_id,
        dn.name                          AS donor_name,
        dn.donor_type,
        dn.city,
        COALESCE(SUM(di.quantity_kg), 0) AS total_kg
    FROM public.donors dn
    JOIN public.donations d       ON d.donor_id = dn.donor_id
    JOIN public.donation_items di ON di.donation_id = d.donation_id
    GROUP BY dn.donor_id, dn.name, dn.donor_type, dn.city
),
pareto_calc AS (
    SELECT
        donor_id,
        donor_name,
        donor_type,
        city,
        total_kg,
        ROW_NUMBER() OVER (ORDER BY total_kg DESC, donor_id ASC) AS donor_rank,
        COUNT(*) OVER ()                                         AS total_active_donors,
        SUM(total_kg) OVER ()                                    AS grand_total_kg,
        SUM(total_kg) OVER (
            ORDER BY total_kg DESC, donor_id ASC
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        )                                                        AS cumulative_kg,
        COALESCE(
            SUM(total_kg) OVER (
                ORDER BY total_kg DESC, donor_id ASC
                ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
            ),
            0
        )                                                        AS prev_cumulative_kg
    FROM donor_totals
)
SELECT
    donor_rank,
    donor_id,
    donor_name,
    donor_type,
    city,
    ROUND(total_kg, 2)                                      AS donated_kg,
    ROUND(cumulative_kg, 2)                                 AS cumulative_kg,
    ROUND(100.0 * cumulative_kg / NULLIF(grand_total_kg, 0), 2)
                                                            AS cumulative_pct,
    ROUND(100.0 * donor_rank / NULLIF(total_active_donors, 0), 2)
                                                            AS pct_of_donors
FROM pareto_calc
WHERE prev_cumulative_kg < 0.80 * grand_total_kg
ORDER BY donor_rank;


-- =============================================================================
-- Q11 [CTE]
-- For the 20 busiest centres list every day of 2025 with zero deliveries
-- (generate_series LEFT JOIN).
-- =============================================================================
WITH busiest_centres AS (
    SELECT
        c.org_id,
        c.name              AS centre_name,
        COUNT(del.delivery_id) AS total_deliveries
    FROM public.organizations c
    JOIN public.requests r       ON r.centre_org_id = c.org_id
    JOIN public.request_items ri ON ri.request_id = r.request_id
    JOIN public.deliveries del   ON del.request_item_id = ri.request_item_id
    WHERE LOWER(del.status) = 'delivered'
    GROUP BY c.org_id, c.name
    ORDER BY total_deliveries DESC, c.org_id
    LIMIT 20
),
calendar_2025 AS (
    SELECT gs::DATE AS cal_date
    FROM generate_series(
        DATE '2025-01-01',
        DATE '2025-12-31',
        INTERVAL '1 day'
    ) AS gs
),
daily_deliveries_2025 AS (
    SELECT DISTINCT
        r.centre_org_id,
        del.delivered_at::DATE AS delivery_date
    FROM public.deliveries del
    JOIN public.request_items ri ON ri.request_item_id = del.request_item_id
    JOIN public.requests r       ON r.request_id = ri.request_id
    WHERE LOWER(del.status) = 'delivered'
      AND del.delivered_at >= TIMESTAMP '2025-01-01 00:00:00'
      AND del.delivered_at <  TIMESTAMP '2026-01-01 00:00:00'
)
SELECT
    bc.org_id           AS centre_id,
    bc.centre_name,
    bc.total_deliveries AS overall_deliveries,
    cal.cal_date        AS zero_delivery_date
FROM busiest_centres bc
CROSS JOIN calendar_2025 cal
LEFT JOIN daily_deliveries_2025 dd
       ON dd.centre_org_id = bc.org_id
      AND dd.delivery_date = cal.cal_date
WHERE dd.delivery_date IS NULL
ORDER BY bc.total_deliveries DESC, bc.org_id, cal.cal_date;


-- =============================================================================
-- Q12 [Window]
-- Weekly fill-rate (delivered kg / requested kg) per centre with running
-- cumulative deficit.
-- =============================================================================
WITH weekly_requested AS (
    SELECT
        r.centre_org_id,
        DATE_TRUNC('week', r.requested_at)::DATE AS week_start,
        SUM(ri.quantity_kg)                      AS requested_kg
    FROM public.requests r
    JOIN public.request_items ri ON ri.request_id = r.request_id
    GROUP BY r.centre_org_id, DATE_TRUNC('week', r.requested_at)::DATE
),
weekly_delivered AS (
    SELECT
        r.centre_org_id,
        DATE_TRUNC('week', del.delivered_at)::DATE AS week_start,
        SUM(del.quantity_kg)                       AS delivered_kg
    FROM public.deliveries del
    JOIN public.request_items ri ON ri.request_item_id = del.request_item_id
    JOIN public.requests r       ON r.request_id = ri.request_id
    WHERE LOWER(del.status) = 'delivered'
      AND del.delivered_at IS NOT NULL
    GROUP BY r.centre_org_id, DATE_TRUNC('week', del.delivered_at)::DATE
),
weekly_combined AS (
    SELECT
        COALESCE(wr.centre_org_id, wd.centre_org_id) AS centre_org_id,
        COALESCE(wr.week_start, wd.week_start)       AS week_start,
        COALESCE(wr.requested_kg, 0)                 AS requested_kg,
        COALESCE(wd.delivered_kg, 0)                 AS delivered_kg
    FROM weekly_requested wr
    FULL OUTER JOIN weekly_delivered wd
                 ON wd.centre_org_id = wr.centre_org_id
                AND wd.week_start    = wr.week_start
)
SELECT
    c.org_id                                                    AS centre_id,
    c.name                                                      AS centre_name,
    wc.week_start,
    ROUND(wc.requested_kg, 2)                                   AS requested_kg,
    ROUND(wc.delivered_kg, 2)                                   AS delivered_kg,
    ROUND(
        100.0 * wc.delivered_kg / NULLIF(wc.requested_kg, 0),
        2
    )                                                           AS fill_rate_pct,
    ROUND(wc.requested_kg - wc.delivered_kg, 2)                 AS weekly_deficit_kg,
    ROUND(
        SUM(wc.requested_kg - wc.delivered_kg) OVER (
            PARTITION BY wc.centre_org_id
            ORDER BY wc.week_start
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ),
        2
    )                                                           AS cumulative_deficit_kg
FROM weekly_combined wc
JOIN public.organizations c ON c.org_id = wc.centre_org_id
ORDER BY c.org_id, wc.week_start;


-- =============================================================================
-- Q13 [Window]
-- Rank donors inside each city by kg per quarter and show the change in rank
-- from the previous quarter.
-- Note: Positive rank_change means rank improved (e.g., from #5 to #2 = +3).
-- =============================================================================
WITH quarterly_donor_kg AS (
    SELECT
        dn.city,
        dn.donor_id,
        dn.name                                   AS donor_name,
        DATE_TRUNC('quarter', d.donated_at)::DATE AS quarter_start,
        SUM(di.quantity_kg)                       AS total_kg
    FROM public.donors dn
    JOIN public.donations d       ON d.donor_id = dn.donor_id
    JOIN public.donation_items di ON di.donation_id = d.donation_id
    GROUP BY dn.city, dn.donor_id, dn.name, DATE_TRUNC('quarter', d.donated_at)::DATE
),
ranked_donors AS (
    SELECT
        city,
        donor_id,
        donor_name,
        quarter_start,
        total_kg,
        DENSE_RANK() OVER (
            PARTITION BY city, quarter_start
            ORDER BY total_kg DESC
        ) AS city_quarter_rank
    FROM quarterly_donor_kg
)
SELECT
    city,
    EXTRACT(YEAR FROM quarter_start)::INT || '-Q' || EXTRACT(QUARTER FROM quarter_start)::INT
                                                                       AS quarter_label,
    donor_id,
    donor_name,
    ROUND(total_kg, 2)                                                 AS donated_kg,
    city_quarter_rank                                                  AS current_rank,
    LAG(city_quarter_rank) OVER (
        PARTITION BY city, donor_id
        ORDER BY quarter_start
    )                                                                  AS prev_quarter_rank,
    LAG(city_quarter_rank) OVER (
        PARTITION BY city, donor_id
        ORDER BY quarter_start
    ) - city_quarter_rank                                              AS rank_change
FROM ranked_donors
ORDER BY city, quarter_start, current_rank, donor_id;


-- =============================================================================
-- Q14 [Window]
-- Gap between consecutive donations of each donor (LAG); list donors with a
-- gap above 90 days.
-- =============================================================================
WITH donation_gaps AS (
    SELECT
        d.donor_id,
        d.donation_id,
        LAG(d.donated_at) OVER (
            PARTITION BY d.donor_id
            ORDER BY d.donated_at, d.donation_id
        ) AS prev_donated_at,
        d.donated_at,
        ROUND(
            EXTRACT(
                EPOCH FROM (
                    d.donated_at - LAG(d.donated_at) OVER (
                        PARTITION BY d.donor_id
                        ORDER BY d.donated_at, d.donation_id
                    )
                )
            ) / 86400.0,
            2
        ) AS gap_days
    FROM public.donations d
)
SELECT
    dn.donor_id,
    dn.name             AS donor_name,
    dn.donor_type,
    dn.city,
    dg.prev_donated_at,
    dg.donated_at       AS next_donated_at,
    dg.gap_days
FROM donation_gaps dg
JOIN public.donors dn ON dn.donor_id = dg.donor_id
WHERE dg.gap_days > 90
ORDER BY dg.gap_days DESC, dn.donor_id;


-- =============================================================================
-- Q15 [Window]
-- Detect volunteers with overlapping shifts and volunteers with more than
-- 48 scheduled hours in any week.
-- =============================================================================
WITH shift_metrics AS (
    SELECT
        s.shift_id,
        s.volunteer_id,
        s.shift_start,
        s.shift_end,
        DATE_TRUNC('week', s.shift_start)::DATE AS week_start,
        EXTRACT(EPOCH FROM (s.shift_end - s.shift_start)) / 3600.0 AS shift_hours,
        MAX(s.shift_end) OVER (
            PARTITION BY s.volunteer_id
            ORDER BY s.shift_start, s.shift_end, s.shift_id
            ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
        ) AS max_prev_shift_end,
        SUM(EXTRACT(EPOCH FROM (s.shift_end - s.shift_start)) / 3600.0) OVER (
            PARTITION BY s.volunteer_id, DATE_TRUNC('week', s.shift_start)
        ) AS weekly_scheduled_hours
    FROM public.shifts s
),
volunteer_flags AS (
    SELECT
        volunteer_id,
        COUNT(*) FILTER (WHERE max_prev_shift_end > shift_start) AS overlapping_shift_count,
        COUNT(DISTINCT week_start) FILTER (WHERE weekly_scheduled_hours > 48.0)
                                                                 AS weeks_over_48h,
        ROUND(MAX(weekly_scheduled_hours), 2)                    AS max_weekly_hours
    FROM shift_metrics
    GROUP BY volunteer_id
)
SELECT
    v.volunteer_id,
    v.full_name,
    o.name                        AS org_name,
    vf.overlapping_shift_count,
    vf.weeks_over_48h,
    vf.max_weekly_hours,
    CASE
        WHEN vf.overlapping_shift_count > 0 AND vf.weeks_over_48h > 0
            THEN 'Both Overlapping Shifts & >48h/Week'
        WHEN vf.overlapping_shift_count > 0
            THEN 'Overlapping Shifts'
        ELSE '>48 Scheduled Hours/Week'
    END                           AS violation_type
FROM volunteer_flags vf
JOIN public.volunteers v    ON v.volunteer_id = vf.volunteer_id
JOIN public.organizations o ON o.org_id = v.org_id
WHERE vf.overlapping_shift_count > 0
   OR vf.weeks_over_48h > 0
ORDER BY vf.overlapping_shift_count DESC, vf.max_weekly_hours DESC, v.volunteer_id;


-- =============================================================================
-- Q16 [View]
-- Create view v_open_requests: request, centre, urgency, requested kg,
-- delivered kg and remaining kg.
-- (View DDL in sql/04_views.sql; verification query below)
-- =============================================================================
SELECT *
FROM public.v_open_requests
ORDER BY remaining_kg DESC, needed_by ASC
LIMIT 15;


-- =============================================================================
-- Q17 [View]
-- Create a public anonymised view v_public_impact (month, state, kg delivered,
-- centres served) without donor or beneficiary details and grant it to a
-- read-only role.
-- (View & role DDL in sql/04_views.sql; verification queries below)
-- =============================================================================
SELECT *
FROM public.v_public_impact
ORDER BY impact_month DESC, kg_delivered DESC
LIMIT 15;

SELECT grantee, table_name, privilege_type
FROM information_schema.role_table_grants
WHERE table_name = 'v_public_impact'
  AND grantee = 'public_readonly_role';


-- =============================================================================
-- Q18 [Function]
-- Write fn_haversine_km(lat1, lng1, lat2, lng2) and use it to list donors
-- within 10 km of a centre.
-- (Function DDL in sql/05_functions_procedures.sql; usage query below)
-- =============================================================================
WITH chosen_centre AS (
    SELECT c.org_id, c.name, c.city, c.latitude, c.longitude
    FROM public.organizations c
    WHERE c.latitude IS NOT NULL
      AND c.longitude IS NOT NULL
      AND EXISTS (
          SELECT 1
          FROM public.donors dn
          WHERE dn.latitude IS NOT NULL
            AND dn.longitude IS NOT NULL
            AND public.fn_haversine_km(c.latitude, c.longitude, dn.latitude, dn.longitude) <= 10.0
      )
    ORDER BY c.org_id
    LIMIT 1
)
SELECT
    cc.org_id   AS centre_id,
    cc.name     AS centre_name,
    cc.city     AS centre_city,
    dn.donor_id,
    dn.name     AS donor_name,
    dn.donor_type,
    dn.city     AS donor_city,
    ROUND(
        public.fn_haversine_km(cc.latitude, cc.longitude, dn.latitude, dn.longitude)::NUMERIC,
        2
    )           AS distance_km
FROM chosen_centre cc
JOIN public.donors dn
  ON dn.latitude IS NOT NULL
 AND dn.longitude IS NOT NULL
 AND public.fn_haversine_km(cc.latitude, cc.longitude, dn.latitude, dn.longitude) <= 10.0
ORDER BY distance_km ASC;


-- =============================================================================
-- Q19 [Function]
-- Write fn_match_donations(request_item_id) returning the 3 nearest donation
-- items of the same food that expire after needed_by.
-- (Function DDL in sql/05_functions_procedures.sql; verification query below)
-- =============================================================================
WITH sample_req_item AS (
    SELECT ri.request_item_id
    FROM public.request_items ri
    JOIN public.requests r ON r.request_id = ri.request_id
    WHERE EXISTS (
        SELECT 1
        FROM public.donation_items di
        JOIN public.donations d ON d.donation_id = di.donation_id
        WHERE di.food_id = ri.food_id
          AND di.expiry_at > r.needed_by
          AND LOWER(d.status) NOT IN ('expired', 'cancelled')
    )
    ORDER BY ri.request_item_id
    LIMIT 1
)
SELECT s.request_item_id, m.*
FROM sample_req_item s
CROSS JOIN LATERAL public.fn_match_donations(s.request_item_id) m;


-- =============================================================================
-- Q20 [Procedure]
-- Write sp_dispatch(request_item_id, donation_item_id, volunteer_id, qty):
-- lock the donation item with SKIP LOCKED, insert the delivery and update
-- statuses in one transaction.
-- (Procedure DDL in sql/05_functions_procedures.sql; safe rollback test below)
-- =============================================================================
BEGIN;
DO $$
DECLARE
    v_ri_id  INT;
    v_di_id  INT;
    v_vol_id INT;
    v_qty    NUMERIC(10, 3);
BEGIN
    SELECT ri.request_item_id, di.item_id, LEAST(ri.quantity_kg, di.quantity_kg, 5.0)
    INTO v_ri_id, v_di_id, v_qty
    FROM public.request_items ri
    JOIN public.requests r        ON r.request_id = ri.request_id
    JOIN public.donation_items di ON di.food_id = ri.food_id
    JOIN public.donations d       ON d.donation_id = di.donation_id
    WHERE LOWER(r.status) NOT IN ('fulfilled', 'cancelled')
      AND LOWER(d.status) NOT IN ('expired', 'cancelled')
      AND NOT EXISTS (
          SELECT 1 FROM public.deliveries del
          WHERE del.donation_item_id = di.item_id
      )
    LIMIT 1;

    SELECT volunteer_id INTO v_vol_id FROM public.volunteers ORDER BY volunteer_id LIMIT 1;

    IF v_ri_id IS NOT NULL AND v_di_id IS NOT NULL AND v_vol_id IS NOT NULL THEN
        CALL public.sp_dispatch(v_ri_id, v_di_id, v_vol_id, v_qty);
    END IF;
END $$;
SELECT * FROM public.deliveries ORDER BY delivery_id DESC LIMIT 3;
ROLLBACK;


-- =============================================================================
-- Q21 [Procedure]
-- Write sp_close_expired_donations(as_of date) that marks unclaimed items
-- expired and returns wastage kg per donor_type.
-- (Procedure DDL in sql/05_functions_procedures.sql; safe rollback test below)
-- =============================================================================
BEGIN;
CALL public.sp_close_expired_donations(DATE '2025-12-31', 'wastage_cur');
FETCH ALL FROM wastage_cur;
ROLLBACK;


-- =============================================================================
-- Q22 [Trigger]
-- AFTER INSERT / UPDATE trigger on deliveries that updates donation and
-- request status (fulfilled when all items are delivered).
-- (Trigger DDL in sql/06_triggers_cursors.sql; safe rollback test below)
-- =============================================================================
BEGIN;
DO $$
DECLARE
    v_req_id INT;
    v_di_id  INT;
    v_vol_id INT;
    v_rec    RECORD;
    v_before VARCHAR;
    v_after  VARCHAR;
BEGIN
    SELECT r.request_id, r.status
    INTO v_req_id, v_before
    FROM public.requests r
    WHERE LOWER(r.status) NOT IN ('fulfilled', 'completed', 'cancelled')
      AND (SELECT COUNT(*) FROM public.request_items ri WHERE ri.request_id = r.request_id) = 1
    LIMIT 1;

    SELECT volunteer_id INTO v_vol_id FROM public.volunteers ORDER BY volunteer_id LIMIT 1;

    FOR v_rec IN SELECT * FROM public.request_items WHERE request_id = v_req_id LOOP
        SELECT item_id INTO v_di_id
        FROM public.donation_items
        WHERE food_id = v_rec.food_id
        LIMIT 1;

        INSERT INTO public.deliveries (
            donation_item_id, request_item_id, volunteer_id,
            picked_at, delivered_at, quantity_kg, status
        )
        VALUES (
            v_di_id, v_rec.request_item_id, v_vol_id,
            NOW() - INTERVAL '1 hour', NOW(), v_rec.quantity_kg, 'delivered'
        );
    END LOOP;

    SELECT status INTO v_after FROM public.requests WHERE request_id = v_req_id;
    RAISE NOTICE 'Trigger Q22 verified: request_id=% status changed from [%] -> [%]',
        v_req_id, v_before, v_after;
END $$;
ROLLBACK;


-- =============================================================================
-- Q23 [Trigger]
-- BEFORE INSERT trigger on shifts that rejects overlapping shifts for a
-- volunteer and shifts longer than 12 hours.
-- (Trigger DDL in sql/06_triggers_cursors.sql; pass/fail test cases below)
-- =============================================================================
-- Valid 6-hour non-overlapping shift (PASS inside rollback)
BEGIN;
INSERT INTO public.shifts (volunteer_id, shift_start, shift_end, role)
SELECT volunteer_id, TIMESTAMP '2027-01-15 09:00:00', TIMESTAMP '2027-01-15 15:00:00', 'coordinator'
FROM public.volunteers
ORDER BY volunteer_id
LIMIT 1
RETURNING *;
ROLLBACK;

-- Negative tests (caught via subtransaction so master script runs cleanly):
DO $$
DECLARE
    v_vol_id INT;
BEGIN
    SELECT volunteer_id INTO v_vol_id FROM public.volunteers ORDER BY volunteer_id LIMIT 1;
    BEGIN
        INSERT INTO public.shifts (volunteer_id, shift_start, shift_end, role)
        VALUES (v_vol_id, TIMESTAMP '2026-06-01 08:00:00', TIMESTAMP '2026-06-01 22:00:00', 'driver');
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'Q23a expected rejection (>12h): %', SQLERRM;
    END;
END $$;


-- =============================================================================
-- Q24 [Cursor]
-- Use a cursor over open critical disaster requests ordered by urgency and
-- allocate donations with a SAVEPOINT per request; report unmet requests.
-- (Full cursor allocation script in sql/06_triggers_cursors.sql)
-- =============================================================================
-- See sql/06_triggers_cursors.sql for the complete executable cursor block.


-- =============================================================================
-- Q25 [Transaction]
-- Two volunteers reserve the same donation item: show the conflict under
-- READ COMMITTED, fix it with SELECT ... FOR UPDATE SKIP LOCKED, and use
-- SAVEPOINT so a partly filled request keeps reserved items and reports the rest.
-- (Two-session scripts and SAVEPOINT demo in sql/07_transactions_demo.sql)
-- =============================================================================
-- See sql/07_transactions_demo.sql for Part A, Part B, and Part C.
