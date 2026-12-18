-- =============================================================================
-- Project:     Food Donation & Disaster Relief Management System (P08_FoodDonation)
-- File:        sql/07_transactions_demo.sql
-- Student:     D Rupesh Kumar (ERP No.: 10436)
-- Faculty:     Mrunmay Sir
-- Engine:      PostgreSQL 18
-- Description: Q25 Two-session concurrency experiments (READ COMMITTED race
--              condition, FOR UPDATE SKIP LOCKED fix) and SAVEPOINT partial
--              request reservation demo.
-- =============================================================================

-- Q25 [Transaction]
-- Two volunteers reserve the same donation item: show the conflict under
-- READ COMMITTED, fix it with SELECT ... FOR UPDATE SKIP LOCKED, and use
-- SAVEPOINT so a partly filled request keeps reserved items and reports the rest.

-- Lookup query to pick an unallocated donation_item_id & matching request_item_id:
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
