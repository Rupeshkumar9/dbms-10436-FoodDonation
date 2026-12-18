-- =============================================================================
-- Project:     Food Donation & Disaster Relief Management System (P08_FoodDonation)
-- File:        project.sql (MASTER FILE)
-- Student:     D Rupesh Kumar
-- ERP No.:     10436
-- Faculty:     Mrunmay Sir
-- Engine:      PostgreSQL 18
-- Usage:       Run top-to-bottom on an empty PostgreSQL database from the repo root:
--                psql -U postgres -d ngo_db -f project.sql
--              Requires CSV files extracted into ./FoodDonationData/
--              Dataset ZIP: https://github.com/Mrunmay07/sample-data-for-project-PostgreSQL-
-- =============================================================================

-- =============================================================================
-- SECTION 1: SCHEMA (14 TABLES, KEYS, CONSTRAINTS & SEQUENCES)
-- =============================================================================
DROP TABLE IF EXISTS public.deliveries CASCADE;
DROP TABLE IF EXISTS public.shifts CASCADE;
DROP TABLE IF EXISTS public.request_items CASCADE;
DROP TABLE IF EXISTS public.donation_items CASCADE;
DROP TABLE IF EXISTS public.food_nutrients CASCADE;
DROP TABLE IF EXISTS public.volunteers CASCADE;
DROP TABLE IF EXISTS public.requests CASCADE;
DROP TABLE IF EXISTS public.donations CASCADE;
DROP TABLE IF EXISTS public.food_items CASCADE;
DROP TABLE IF EXISTS public.disaster_events CASCADE;
DROP TABLE IF EXISTS public.donors CASCADE;
DROP TABLE IF EXISTS public.organizations CASCADE;
DROP TABLE IF EXISTS public.nutrients CASCADE;
DROP TABLE IF EXISTS public.food_categories CASCADE;

-- =============================================================================
-- 1. REFERENCE TABLES
-- =============================================================================

-- 1.1 food_categories (15 rows)
CREATE TABLE public.food_categories (
    category_id              INT            PRIMARY KEY,
    name                     VARCHAR(100)   NOT NULL UNIQUE,
    typical_shelf_life_hours DECIMAL(10, 2) NOT NULL CHECK (typical_shelf_life_hours > 0)
);

-- 1.2 nutrients (6 rows)
CREATE TABLE public.nutrients (
    nutrient_id              INT            PRIMARY KEY,
    name                     VARCHAR(100)   NOT NULL UNIQUE,
    unit                     VARCHAR(30)    NOT NULL
);

-- =============================================================================
-- 2. CORE ENTITY TABLES
-- =============================================================================

-- 2.1 food_items (1,500 rows)
CREATE TABLE public.food_items (
    food_id                  INT            PRIMARY KEY,
    name                     VARCHAR(150)   NOT NULL,
    category_id              INT            NOT NULL,
    shelf_life_hours         DECIMAL(10, 2) NOT NULL CHECK (shelf_life_hours > 0),
    is_vegetarian            BOOLEAN        NOT NULL,
    CONSTRAINT fk_food_items_category
        FOREIGN KEY (category_id) REFERENCES public.food_categories (category_id)
);

-- 2.2 food_nutrients (9,000 rows) - M:N junction between food_items and nutrients
CREATE TABLE public.food_nutrients (
    food_id                  INT            NOT NULL,
    nutrient_id              INT            NOT NULL,
    amount_per_100g          DECIMAL(10, 3) NOT NULL CHECK (amount_per_100g >= 0),
    PRIMARY KEY (food_id, nutrient_id),
    CONSTRAINT fk_food_nutrients_food
        FOREIGN KEY (food_id) REFERENCES public.food_items (food_id),
    CONSTRAINT fk_food_nutrients_nutrient
        FOREIGN KEY (nutrient_id) REFERENCES public.nutrients (nutrient_id)
);

-- 2.3 organizations (1,506 rows) - Hierarchical self-reference (NGO -> region -> centre)
CREATE TABLE public.organizations (
    org_id                   INT            PRIMARY KEY,
    parent_org_id            INT            NULL,
    org_type                 VARCHAR(50)    NOT NULL,
    name                     VARCHAR(150)   NOT NULL,
    city                     VARCHAR(100)   NOT NULL,
    state                    VARCHAR(100)   NOT NULL,
    latitude                 DECIMAL(9, 6)  CHECK (latitude BETWEEN -90 AND 90),
    longitude                DECIMAL(9, 6)  CHECK (longitude BETWEEN -180 AND 180),
    CONSTRAINT fk_organizations_parent
        FOREIGN KEY (parent_org_id) REFERENCES public.organizations (org_id)
);

-- 2.4 donors (6,000 rows)
CREATE TABLE public.donors (
    donor_id                 INT            PRIMARY KEY,
    donor_type               VARCHAR(50)    NOT NULL,
    name                     VARCHAR(150)   NOT NULL,
    city                     VARCHAR(100)   NOT NULL,
    state                    VARCHAR(100)   NOT NULL,
    latitude                 DECIMAL(9, 6)  CHECK (latitude BETWEEN -90 AND 90),
    longitude                DECIMAL(9, 6)  CHECK (longitude BETWEEN -180 AND 180),
    phone                    VARCHAR(30),
    registered_on            DATE           NOT NULL
);

