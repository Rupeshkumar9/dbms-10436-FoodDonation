-- =============================================================================
-- Project:     Food Donation & Disaster Relief Management System (P08_FoodDonation)
-- File:        sql/02_load.sql
-- Student:     D Rupesh Kumar (ERP No.: 10436)
-- Faculty:     Mrunmay Sir
-- Engine:      PostgreSQL 18
-- Description: Loads all 14 CSV files in strict parent-before-child FK order
--              using relative paths (run psql from the repository root folder).
--              Dataset ZIP: https://github.com/Mrunmay07/sample-data-for-project-PostgreSQL-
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
