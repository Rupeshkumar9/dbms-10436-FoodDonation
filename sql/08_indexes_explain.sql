-- =============================================================================
-- Project:     Food Donation & Disaster Relief Management System (P08_FoodDonation)
-- File:        sql/08_indexes_explain.sql
-- Student:     D Rupesh Kumar (ERP No.: 10436)
-- Faculty:     Mrunmay Sir
-- Engine:      PostgreSQL 18
-- Description: All 22 foreign-key and composite query indexes plus before/after
--              EXPLAIN (ANALYZE, BUFFERS) performance tuning benchmark.
-- =============================================================================

CREATE INDEX IF NOT EXISTS idx_food_items_category         ON public.food_items (category_id);
CREATE INDEX IF NOT EXISTS idx_food_nutrients_nutrient     ON public.food_nutrients (nutrient_id);

CREATE INDEX IF NOT EXISTS idx_organizations_parent        ON public.organizations (parent_org_id);
CREATE INDEX IF NOT EXISTS idx_organizations_location      ON public.organizations (state, city);

CREATE INDEX IF NOT EXISTS idx_donors_location             ON public.donors (state, city);
CREATE INDEX IF NOT EXISTS idx_disaster_events_state       ON public.disaster_events (state, district);

CREATE INDEX IF NOT EXISTS idx_donations_donor             ON public.donations (donor_id);
CREATE INDEX IF NOT EXISTS idx_donations_status_date       ON public.donations (status, donated_at);

CREATE INDEX IF NOT EXISTS idx_donation_items_donation     ON public.donation_items (donation_id);
CREATE INDEX IF NOT EXISTS idx_donation_items_food         ON public.donation_items (food_id);
CREATE INDEX IF NOT EXISTS idx_donation_items_expiry       ON public.donation_items (expiry_at);

CREATE INDEX IF NOT EXISTS idx_requests_centre_org         ON public.requests (centre_org_id);
CREATE INDEX IF NOT EXISTS idx_requests_disaster           ON public.requests (disaster_id);
CREATE INDEX IF NOT EXISTS idx_requests_status_urgency     ON public.requests (status, urgency, needed_by);

CREATE INDEX IF NOT EXISTS idx_request_items_request       ON public.request_items (request_id);
CREATE INDEX IF NOT EXISTS idx_request_items_food          ON public.request_items (food_id);

CREATE INDEX IF NOT EXISTS idx_volunteers_org              ON public.volunteers (org_id);
CREATE INDEX IF NOT EXISTS idx_shifts_volunteer            ON public.shifts (volunteer_id, shift_start);

CREATE INDEX IF NOT EXISTS idx_deliveries_donation_item    ON public.deliveries (donation_item_id);
CREATE INDEX IF NOT EXISTS idx_deliveries_request_item     ON public.deliveries (request_item_id);
CREATE INDEX IF NOT EXISTS idx_deliveries_volunteer        ON public.deliveries (volunteer_id);
CREATE INDEX IF NOT EXISTS idx_deliveries_status           ON public.deliveries (status);

-- =============================================================================
-- PERFORMANCE TUNING DEMO: EXPLAIN (ANALYZE, BUFFERS) BEFORE & AFTER INDEX
-- =============================================================================

-- BEFORE: Drop composite index idx_donations_status_date (Sequential Scan)
DROP INDEX IF EXISTS public.idx_donations_status_date;
EXPLAIN (ANALYZE, BUFFERS)
SELECT donation_id, donor_id, donated_at
FROM public.donations
WHERE status = 'delivered'
  AND donated_at >= TIMESTAMP '2025-01-01'
  AND donated_at <  TIMESTAMP '2025-07-01';

-- AFTER: Create composite index (status, donated_at) (Bitmap Index Scan)
CREATE INDEX idx_donations_status_date ON public.donations (status, donated_at);
EXPLAIN (ANALYZE, BUFFERS)
SELECT donation_id, donor_id, donated_at
FROM public.donations
WHERE status = 'delivered'
  AND donated_at >= TIMESTAMP '2025-01-01'
  AND donated_at <  TIMESTAMP '2025-07-01';