-- 2.5 disaster_events (1,100 rows)
CREATE TABLE public.disaster_events (
    event_id                 INT            PRIMARY KEY,
    event_type               VARCHAR(50)    NOT NULL,
    state                    VARCHAR(100)   NOT NULL,
    district                 VARCHAR(100),
    started_on               DATE           NOT NULL,
    ended_on                 DATE           NULL,
    severity                 VARCHAR(30)    NOT NULL,
    affected_people          INT            CHECK (affected_people >= 0),
    CONSTRAINT chk_disaster_dates
        CHECK (ended_on IS NULL OR ended_on >= started_on)
);

-- =============================================================================
-- 3. DONATIONS & REQUESTS TABLES
-- =============================================================================

-- 3.1 donations (40,000 rows)
CREATE TABLE public.donations (
    donation_id              INT            PRIMARY KEY,
    donor_id                 INT            NOT NULL,
    donated_at               TIMESTAMP      NOT NULL,
    pickup_required          BOOLEAN        NOT NULL,
    status                   VARCHAR(50)    NOT NULL,
    CONSTRAINT fk_donations_donor
        FOREIGN KEY (donor_id) REFERENCES public.donors (donor_id)
);

-- 3.2 donation_items (100,112 rows)
CREATE TABLE public.donation_items (
    item_id                  INT            PRIMARY KEY,
    donation_id              INT            NOT NULL,
    food_id                  INT            NOT NULL,
    quantity_kg              DECIMAL(10, 3) NOT NULL CHECK (quantity_kg > 0),
    prepared_at              TIMESTAMP      NULL,
    expiry_at                TIMESTAMP      NOT NULL,
    CONSTRAINT fk_donation_items_donation
        FOREIGN KEY (donation_id) REFERENCES public.donations (donation_id),
    CONSTRAINT fk_donation_items_food
        FOREIGN KEY (food_id) REFERENCES public.food_items (food_id),
    CONSTRAINT chk_donation_item_expiry
        CHECK (prepared_at IS NULL OR expiry_at >= prepared_at)
);

-- 3.3 requests (25,000 rows)
CREATE TABLE public.requests (
    request_id               INT            PRIMARY KEY,
    centre_org_id            INT            NOT NULL,
    disaster_id              INT            NULL,
    requested_at             TIMESTAMP      NOT NULL,
    needed_by                TIMESTAMP      NOT NULL,
    urgency                  VARCHAR(30)    NOT NULL,
    beneficiaries_count      INT            NOT NULL CHECK (beneficiaries_count >= 0),
    status                   VARCHAR(50)    NOT NULL,
    CONSTRAINT fk_requests_centre_org
        FOREIGN KEY (centre_org_id) REFERENCES public.organizations (org_id),
    CONSTRAINT fk_requests_disaster
        FOREIGN KEY (disaster_id) REFERENCES public.disaster_events (event_id),
    CONSTRAINT chk_request_dates
        CHECK (needed_by >= requested_at)
);

-- 3.4 request_items (50,163 rows)
CREATE TABLE public.request_items (
    request_item_id          INT            PRIMARY KEY,
    request_id               INT            NOT NULL,
    food_id                  INT            NOT NULL,
    quantity_kg              DECIMAL(10, 3) NOT NULL CHECK (quantity_kg > 0),
    CONSTRAINT fk_request_items_request
        FOREIGN KEY (request_id) REFERENCES public.requests (request_id),
    CONSTRAINT fk_request_items_food
        FOREIGN KEY (food_id) REFERENCES public.food_items (food_id)
);

-- =============================================================================
-- 4. VOLUNTEERS, SHIFTS & DELIVERIES TABLES
-- =============================================================================

-- 4.1 volunteers (4,000 rows)
CREATE TABLE public.volunteers (
    volunteer_id             INT            PRIMARY KEY,
    full_name                VARCHAR(150)   NOT NULL,
    org_id                   INT            NOT NULL,
    phone                    VARCHAR(30),
    vehicle_type             VARCHAR(50),
    joined_on                DATE           NOT NULL,
    CONSTRAINT fk_volunteers_org
        FOREIGN KEY (org_id) REFERENCES public.organizations (org_id)
);

-- 4.2 shifts (30,088 rows)
CREATE TABLE public.shifts (
    shift_id                 INT            PRIMARY KEY,
    volunteer_id             INT            NOT NULL,
    shift_start              TIMESTAMP      NOT NULL,
    shift_end                TIMESTAMP      NOT NULL,
    role                     VARCHAR(50)    NOT NULL,
    CONSTRAINT fk_shifts_volunteer
        FOREIGN KEY (volunteer_id) REFERENCES public.volunteers (volunteer_id),
    CONSTRAINT chk_shift_times
        CHECK (shift_end > shift_start)
);

-- 4.3 deliveries (19,201 rows)
CREATE TABLE public.deliveries (
    delivery_id              INT            PRIMARY KEY,
    donation_item_id         INT            NOT NULL,
    request_item_id          INT            NOT NULL,
    volunteer_id             INT            NOT NULL,
    picked_at                TIMESTAMP      NULL,
    delivered_at             TIMESTAMP      NULL,
    quantity_kg              DECIMAL(10, 3) NOT NULL CHECK (quantity_kg > 0),
    status                   VARCHAR(50)    NOT NULL,
    CONSTRAINT fk_deliveries_donation_item
        FOREIGN KEY (donation_item_id) REFERENCES public.donation_items (item_id),
    CONSTRAINT fk_deliveries_request_item
        FOREIGN KEY (request_item_id) REFERENCES public.request_items (request_item_id),
    CONSTRAINT fk_deliveries_volunteer
        FOREIGN KEY (volunteer_id) REFERENCES public.volunteers (volunteer_id),
    CONSTRAINT chk_delivery_times
        CHECK (picked_at IS NULL OR delivered_at IS NULL OR delivered_at >= picked_at)
);

