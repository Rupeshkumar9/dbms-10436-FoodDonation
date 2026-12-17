-- =============================================================================
-- Project: Food Donation & Disaster Relief Management System (P08_FoodDonation)
-- File:    project.sql
-- Tables:  14 tables (2 reference tables + 12 operational/transactional tables)
-- Dialect: ANSI SQL (compatible with PostgreSQL, MySQL 8+, and SQLite 3+)
-- =============================================================================

-- Drop existing tables in reverse dependency order for clean re-execution
DROP TABLE IF EXISTS deliveries;
DROP TABLE IF EXISTS shifts;
DROP TABLE IF EXISTS request_items;
DROP TABLE IF EXISTS donation_items;
DROP TABLE IF EXISTS food_nutrients;
DROP TABLE IF EXISTS volunteers;
DROP TABLE IF EXISTS requests;
DROP TABLE IF EXISTS donations;
DROP TABLE IF EXISTS food_items;
DROP TABLE IF EXISTS disaster_events;
DROP TABLE IF EXISTS donors;
DROP TABLE IF EXISTS organizations;
DROP TABLE IF EXISTS nutrients;
DROP TABLE IF EXISTS food_categories;

--  TABLES -

-- food_categories (15 rows)
CREATE TABLE food_categories (
    category_id              INT            PRIMARY KEY,
    name                     VARCHAR(100)   NOT NULL UNIQUE,
    typical_shelf_life_hours DECIMAL(10, 2) NOT NULL CHECK (typical_shelf_life_hours > 0)
);

-- nutrients (6 rows)
CREATE TABLE nutrients (
    nutrient_id              INT            PRIMARY KEY,
    name                     VARCHAR(100)   NOT NULL UNIQUE,
    unit                     VARCHAR(30)    NOT NULL
);

-- CORE ENTITY TABLES
-- food_items (1,500 rows)
CREATE TABLE food_items (
    food_id                  INT            PRIMARY KEY,
    name                     VARCHAR(150)   NOT NULL,
    category_id              INT            NOT NULL,
    shelf_life_hours         DECIMAL(10, 2) NOT NULL CHECK (shelf_life_hours > 0),
    is_vegetarian            BOOLEAN        NOT NULL,
    CONSTRAINT fk_food_items_category
        FOREIGN KEY (category_id) REFERENCES food_categories (category_id)
);

-- food_nutrients (9,000 rows) - M:N junction between food_items and nutrients
CREATE TABLE food_nutrients (
    food_id                  INT            NOT NULL,
    nutrient_id              INT            NOT NULL,
    amount_per_100g          DECIMAL(10, 3) NOT NULL CHECK (amount_per_100g >= 0),
    PRIMARY KEY (food_id, nutrient_id),
    CONSTRAINT fk_food_nutrients_food
        FOREIGN KEY (food_id) REFERENCES food_items (food_id),
    CONSTRAINT fk_food_nutrients_nutrient
        FOREIGN KEY (nutrient_id) REFERENCES nutrients (nutrient_id)
);

-- organizations (1,506 rows) - Hierarchical self-reference via parent_org_id
CREATE TABLE organizations (
    org_id                   INT            PRIMARY KEY,
    parent_org_id            INT            NULL,
    org_type                 VARCHAR(50)    NOT NULL,
    name                     VARCHAR(150)   NOT NULL,
    city                     VARCHAR(100)   NOT NULL,
    state                    VARCHAR(100)   NOT NULL,
    latitude                 DECIMAL(9, 6)  CHECK (latitude BETWEEN -90 AND 90),
    longitude                DECIMAL(9, 6)  CHECK (longitude BETWEEN -180 AND 180),
    CONSTRAINT fk_organizations_parent
        FOREIGN KEY (parent_org_id) REFERENCES organizations (org_id)
);

