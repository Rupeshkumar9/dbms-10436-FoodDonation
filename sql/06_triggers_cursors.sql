-- =============================================================================
-- Project:     Food Donation & Disaster Relief Management System (P08_FoodDonation)
-- File:        sql/06_triggers_cursors.sql
-- Student:     D Rupesh Kumar (ERP No.: 10436)
-- Faculty:     Mrunmay Sir
-- Engine:      PostgreSQL 18
-- Description: Delivery status sync trigger (Q22), shift validation trigger
--              (Q23), and cursor-based disaster allocation with per-request
--              savepoints (Q24).
-- =============================================================================

-- Q22 [Trigger]
-- AFTER INSERT / UPDATE trigger on deliveries that updates donation and
-- request status (fulfilled when all items are delivered).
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