-- =============================================================================
-- 5. SEQUENCES FOR TRANSACTIONAL INSERTS
-- =============================================================================

CREATE SEQUENCE IF NOT EXISTS public.deliveries_delivery_id_seq;
ALTER TABLE public.deliveries
    ALTER COLUMN delivery_id SET DEFAULT nextval('public.deliveries_delivery_id_seq');

CREATE SEQUENCE IF NOT EXISTS public.shifts_shift_id_seq;
ALTER TABLE public.shifts
    ALTER COLUMN shift_id SET DEFAULT nextval('public.shifts_shift_id_seq');

-- =============================================================================
-- SECTION 2: DATA LOAD (TOPOLOGICAL ORDER) & ANALYZE
-- =============================================================================
TRUNCATE TABLE
    public.deliveries,
    public.shifts,
    public.request_items,
    public.donation_items,
    public.food_nutrients,
    public.volunteers,
    public.requests,
    public.donations,
    public.food_items,
    public.disaster_events,
    public.donors,
    public.organizations,
    public.nutrients,
    public.food_categories
CASCADE;

\copy public.food_categories FROM 'FoodDonationData/food_categories.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy public.nutrients       FROM 'FoodDonationData/nutrients.csv'       WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy public.food_items      FROM 'FoodDonationData/food_items.csv'      WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy public.food_nutrients  FROM 'FoodDonationData/food_nutrients.csv'  WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy public.organizations   FROM 'FoodDonationData/organizations.csv'   WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy public.donors          FROM 'FoodDonationData/donors.csv'          WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy public.disaster_events FROM 'FoodDonationData/disaster_events.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy public.donations       FROM 'FoodDonationData/donations.csv'       WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy public.donation_items  FROM 'FoodDonationData/donation_items.csv'  WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy public.requests        FROM 'FoodDonationData/requests.csv'        WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy public.request_items   FROM 'FoodDonationData/request_items.csv'   WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy public.volunteers      FROM 'FoodDonationData/volunteers.csv'      WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy public.shifts          FROM 'FoodDonationData/shifts.csv'          WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy public.deliveries      FROM 'FoodDonationData/deliveries.csv'      WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

-- Sync sequences above max loaded primary keys
SELECT setval(
    'public.deliveries_delivery_id_seq',
    COALESCE((SELECT MAX(delivery_id) FROM public.deliveries), 0) + 1,
    false
);
SELECT setval(
    'public.shifts_shift_id_seq',
    COALESCE((SELECT MAX(shift_id) FROM public.shifts), 0) + 1,
    false
);

-- Refresh planner statistics after bulk load
ANALYZE;

-- =============================================================================
-- SECTION 3: VIEWS & READ-ONLY ROLE (Q16 - Q17)
-- =============================================================================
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

-- =============================================================================
-- SECTION 4: FUNCTIONS & STORED PROCEDURES (Q18 - Q21)
-- =============================================================================
CREATE OR REPLACE FUNCTION public.fn_haversine_km(
    lat1 DOUBLE PRECISION,
    lng1 DOUBLE PRECISION,
    lat2 DOUBLE PRECISION,
    lng2 DOUBLE PRECISION
)
RETURNS DOUBLE PRECISION
LANGUAGE sql
IMMUTABLE
STRICT
AS $$
    SELECT 6371.0 * 2.0 * ASIN(
        SQRT(
            LEAST(
                1.0,
                POWER(SIN(RADIANS(lat2 - lat1) / 2.0), 2)
                + COS(RADIANS(lat1)) * COS(RADIANS(lat2))
                * POWER(SIN(RADIANS(lng2 - lng1) / 2.0), 2)
            )
        )
    );
$$;