--  donors (6,000 rows)
CREATE TABLE donors (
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
CREATE TABLE disaster_events (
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

-- DONATIONS & REQUESTS TABLES


-- donations (40,000 rows)
CREATE TABLE donations (
    donation_id              INT            PRIMARY KEY,
    donor_id                 INT            NOT NULL,
    donated_at               TIMESTAMP      NOT NULL,
    pickup_required          BOOLEAN        NOT NULL,
    status                   VARCHAR(50)    NOT NULL,
    CONSTRAINT fk_donations_donor
        FOREIGN KEY (donor_id) REFERENCES donors (donor_id)
);

-- donation_items (100,112 rows)
CREATE TABLE donation_items (
    item_id                  INT            PRIMARY KEY,
    donation_id              INT            NOT NULL,
    food_id                  INT            NOT NULL,
    quantity_kg              DECIMAL(10, 3) NOT NULL CHECK (quantity_kg > 0),
    prepared_at              TIMESTAMP      NULL,
    expiry_at                TIMESTAMP      NOT NULL,
    CONSTRAINT fk_donation_items_donation
        FOREIGN KEY (donation_id) REFERENCES donations (donation_id),
    CONSTRAINT fk_donation_items_food
        FOREIGN KEY (food_id) REFERENCES food_items (food_id),
    CONSTRAINT chk_donation_item_expiry
        CHECK (prepared_at IS NULL OR expiry_at >= prepared_at)
);

-- requests (25,000 rows)
CREATE TABLE requests (
    request_id               INT            PRIMARY KEY,
    centre_org_id            INT            NOT NULL,
    disaster_id              INT            NULL,
    requested_at             TIMESTAMP      NOT NULL,
    needed_by                TIMESTAMP      NOT NULL,
    urgency                  VARCHAR(30)    NOT NULL,
    beneficiaries_count      INT            NOT NULL CHECK (beneficiaries_count >= 0),
    status                   VARCHAR(50)    NOT NULL,
    CONSTRAINT fk_requests_centre_org
        FOREIGN KEY (centre_org_id) REFERENCES organizations (org_id),
    CONSTRAINT fk_requests_disaster
        FOREIGN KEY (disaster_id) REFERENCES disaster_events (event_id),
    CONSTRAINT chk_request_dates
        CHECK (needed_by >= requested_at)
);

-- 3.4 request_items (50,163 rows)
CREATE TABLE request_items (
    request_item_id          INT            PRIMARY KEY,
    request_id               INT            NOT NULL,
    food_id                  INT            NOT NULL,
    quantity_kg              DECIMAL(10, 3) NOT NULL CHECK (quantity_kg > 0),
    CONSTRAINT fk_request_items_request
        FOREIGN KEY (request_id) REFERENCES requests (request_id),
    CONSTRAINT fk_request_items_food
        FOREIGN KEY (food_id) REFERENCES food_items (food_id)
);

-- VOLUNTEERS, SHIFTS & DELIVERIES TABLES


--  volunteers (4,000 rows)
CREATE TABLE volunteers (
    volunteer_id             INT            PRIMARY KEY,
    full_name                VARCHAR(150)   NOT NULL,
    org_id                   INT            NOT NULL,
    phone                    VARCHAR(30),
    vehicle_type             VARCHAR(50),
    joined_on                DATE           NOT NULL,
    CONSTRAINT fk_volunteers_org
        FOREIGN KEY (org_id) REFERENCES organizations (org_id)
);

-- shifts (30,088 rows)
CREATE TABLE shifts (
    shift_id                 INT            PRIMARY KEY,
    volunteer_id             INT            NOT NULL,
    shift_start              TIMESTAMP      NOT NULL,
    shift_end                TIMESTAMP      NOT NULL,
    role                     VARCHAR(50)    NOT NULL,
    CONSTRAINT fk_shifts_volunteer
        FOREIGN KEY (volunteer_id) REFERENCES volunteers (volunteer_id),
    CONSTRAINT chk_shift_times
        CHECK (shift_end > shift_start)
);

--  deliveries (19,201 rows)
CREATE TABLE deliveries (
    delivery_id              INT            PRIMARY KEY,
    donation_item_id         INT            NOT NULL,
    request_item_id          INT            NOT NULL,
    volunteer_id             INT            NOT NULL,
    picked_at                TIMESTAMP      NULL,
    delivered_at             TIMESTAMP      NULL,
    quantity_kg              DECIMAL(10, 3) NOT NULL CHECK (quantity_kg > 0),
    status                   VARCHAR(50)    NOT NULL,
    CONSTRAINT fk_deliveries_donation_item
        FOREIGN KEY (donation_item_id) REFERENCES donation_items (item_id),
    CONSTRAINT fk_deliveries_request_item
        FOREIGN KEY (request_item_id) REFERENCES request_items (request_item_id),
    CONSTRAINT fk_deliveries_volunteer
        FOREIGN KEY (volunteer_id) REFERENCES volunteers (volunteer_id),
    CONSTRAINT chk_delivery_times
        CHECK (picked_at IS NULL OR delivered_at IS NULL OR delivered_at >= picked_at)
);


--  INDEXES FOR FOREIGN KEYS & COMMON QUERY PATTERNS


CREATE INDEX idx_food_items_category         ON food_items (category_id);
CREATE INDEX idx_food_nutrients_nutrient     ON food_nutrients (nutrient_id);

CREATE INDEX idx_organizations_parent        ON organizations (parent_org_id);
CREATE INDEX idx_organizations_location      ON organizations (state, city);

CREATE INDEX idx_donors_location             ON donors (state, city);
CREATE INDEX idx_disaster_events_state       ON disaster_events (state, district);

CREATE INDEX idx_donations_donor             ON donations (donor_id);
CREATE INDEX idx_donations_status_date       ON donations (status, donated_at);

CREATE INDEX idx_donation_items_donation     ON donation_items (donation_id);
CREATE INDEX idx_donation_items_food         ON donation_items (food_id);
CREATE INDEX idx_donation_items_expiry       ON donation_items (expiry_at);

CREATE INDEX idx_requests_centre_org         ON requests (centre_org_id);
CREATE INDEX idx_requests_disaster           ON requests (disaster_id);
CREATE INDEX idx_requests_status_urgency     ON requests (status, urgency, needed_by);

CREATE INDEX idx_request_items_request       ON request_items (request_id);
CREATE INDEX idx_request_items_food          ON request_items (food_id);

CREATE INDEX idx_volunteers_org              ON volunteers (org_id);
CREATE INDEX idx_shifts_volunteer            ON shifts (volunteer_id, shift_start);

CREATE INDEX idx_deliveries_donation_item    ON deliveries (donation_item_id);
CREATE INDEX idx_deliveries_request_item     ON deliveries (request_item_id);
CREATE INDEX idx_deliveries_volunteer        ON deliveries (volunteer_id);
CREATE INDEX idx_deliveries_status           ON deliveries (status);
