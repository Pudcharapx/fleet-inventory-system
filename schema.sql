-- =====================================================================
-- Fleet Maintenance & Parts Inventory System — Database Schema (v2)
-- Target: PostgreSQL 17
--
-- Conventions
--   * snake_case, lowercase, plural table names
--   * every PK:  id integer GENERATED ALWAYS AS IDENTITY
--   * every FK:  <singular_table>_id
--   * named constraints: pk_ / uq_ / ck_ / fk_ / ix_ + table + meaning
--   * timestamps are timestamptz, set by the database
--
-- Note: once the backend is set up, the real tables are created by
-- SQLAlchemy models + Alembic migrations. This file is the design reference.
-- =====================================================================


-- ---------------------------------------------------------------------
-- users
-- ---------------------------------------------------------------------
CREATE TABLE users (
  id             integer      GENERATED ALWAYS AS IDENTITY,
  email          varchar(254) NOT NULL,          -- 254 = max length of an email address
  password_hash  varchar(255) NOT NULL,          -- never store the plain password
  first_name     varchar(100) NOT NULL,
  last_name      varchar(100) NOT NULL,
  role           varchar(20)  NOT NULL,
  is_active      boolean      NOT NULL DEFAULT true,  -- deactivate instead of delete (keeps audit history)
  created_at     timestamptz  NOT NULL DEFAULT now(),
  updated_at     timestamptz  NOT NULL DEFAULT now(),

  CONSTRAINT pk_users             PRIMARY KEY (id),
  CONSTRAINT uq_users_email       UNIQUE (email),
  -- store emails in lowercase so "A@x.com" and "a@x.com" can't both exist
  CONSTRAINT ck_users_email_lower CHECK (email = lower(email)),
  CONSTRAINT ck_users_role        CHECK (role IN ('admin', 'warehouse', 'technician'))
);


-- ---------------------------------------------------------------------
-- vehicles
-- ---------------------------------------------------------------------
CREATE TABLE vehicles (
  id             integer      GENERATED ALWAYS AS IDENTITY,
  vin            varchar(17)  NOT NULL,
  license_plate  varchar(20),
  vehicle_type   varchar(50)  NOT NULL,          -- e.g. ambulance, armored_vehicle
  odometer_km    integer      NOT NULL DEFAULT 0,  -- latest known reading
  status         varchar(20)  NOT NULL DEFAULT 'active',
  created_at     timestamptz  NOT NULL DEFAULT now(),
  updated_at     timestamptz  NOT NULL DEFAULT now(),

  CONSTRAINT pk_vehicles                PRIMARY KEY (id),
  CONSTRAINT uq_vehicles_vin            UNIQUE (vin),
  CONSTRAINT uq_vehicles_license_plate  UNIQUE (license_plate),  -- NULLs are allowed and don't clash
  CONSTRAINT ck_vehicles_vin_length     CHECK (char_length(vin) = 17),  -- modern VINs are 17 characters
  CONSTRAINT ck_vehicles_odometer       CHECK (odometer_km >= 0),
  -- 'retired' = soft delete: the vehicle and its repair history stay in the database
  CONSTRAINT ck_vehicles_status         CHECK (status IN ('active', 'in_maintenance', 'retired'))
);


-- ---------------------------------------------------------------------
-- parts
-- ---------------------------------------------------------------------
CREATE TABLE parts (
  id                integer       GENERATED ALWAYS AS IDENTITY,
  sku               varchar(50)   NOT NULL,
  name              varchar(200)  NOT NULL,
  description       text,
  -- Cached current stock. The source of truth is stock_transactions (the ledger);
  -- this column and the ledger must always change in the SAME database transaction.
  quantity_on_hand  integer       NOT NULL DEFAULT 0,
  reorder_point     integer       NOT NULL DEFAULT 0,
  unit_cost         numeric(10,2) NOT NULL,
  created_at        timestamptz   NOT NULL DEFAULT now(),
  updated_at        timestamptz   NOT NULL DEFAULT now(),

  CONSTRAINT pk_parts                       PRIMARY KEY (id),
  CONSTRAINT uq_parts_sku                   UNIQUE (sku),
  -- last line of defence against negative stock (week 6)
  CONSTRAINT ck_parts_qty_non_negative      CHECK (quantity_on_hand >= 0),
  CONSTRAINT ck_parts_reorder_non_negative  CHECK (reorder_point >= 0),
  CONSTRAINT ck_parts_cost_non_negative     CHECK (unit_cost >= 0)
);