-- Q19 [Function]
-- Write fn_match_donations(request_item_id) returning the 3 nearest donation
-- items of the same food that expire after needed_by.
CREATE OR REPLACE FUNCTION public.fn_match_donations(p_request_item_id INT)
RETURNS TABLE (
    donation_item_id INT,
    donation_id      INT,
    donor_id         INT,
    donor_name       VARCHAR,
    food_id          INT,
    available_kg     NUMERIC(10, 3),
    expiry_at        TIMESTAMP,
    distance_km      NUMERIC(10, 2)
)
LANGUAGE sql
STABLE
AS $$
    WITH req_info AS (
        SELECT
            ri.food_id,
            r.needed_by,
            c.latitude  AS centre_lat,
            c.longitude AS centre_lng
        FROM public.request_items ri
        JOIN public.requests r      ON r.request_id = ri.request_id
        JOIN public.organizations c ON c.org_id = r.centre_org_id
        WHERE ri.request_item_id = p_request_item_id
    ),
    allocated AS (
        SELECT
            del.donation_item_id,
            COALESCE(SUM(del.quantity_kg), 0) AS used_kg
        FROM public.deliveries del
        WHERE LOWER(del.status) NOT IN ('failed', 'cancelled')
        GROUP BY del.donation_item_id
    )
    SELECT
        di.item_id                                                         AS donation_item_id,
        di.donation_id,
        dn.donor_id,
        dn.name                                                            AS donor_name,
        di.food_id,
        (di.quantity_kg - COALESCE(a.used_kg, 0))::NUMERIC(10, 3)          AS available_kg,
        di.expiry_at,
        ROUND(
            public.fn_haversine_km(
                req.centre_lat, req.centre_lng, dn.latitude, dn.longitude
            )::NUMERIC,
            2
        )                                                                  AS distance_km
    FROM req_info req
    JOIN public.donation_items di ON di.food_id = req.food_id
    JOIN public.donations d       ON d.donation_id = di.donation_id
    JOIN public.donors dn         ON dn.donor_id = d.donor_id
    LEFT JOIN allocated a         ON a.donation_item_id = di.item_id
    WHERE di.expiry_at > req.needed_by
      AND LOWER(d.status) NOT IN ('expired', 'cancelled')
      AND (di.quantity_kg - COALESCE(a.used_kg, 0)) > 0
      AND dn.latitude IS NOT NULL
      AND dn.longitude IS NOT NULL
      AND req.centre_lat IS NOT NULL
      AND req.centre_lng IS NOT NULL
    ORDER BY distance_km ASC, di.expiry_at ASC
    LIMIT 3;
$$;


