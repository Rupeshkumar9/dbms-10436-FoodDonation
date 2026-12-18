-- =============================================================================
-- Project:     Food Donation & Disaster Relief Management System (P08_FoodDonation)
-- File:        sql/05_functions_procedures.sql
-- Student:     D Rupesh Kumar (ERP No.: 10436)
-- Faculty:     Mrunmay Sir
-- Engine:      PostgreSQL 18
-- Description: Geospatial matching functions and atomic dispatch / expiry
--              stored procedures (Q18 - Q21).
-- =============================================================================

-- Q18 [Function]
-- Write fn_haversine_km(lat1, lng1, lat2, lng2) and use it to list donors
-- within 10 km of a centre.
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