-- ---------------------------------------------------------------------
-- work_orders
-- Decision C: labor cost lives here. Total cost is NOT stored, it is
--   calculated: labor_cost + SUM(work_order_parts.quantity * unit_cost)
-- Decision D: odometer_km = reading at the time of service, so the
--   vehicle's repair history shows mileage per repair.
-- ---------------------------------------------------------------------
CREATE TABLE work_orders (
  id             integer       GENERATED ALWAYS AS IDENTITY,
  vehicle_id     integer       NOT NULL,
  created_by     integer       NOT NULL,          -- technician who opened it
  description    text          NOT NULL,
  status         varchar(20)   NOT NULL DEFAULT 'open',
  odometer_km    integer,
  labor_cost     numeric(10,2) NOT NULL DEFAULT 0,
  created_at     timestamptz   NOT NULL DEFAULT now(),  -- = opened at
  completed_at   timestamptz,
  updated_at     timestamptz   NOT NULL DEFAULT now(),

  CONSTRAINT pk_work_orders             PRIMARY KEY (id),
  CONSTRAINT fk_work_orders_vehicle     FOREIGN KEY (vehicle_id) REFERENCES vehicles (id),
  CONSTRAINT fk_work_orders_created_by  FOREIGN KEY (created_by) REFERENCES users (id),
  CONSTRAINT ck_work_orders_status      CHECK (status IN ('open', 'in_progress', 'completed')),
  CONSTRAINT ck_work_orders_odometer    CHECK (odometer_km >= 0),
  CONSTRAINT ck_work_orders_labor_cost  CHECK (labor_cost >= 0),
  -- completed  <=>  completed_at is set (they can never disagree)
  CONSTRAINT ck_work_orders_completed   CHECK ((status = 'completed') = (completed_at IS NOT NULL)),
  CONSTRAINT ck_work_orders_dates       CHECK (completed_at IS NULL OR completed_at >= created_at)
);


-- ---------------------------------------------------------------------
-- work_order_parts
-- Decision B: one row per issue (own id), not one row per part.
--   Issuing brake pads twice on the same work order = 2 rows,
--   each matching one OUT row in stock_transactions.
-- ---------------------------------------------------------------------
CREATE TABLE work_order_parts (
  id             integer       GENERATED ALWAYS AS IDENTITY,
  work_order_id  integer       NOT NULL,
  part_id        integer       NOT NULL,
  quantity       integer       NOT NULL,
  unit_cost      numeric(10,2) NOT NULL,  -- snapshot of parts.unit_cost at issue time
  created_at     timestamptz   NOT NULL DEFAULT now(),

  CONSTRAINT pk_work_order_parts             PRIMARY KEY (id),
  CONSTRAINT fk_work_order_parts_work_order  FOREIGN KEY (work_order_id) REFERENCES work_orders (id),
  CONSTRAINT fk_work_order_parts_part        FOREIGN KEY (part_id) REFERENCES parts (id),
  CONSTRAINT ck_work_order_parts_quantity    CHECK (quantity > 0),
  CONSTRAINT ck_work_order_parts_unit_cost   CHECK (unit_cost >= 0)
);


-- ---------------------------------------------------------------------
-- stock_transactions  (the ledger / audit log — append-only:
--   rows are only ever INSERTed, never UPDATEd or DELETEd.
--   A mistake is fixed with a new ADJUST row.)
-- Decision A: balance_after records quantity_on_hand right after this
--   movement, so the history can be checked line by line.
-- ---------------------------------------------------------------------
CREATE TABLE stock_transactions (
  id                integer      GENERATED ALWAYS AS IDENTITY,
  part_id           integer      NOT NULL,
  transaction_type  varchar(10)  NOT NULL,
  quantity_change   integer      NOT NULL,   -- +in / -out
  balance_after     integer      NOT NULL,
  work_order_id     integer,                 -- set when parts are issued to a work order
  user_id           integer      NOT NULL,   -- who made the movement
  note              text,
  created_at        timestamptz  NOT NULL DEFAULT now(),

  CONSTRAINT pk_stock_transactions             PRIMARY KEY (id),
  CONSTRAINT fk_stock_transactions_part        FOREIGN KEY (part_id) REFERENCES parts (id),
  CONSTRAINT fk_stock_transactions_work_order  FOREIGN KEY (work_order_id) REFERENCES work_orders (id),
  CONSTRAINT fk_stock_transactions_user        FOREIGN KEY (user_id) REFERENCES users (id),
  CONSTRAINT ck_stock_transactions_type        CHECK (transaction_type IN ('IN', 'OUT', 'ADJUST')),
  -- the sign must match the type
  CONSTRAINT ck_stock_transactions_sign        CHECK (
       (transaction_type = 'IN'     AND quantity_change > 0)
    OR (transaction_type = 'OUT'    AND quantity_change < 0)
    OR (transaction_type = 'ADJUST' AND quantity_change <> 0)
  ),
  CONSTRAINT ck_stock_transactions_balance     CHECK (balance_after >= 0)
);


-- ---------------------------------------------------------------------
-- Indexes
-- PostgreSQL does NOT index foreign key columns automatically.
-- These cover the lookups the app will do most.
-- ---------------------------------------------------------------------
CREATE INDEX ix_work_orders_vehicle_id           ON work_orders (vehicle_id);
CREATE INDEX ix_work_orders_status               ON work_orders (status);
CREATE INDEX ix_work_order_parts_work_order_id   ON work_order_parts (work_order_id);
CREATE INDEX ix_stock_transactions_part_created  ON stock_transactions (part_id, created_at);
CREATE INDEX ix_stock_transactions_work_order_id ON stock_transactions (work_order_id);