-- Q20 [Procedure]
-- Write sp_dispatch(request_item_id, donation_item_id, volunteer_id, qty):
-- lock the donation item with SKIP LOCKED, insert the delivery and update
-- statuses in one transaction.
CREATE OR REPLACE PROCEDURE public.sp_dispatch(
    p_request_item_id  INT,
    p_donation_item_id INT,
    p_volunteer_id     INT,
    p_qty              NUMERIC
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_di              RECORD;
    v_ri              RECORD;
    v_used_kg         NUMERIC(10, 3);
    v_available_kg    NUMERIC(10, 3);
    v_new_delivery_id INT;
    v_req_remaining   NUMERIC(10, 3);
    v_don_remaining   NUMERIC(10, 3);
BEGIN
    IF p_qty IS NULL OR p_qty <= 0 THEN
        RAISE EXCEPTION 'Dispatch quantity must be greater than zero (got %).', p_qty;
    END IF;

    SELECT di.item_id, di.donation_id, di.food_id, di.quantity_kg, di.expiry_at
    INTO v_di
    FROM public.donation_items di
    WHERE di.item_id = p_donation_item_id
    FOR UPDATE SKIP LOCKED;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Donation item % not found or is currently locked by another dispatch.',
            p_donation_item_id;
    END IF;

    SELECT ri.request_item_id, ri.request_id, ri.food_id, ri.quantity_kg
    INTO v_ri
    FROM public.request_items ri
    WHERE ri.request_item_id = p_request_item_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Request item % does not exist.', p_request_item_id;
    END IF;

    IF v_ri.food_id <> v_di.food_id THEN
        RAISE EXCEPTION 'Food mismatch: donation_item % has food_id %, request_item % requires food_id %.',
            p_donation_item_id, v_di.food_id, p_request_item_id, v_ri.food_id;
    END IF;

    SELECT COALESCE(SUM(del.quantity_kg), 0)
    INTO v_used_kg
    FROM public.deliveries del
    WHERE del.donation_item_id = p_donation_item_id
      AND LOWER(del.status) NOT IN ('failed', 'cancelled');

    v_available_kg := v_di.quantity_kg - v_used_kg;

    IF p_qty > v_available_kg THEN
        RAISE EXCEPTION 'Insufficient stock on donation_item %: requested % kg, available % kg.',
            p_donation_item_id, p_qty, v_available_kg;
    END IF;

    INSERT INTO public.deliveries (
        donation_item_id, request_item_id, volunteer_id,
        picked_at, delivered_at, quantity_kg, status
    )
    VALUES (
        p_donation_item_id, p_request_item_id, p_volunteer_id,
        NOW(), NULL, p_qty, 'in_transit'
    )
    RETURNING delivery_id INTO v_new_delivery_id;

    SELECT COALESCE(SUM(di.quantity_kg), 0) - COALESCE(SUM(del_sub.used_kg), 0)
    INTO v_don_remaining
    FROM public.donation_items di
    LEFT JOIN (
        SELECT donation_item_id, SUM(quantity_kg) AS used_kg
        FROM public.deliveries
        WHERE LOWER(status) NOT IN ('failed', 'cancelled')
        GROUP BY donation_item_id
    ) del_sub ON del_sub.donation_item_id = di.item_id
    WHERE di.donation_id = v_di.donation_id;

    UPDATE public.donations
    SET status = CASE
                     WHEN v_don_remaining <= 0 THEN 'allocated'
                     ELSE 'partially_allocated'
                 END
    WHERE donation_id = v_di.donation_id
      AND LOWER(status) NOT IN ('fulfilled', 'expired');

    SELECT COALESCE(SUM(ri.quantity_kg), 0) - COALESCE(SUM(del_sub.used_kg), 0)
    INTO v_req_remaining
    FROM public.request_items ri
    LEFT JOIN (
        SELECT request_item_id, SUM(quantity_kg) AS used_kg
        FROM public.deliveries
        WHERE LOWER(status) NOT IN ('failed', 'cancelled')
        GROUP BY request_item_id
    ) del_sub ON del_sub.request_item_id = ri.request_item_id
    WHERE ri.request_id = v_ri.request_id;

    UPDATE public.requests
    SET status = CASE
                     WHEN v_req_remaining <= 0 THEN 'in_progress'
                     ELSE 'partially_fulfilled'
                 END
    WHERE request_id = v_ri.request_id
      AND LOWER(status) NOT IN ('fulfilled', 'cancelled');

    RAISE NOTICE 'Dispatch successful: delivery_id=%, qty=% kg (donation_id=%, request_id=%).',
        v_new_delivery_id, p_qty, v_di.donation_id, v_ri.request_id;
END;
$$;


-- Q21 [Procedure]
-- Write sp_close_expired_donations(as_of date) that marks unclaimed items
-- expired and returns wastage kg per donor_type.
CREATE OR REPLACE PROCEDURE public.sp_close_expired_donations(
    p_as_of          DATE,
    INOUT p_report   REFCURSOR DEFAULT 'wastage_cur'
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_closed_donations INT;
    v_rec              RECORD;
BEGIN
    CREATE TEMP TABLE IF NOT EXISTS tmp_expired_wastage (
        donor_type        VARCHAR(50),
        expired_donations BIGINT,
        unclaimed_items   BIGINT,
        wastage_kg        NUMERIC(12, 2)
    ) ON COMMIT DROP;

    TRUNCATE TABLE tmp_expired_wastage;

    WITH item_claimed AS (
        SELECT
            del.donation_item_id,
            COALESCE(SUM(del.quantity_kg), 0) AS claimed_kg
        FROM public.deliveries del
        WHERE LOWER(del.status) NOT IN ('failed', 'cancelled', 'expired')
        GROUP BY del.donation_item_id
    ),
    unclaimed_expired AS (
        SELECT
            d.donation_id,
            dn.donor_type,
            di.item_id,
            GREATEST(di.quantity_kg - COALESCE(ic.claimed_kg, 0), 0) AS unclaimed_kg
        FROM public.donation_items di
        JOIN public.donations d  ON d.donation_id = di.donation_id
        JOIN public.donors dn    ON dn.donor_id = d.donor_id
        LEFT JOIN item_claimed ic ON ic.donation_item_id = di.item_id
        WHERE di.expiry_at < (p_as_of::TIMESTAMP + INTERVAL '1 day')
          AND LOWER(d.status) NOT IN ('expired', 'fulfilled', 'completed', 'cancelled')
          AND (di.quantity_kg - COALESCE(ic.claimed_kg, 0)) > 0
    ),
    updated_donations AS (
        UPDATE public.donations d
        SET status = 'expired'
        WHERE d.donation_id IN (SELECT DISTINCT donation_id FROM unclaimed_expired)
        RETURNING d.donation_id
    )
    INSERT INTO tmp_expired_wastage (donor_type, expired_donations, unclaimed_items, wastage_kg)
    SELECT
        ue.donor_type,
        COUNT(DISTINCT ue.donation_id) AS expired_donations,
        COUNT(ue.item_id)              AS unclaimed_items,
        ROUND(SUM(ue.unclaimed_kg), 2) AS wastage_kg
    FROM unclaimed_expired ue
    WHERE ue.donation_id IN (SELECT donation_id FROM updated_donations)
    GROUP BY ue.donor_type
    ORDER BY wastage_kg DESC;

    SELECT COALESCE(SUM(expired_donations), 0) INTO v_closed_donations FROM tmp_expired_wastage;
    RAISE NOTICE 'Closed % donations with unclaimed expired items as of %.', v_closed_donations, p_as_of;

    FOR v_rec IN SELECT * FROM tmp_expired_wastage ORDER BY wastage_kg DESC LOOP
        RAISE NOTICE '  donor_type=% | expired_donations=% | unclaimed_items=% | wastage_kg=%',
            v_rec.donor_type, v_rec.expired_donations, v_rec.unclaimed_items, v_rec.wastage_kg;
    END LOOP;

    OPEN p_report FOR
        SELECT donor_type, expired_donations, unclaimed_items, wastage_kg
        FROM tmp_expired_wastage
        ORDER BY wastage_kg DESC;
END;
$$;

-- =============================================================================
-- SECTION 5: TRIGGERS & CURSORS (Q22 - Q24)
-- =============================================================================
CREATE OR REPLACE FUNCTION public.trg_fn_sync_delivery_statuses()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_donation_id        INT;
    v_request_id         INT;
    v_unfulfilled_don    INT;
    v_delivered_don_cnt  INT;
    v_unfulfilled_req    INT;
    v_delivered_req_cnt  INT;
BEGIN
    SELECT donation_id INTO v_donation_id
    FROM public.donation_items
    WHERE item_id = NEW.donation_item_id;

    SELECT request_id INTO v_request_id
    FROM public.request_items
    WHERE request_item_id = NEW.request_item_id;

    SELECT
        COUNT(*) FILTER (WHERE di.quantity_kg > COALESCE(del_agg.delivered_kg, 0)),
        COUNT(*) FILTER (WHERE COALESCE(del_agg.delivered_kg, 0) > 0)
    INTO v_unfulfilled_don, v_delivered_don_cnt
    FROM public.donation_items di
    LEFT JOIN (
        SELECT donation_item_id, SUM(quantity_kg) AS delivered_kg
        FROM public.deliveries
        WHERE LOWER(status) = 'delivered'
        GROUP BY donation_item_id
    ) del_agg ON del_agg.donation_item_id = di.item_id
    WHERE di.donation_id = v_donation_id;

    IF v_unfulfilled_don = 0 AND v_delivered_don_cnt > 0 THEN
        UPDATE public.donations
        SET status = 'fulfilled'
        WHERE donation_id = v_donation_id;
    ELSIF v_delivered_don_cnt > 0 THEN
        UPDATE public.donations
        SET status = 'partially_fulfilled'
        WHERE donation_id = v_donation_id
          AND LOWER(status) <> 'expired';
    END IF;

    SELECT
        COUNT(*) FILTER (WHERE ri.quantity_kg > COALESCE(del_agg.delivered_kg, 0)),
        COUNT(*) FILTER (WHERE COALESCE(del_agg.delivered_kg, 0) > 0)
    INTO v_unfulfilled_req, v_delivered_req_cnt
    FROM public.request_items ri
    LEFT JOIN (
        SELECT request_item_id, SUM(quantity_kg) AS delivered_kg
        FROM public.deliveries
        WHERE LOWER(status) = 'delivered'
        GROUP BY request_item_id
    ) del_agg ON del_agg.request_item_id = ri.request_item_id
    WHERE ri.request_id = v_request_id;

    IF v_unfulfilled_req = 0 AND v_delivered_req_cnt > 0 THEN
        UPDATE public.requests
        SET status = 'fulfilled'
        WHERE request_id = v_request_id;
    ELSIF v_delivered_req_cnt > 0 THEN
        UPDATE public.requests
        SET status = 'partially_fulfilled'
        WHERE request_id = v_request_id
          AND LOWER(status) <> 'cancelled';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_deliveries_sync_status ON public.deliveries;
CREATE TRIGGER trg_deliveries_sync_status
AFTER INSERT OR UPDATE OF status, quantity_kg
ON public.deliveries
FOR EACH ROW
EXECUTE FUNCTION public.trg_fn_sync_delivery_statuses();


-- Q23 [Trigger]
-- BEFORE INSERT trigger on shifts that rejects overlapping shifts for a
-- volunteer and shifts longer than 12 hours.
CREATE OR REPLACE FUNCTION public.trg_fn_validate_shift()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_duration_hours NUMERIC;
BEGIN
    v_duration_hours := EXTRACT(EPOCH FROM (NEW.shift_end - NEW.shift_start)) / 3600.0;

    IF v_duration_hours > 12.0 THEN
        RAISE EXCEPTION
            'Shift rejected: duration (% hours) exceeds the 12-hour limit for volunteer_id %.',
            ROUND(v_duration_hours, 2), NEW.volunteer_id;
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.shifts s
        WHERE s.volunteer_id = NEW.volunteer_id
          AND s.shift_start < NEW.shift_end
          AND s.shift_end   > NEW.shift_start
    ) THEN
        RAISE EXCEPTION
            'Shift rejected: overlapping shift detected for volunteer_id % (% to %).',
            NEW.volunteer_id, NEW.shift_start, NEW.shift_end;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_shifts_validate ON public.shifts;
CREATE TRIGGER trg_shifts_validate
BEFORE INSERT
ON public.shifts
FOR EACH ROW
EXECUTE FUNCTION public.trg_fn_validate_shift();


-- Q24 [Cursor]
-- Use a cursor over open critical disaster requests ordered by urgency and
-- allocate donations with a SAVEPOINT per request; report unmet requests.
-- (Wrapped in BEGIN ... ROLLBACK so demo execution leaves CSV data intact.)
BEGIN;

CREATE TEMP TABLE tmp_unmet_disaster_requests (
    request_id        INT,
    disaster_id       INT,
    urgency           VARCHAR(30),
    needed_by         TIMESTAMP,
    requested_kg      NUMERIC(10, 3),
    allocated_kg      NUMERIC(10, 3),
    unmet_kg          NUMERIC(10, 3),
    reason            TEXT
) ON COMMIT DROP;

DO $$
DECLARE
    cur_critical CURSOR FOR
        SELECT
            r.request_id,
            r.disaster_id,
            r.urgency,
            r.needed_by
        FROM public.requests r
        WHERE r.disaster_id IS NOT NULL
          AND LOWER(r.status) NOT IN ('fulfilled', 'completed', 'cancelled', 'closed')
          AND LOWER(r.urgency) IN ('critical', 'high')
        ORDER BY
            CASE LOWER(r.urgency)
                WHEN 'critical' THEN 1
                WHEN 'high'     THEN 2
                ELSE 3
            END,
            r.needed_by ASC
        LIMIT 50;

    v_req            RECORD;
    v_ri             RECORD;
    v_di             RECORD;
    v_vol_id         INT;
    v_need_kg        NUMERIC(10, 3);
    v_alloc_kg       NUMERIC(10, 3);
    v_req_total_kg   NUMERIC(10, 3);
    v_req_alloc_kg   NUMERIC(10, 3);
    v_allocated_reqs INT := 0;
    v_unmet_reqs     INT := 0;
BEGIN
    SELECT volunteer_id INTO v_vol_id FROM public.volunteers ORDER BY volunteer_id LIMIT 1;

    OPEN cur_critical;
    LOOP
        FETCH cur_critical INTO v_req;
        EXIT WHEN NOT FOUND;

        v_req_total_kg := 0;
        v_req_alloc_kg := 0;

        -- Nested BEGIN...EXCEPTION acts as a per-request SAVEPOINT in PL/pgSQL
        BEGIN
            FOR v_ri IN
                SELECT
                    ri.request_item_id,
                    ri.food_id,
                    ri.quantity_kg - COALESCE((
                        SELECT SUM(del.quantity_kg)
                        FROM public.deliveries del
                        WHERE del.request_item_id = ri.request_item_id
                          AND LOWER(del.status) NOT IN ('failed', 'cancelled')
                    ), 0) AS remaining_need_kg
                FROM public.request_items ri
                WHERE ri.request_id = v_req.request_id
            LOOP
                IF v_ri.remaining_need_kg <= 0 THEN
                    CONTINUE;
                END IF;

                v_req_total_kg := v_req_total_kg + v_ri.remaining_need_kg;
                v_need_kg      := v_ri.remaining_need_kg;

                FOR v_di IN
                    SELECT
                        di.item_id,
                        di.quantity_kg - COALESCE((
                            SELECT SUM(del.quantity_kg)
                            FROM public.deliveries del
                            WHERE del.donation_item_id = di.item_id
                              AND LOWER(del.status) NOT IN ('failed', 'cancelled')
                        ), 0) AS available_kg
                    FROM public.donation_items di
                    JOIN public.donations d ON d.donation_id = di.donation_id
                    WHERE di.food_id = v_ri.food_id
                      AND di.expiry_at > v_req.needed_by
                      AND LOWER(d.status) NOT IN ('expired', 'cancelled')
                    ORDER BY di.expiry_at ASC
                    FOR UPDATE OF di SKIP LOCKED
                LOOP
                    EXIT WHEN v_need_kg <= 0;
                    IF v_di.available_kg <= 0 THEN
                        CONTINUE;
                    END IF;

                    v_alloc_kg := LEAST(v_need_kg, v_di.available_kg);

                    INSERT INTO public.deliveries (
                        donation_item_id, request_item_id, volunteer_id,
                        picked_at, delivered_at, quantity_kg, status
                    )
                    VALUES (
                        v_di.item_id, v_ri.request_item_id, v_vol_id,
                        NOW(), NULL, v_alloc_kg, 'in_transit'
                    );

                    v_need_kg      := v_need_kg - v_alloc_kg;
                    v_req_alloc_kg := v_req_alloc_kg + v_alloc_kg;
                END LOOP;
            END LOOP;

            IF v_req_alloc_kg < v_req_total_kg THEN
                v_unmet_reqs := v_unmet_reqs + 1;
                INSERT INTO tmp_unmet_disaster_requests VALUES (
                    v_req.request_id, v_req.disaster_id, v_req.urgency, v_req.needed_by,
                    v_req_total_kg, v_req_alloc_kg, v_req_total_kg - v_req_alloc_kg,
                    CASE WHEN v_req_alloc_kg = 0 THEN 'No eligible stock available'
                         ELSE 'Partially allocated; remaining stock unavailable' END
                );
            ELSE
                v_allocated_reqs := v_allocated_reqs + 1;
            END IF;

        EXCEPTION WHEN OTHERS THEN
            v_unmet_reqs := v_unmet_reqs + 1;
            INSERT INTO tmp_unmet_disaster_requests VALUES (
                v_req.request_id, v_req.disaster_id, v_req.urgency, v_req.needed_by,
                v_req_total_kg, 0, v_req_total_kg,
                'Rolled back to savepoint: ' || SQLERRM
            );
        END;
    END LOOP;
    CLOSE cur_critical;

    RAISE NOTICE 'Cursor allocation complete: % fully allocated, % unmet/partial requests.',
        v_allocated_reqs, v_unmet_reqs;
END $$;

SELECT *
FROM tmp_unmet_disaster_requests
ORDER BY urgency, needed_by;

ROLLBACK;

-- =============================================================================
-- SECTION 6: QUERIES & OBJECT VERIFICATION TESTS (Q1 - Q23)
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

-- =============================================================================
-- SECTION 7: TRANSACTIONS & CONCURRENCY DEMO (Q25)
-- =============================================================================
SELECT
    di.item_id          AS sample_donation_item_id,
    di.food_id,
    di.quantity_kg      AS donation_item_kg,
    ri.request_item_id  AS sample_request_item_id,
    ri.request_id       AS sample_request_id
FROM public.donation_items di
JOIN public.request_items ri ON ri.food_id = di.food_id
WHERE NOT EXISTS (SELECT 1 FROM public.deliveries del WHERE del.donation_item_id = di.item_id)
LIMIT 5;

-- -----------------------------------------------------------------------------
-- PART A: Two-Session Conflict under READ COMMITTED (Run in 2 separate tabs)
-- -----------------------------------------------------------------------------
/*
-- [SESSION 1 — Volunteer 1]
BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT item_id, quantity_kg
FROM public.donation_items
WHERE item_id = 101;  -- Returns 36.270 kg (uncommitted)
INSERT INTO public.deliveries (donation_item_id, request_item_id, volunteer_id, picked_at, quantity_kg, status)
VALUES (101, 113, 1, NOW(), 10.0, 'reserved');

-- [SESSION 2 — Volunteer 2, BEFORE Session 1 commits]
BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT item_id, quantity_kg
FROM public.donation_items
WHERE item_id = 101;  -- Still sees full 36.270 kg -> double-booking conflict!
INSERT INTO public.deliveries (donation_item_id, request_item_id, volunteer_id, picked_at, quantity_kg, status)
VALUES (101, 113, 2, NOW(), 10.0, 'reserved');

-- Clean up both sessions:
-- [SESSION 1] ROLLBACK;
-- [SESSION 2] ROLLBACK;
*/

-- -----------------------------------------------------------------------------
-- PART B: Two-Session Fix with SELECT ... FOR UPDATE SKIP LOCKED
-- -----------------------------------------------------------------------------
/*
-- [SESSION 1 — Volunteer 1] Locks earliest-expiring item of food_id = 1 (e.g. item_id = 24902)
BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT item_id, food_id, quantity_kg
FROM public.donation_items
WHERE food_id = 1
ORDER BY expiry_at ASC
LIMIT 1
FOR UPDATE SKIP LOCKED;

-- [SESSION 2 — Volunteer 2, while Session 1 holds row lock]
-- Immediately skips item_id = 24902 and locks the next item (e.g. item_id = 51051)
BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT item_id, food_id, quantity_kg
FROM public.donation_items
WHERE food_id = 1
ORDER BY expiry_at ASC
LIMIT 1
FOR UPDATE SKIP LOCKED;

-- Clean up both sessions:
-- [SESSION 1] ROLLBACK;
-- [SESSION 2] ROLLBACK;
*/

-- -----------------------------------------------------------------------------
-- PART C: SAVEPOINT for Partial Request Fulfillment (Executable Single-Session)
-- -----------------------------------------------------------------------------
BEGIN ISOLATION LEVEL READ COMMITTED;

CREATE TEMP TABLE tmp_partial_reservation (
    step_no          INT,
    request_item_id  INT,
    donation_item_id INT,
    reserved_kg      NUMERIC(10, 3),
    outcome          TEXT
) ON COMMIT DROP;

WITH picked AS (
    SELECT
        ri.request_item_id,
        di.item_id                                  AS donation_item_id,
        LEAST(ri.quantity_kg, di.quantity_kg, 5.0)  AS qty_to_reserve
    FROM public.request_items ri
    JOIN public.donation_items di ON di.food_id = ri.food_id
    WHERE NOT EXISTS (SELECT 1 FROM public.deliveries d WHERE d.donation_item_id = di.item_id)
    ORDER BY di.expiry_at ASC
    LIMIT 1
    FOR UPDATE OF di SKIP LOCKED
),
ins AS (
    INSERT INTO public.deliveries (
        donation_item_id, request_item_id, volunteer_id, picked_at, quantity_kg, status
    )
    SELECT
        p.donation_item_id, p.request_item_id,
        (SELECT volunteer_id FROM public.volunteers ORDER BY volunteer_id LIMIT 1),
        NOW(), p.qty_to_reserve, 'reserved'
    FROM picked p
    RETURNING request_item_id, donation_item_id, quantity_kg
)
INSERT INTO tmp_partial_reservation
SELECT 1, request_item_id, donation_item_id, quantity_kg, 'RESERVED (kept via SAVEPOINT)'
FROM ins;

SAVEPOINT sp_after_item_1;

-- Simulate second item attempt that fails and is rolled back to savepoint
INSERT INTO tmp_partial_reservation
VALUES (2, -999, -999, 0, 'TEMPORARY FAILED ATTEMPT (will be rolled back)');

ROLLBACK TO SAVEPOINT sp_after_item_1;

INSERT INTO tmp_partial_reservation
VALUES (2, NULL, NULL, 0, 'UNMET — rolled back to sp_after_item_1; Item 1 reservation preserved');

RELEASE SAVEPOINT sp_after_item_1;

SELECT * FROM tmp_partial_reservation ORDER BY step_no;

ROLLBACK;

-- =============================================================================
-- SECTION 8: INDEXES & EXPLAIN (ANALYZE, BUFFERS)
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


-- =============================================================================
-- SECTION 9: FINAL VERIFICATION — ROW COUNTS ACROSS ALL 14 TABLES
-- =============================================================================
SELECT 'food_categories' AS table_name, COUNT(*) AS row_count FROM public.food_categories
UNION ALL SELECT 'nutrients', COUNT(*) FROM public.nutrients
UNION ALL SELECT 'food_items', COUNT(*) FROM public.food_items
UNION ALL SELECT 'food_nutrients', COUNT(*) FROM public.food_nutrients
UNION ALL SELECT 'organizations', COUNT(*) FROM public.organizations
UNION ALL SELECT 'donors', COUNT(*) FROM public.donors
UNION ALL SELECT 'disaster_events', COUNT(*) FROM public.disaster_events
UNION ALL SELECT 'donations', COUNT(*) FROM public.donations
UNION ALL SELECT 'donation_items', COUNT(*) FROM public.donation_items
UNION ALL SELECT 'requests', COUNT(*) FROM public.requests
UNION ALL SELECT 'request_items', COUNT(*) FROM public.request_items
UNION ALL SELECT 'volunteers', COUNT(*) FROM public.volunteers
UNION ALL SELECT 'shifts', COUNT(*) FROM public.shifts
UNION ALL SELECT 'deliveries', COUNT(*) FROM public.deliveries
ORDER BY table_name;
