-- =============================================================================
-- Project:     Food Donation & Disaster Relief Management System (P08_FoodDonation)
-- File:        sql/04_views.sql
-- Student:     D Rupesh Kumar (ERP No.: 10436)
-- Faculty:     Mrunmay Sir
-- Engine:      PostgreSQL 18
-- Description: Operational and anonymised public reporting views (Q16, Q17)
--              and read-only role permissions.
-- =============================================================================

-- Q16 [View]
-- Create view v_open_requests: request, centre, urgency, requested kg,
-- delivered kg and remaining kg.
CREATE OR REPLACE VIEW public.v_open_requests AS
WITH req_totals AS (
    SELECT
        ri.request_id,
        COALESCE(SUM(ri.quantity_kg), 0) AS requested_kg
    FROM public.request_items ri
    GROUP BY ri.request_id
),
del_totals AS (
    SELECT
        ri.request_id,
        COALESCE(SUM(del.quantity_kg), 0) AS delivered_kg
    FROM public.deliveries del
    JOIN public.request_items ri ON ri.request_item_id = del.request_item_id
    WHERE LOWER(del.status) = 'delivered'
    GROUP BY ri.request_id
)
SELECT
    r.request_id,
    c.org_id                                                               AS centre_id,
    c.name                                                                 AS centre_name,
    r.urgency,
    r.status,
    r.needed_by,
    ROUND(COALESCE(rt.requested_kg, 0), 2)                                 AS requested_kg,
    ROUND(COALESCE(dt.delivered_kg, 0), 2)                                 AS delivered_kg,
    ROUND(GREATEST(COALESCE(rt.requested_kg, 0) - COALESCE(dt.delivered_kg, 0), 0), 2)
                                                                           AS remaining_kg
FROM public.requests r
JOIN public.organizations c ON c.org_id = r.centre_org_id
LEFT JOIN req_totals rt     ON rt.request_id = r.request_id
LEFT JOIN del_totals dt     ON dt.request_id = r.request_id
WHERE LOWER(r.status) NOT IN ('fulfilled', 'completed', 'cancelled', 'closed');


-- Q17 [View]
-- Create a public anonymised view v_public_impact (month, state, kg delivered,
-- centres served) without donor or beneficiary details and grant it to a
-- read-only role.
CREATE OR REPLACE VIEW public.v_public_impact AS
SELECT
    TO_CHAR(DATE_TRUNC('month', del.delivered_at), 'YYYY-MM') AS impact_month,
    c.state,
    ROUND(COALESCE(SUM(del.quantity_kg), 0), 2)               AS kg_delivered,
    COUNT(DISTINCT r.centre_org_id)                           AS centres_served
FROM public.deliveries del
JOIN public.request_items ri ON ri.request_item_id = del.request_item_id
JOIN public.requests r       ON r.request_id = ri.request_id
JOIN public.organizations c  ON c.org_id = r.centre_org_id
WHERE LOWER(del.status) = 'delivered'
  AND del.delivered_at IS NOT NULL
GROUP BY DATE_TRUNC('month', del.delivered_at), c.state;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'public_readonly_role') THEN
        CREATE ROLE public_readonly_role NOLOGIN;
    END IF;
END $$;

REVOKE ALL ON public.v_public_impact FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO public_readonly_role;
GRANT SELECT ON public.v_public_impact TO public_readonly_role;
