# Food Donation & Disaster Relief Management System (`P08_FoodDonation`)

**Student Name:** D Rupesh Kumar  
**ERP No.:** 10436  
**Faculty Guide:** Mrunmay Sir  
**Database Engine:** PostgreSQL 18 (`ngo_db`)  
**Repository:** [https://github.com/Rupeshkumar9/dbms-10436-FoodDonation](https://github.com/Rupeshkumar9/dbms-10436-FoodDonation)  
**Dataset ZIP Link:** [https://github.com/Mrunmay07/sample-data-for-project-PostgreSQL-](https://github.com/Mrunmay07/sample-data-for-project-PostgreSQL-)

---

## Project Overview

This database system models an end-to-end **NGO Food Donation & Disaster Relief Coordination Platform** across **14 normalized tables** containing **287,691 rows**. It manages multi-tier NGO hierarchies (`NGO -> region -> centre`), donor registries, perishable food inventories with nutritional profiles, disaster relief requests, volunteer shift scheduling, atomic dispatch allocation with row-level locking (`FOR UPDATE SKIP LOCKED`), and public impact reporting.

---

## How to Run on an Empty PostgreSQL Database

1. **Download & extract the dataset ZIP** from [sample-data-for-project-PostgreSQL-](https://github.com/Mrunmay07/sample-data-for-project-PostgreSQL-) into a local folder named `FoodDonationData/` inside the repository root (`dbms-10436-FoodDonation/FoodDonationData/*.csv`).
2. **Create an empty PostgreSQL database** (e.g., `ngo_db`):
   ```sql
   CREATE DATABASE ngo_db;
   ```
3. **Run the master script** from the repository root using `psql`:
   ```bash
   psql -U postgres -d ngo_db -f project.sql
   ```
   `project.sql` executes top-to-bottom idempotently in this exact order:
   1. **Schema** (14 tables, PK/FK/CHECK/UNIQUE constraints, sequences)
   2. **Load** (`\copy` in parent-before-child order + `ANALYZE`)
   3. **Views** (`v_open_requests`, `v_public_impact`, `public_readonly_role`)
   4. **Functions & Procedures** (`fn_haversine_km`, `fn_match_donations`, `sp_dispatch`, `sp_close_expired_donations`)
   5. **Triggers & Cursors** (`trg_deliveries_sync_status`, `trg_shifts_validate`, cursor allocation with savepoints)
   6. **Analytical Queries** (Q1–Q15 + object verification queries)
   7. **Transactions Demo** (Q25 concurrency & savepoint demos)
   8. **Indexes & EXPLAIN ANALYZE** (22 indexes + before/after query plans)
   9. **Final Verification Block** (prints row counts for all 14 tables)

*(Optional)* You can also execute the modular scripts individually in `sql/01_schema.sql` through `sql/08_indexes_explain.sql`.

---

## Repository Tour

```text
dbms-10436-FoodDonation/
├── README.md                        Project overview, credentials/setup guide, and repo tour
├── project.sql                      MASTER FILE: runs top-to-bottom on an empty database
├── sql/                             Modular SQL scripts split by component
│   ├── 01_schema.sql                CREATE TABLE, PK/FK/CHECK/UNIQUE constraints, sequences
│   ├── 02_load.sql                  \copy commands in dependency order + sequence sync + ANALYZE
│   ├── 03_queries.sql               All 25 numbered questions (Q1 to Q25)
│   ├── 04_views.sql                 Views (v_open_requests, v_public_impact) & read-only role
│   ├── 05_functions_procedures.sql  Haversine matching functions & dispatch/expiry procedures
│   ├── 06_triggers_cursors.sql      Status sync & shift validation triggers + cursor allocation
│   ├── 07_transactions_demo.sql     Two-session concurrency conflict/fix & SAVEPOINT scripts
│   └── 08_indexes_explain.sql       22 indexes & before/after EXPLAIN (ANALYZE, BUFFERS) plans
├── docs/
│   ├── report.docx                  Full 13-chapter project report (Word document)
│   └── er_diagram.png               pgAdmin 4 Entity-Relationship Diagram (14 tables)
├── screenshots/                     pgAdmin 4 query outputs, EXPLAIN plans, and concurrency captures
└── .gitignore                       Excludes local CSV data (FoodDonationData/) and scratch files
```
