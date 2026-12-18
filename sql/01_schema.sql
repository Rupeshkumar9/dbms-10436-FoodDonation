-- =============================================================================
-- Project:     Food Donation & Disaster Relief Management System (P08_FoodDonation)
-- File:        sql/01_schema.sql
-- Student:     D Rupesh Kumar (ERP No.: 10436)
-- Faculty:     Mrunmay Sir
-- Engine:      PostgreSQL 18
-- Description: Drops and creates all 14 tables (PK, FK, CHECK, UNIQUE) and
--              sequences in strict dependency order.
-- =============================================================================

-- Drop existing tables in reverse dependency order for clean re-execution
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
