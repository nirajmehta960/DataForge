-- Creates all 15 conformed dimensions in DF_DW and seeds the -1 unknown member on each.
USE DF_DW;
GO

IF OBJECT_ID(N'dw.dim_date', N'U') IS NULL
CREATE TABLE dw.dim_date (
    date_key      INT          NOT NULL PRIMARY KEY,  -- YYYYMMDD or -1
    full_date     DATE         NULL,
    [year]        INT          NULL,
    quarter       INT          NULL,
    quarter_name  VARCHAR(10)  NULL,
    [month]       INT          NULL,
    month_name    VARCHAR(15)  NULL,
    year_month    CHAR(7)      NULL,
    day_of_month  INT          NULL,
    day_of_week   INT          NULL,
    day_name      VARCHAR(15)  NULL,
    week_of_year  INT          NULL,
    is_weekend    BIT          NOT NULL DEFAULT 0,
    is_month_end  BIT          NOT NULL DEFAULT 0
);
GO

IF OBJECT_ID(N'dw.dim_item', N'U') IS NULL
CREATE TABLE dw.dim_item (
    item_key                 INT IDENTITY(1, 1) NOT NULL PRIMARY KEY,
    item_id                  INT                NOT NULL,
    item_code                VARCHAR(40)        NOT NULL,
    item_name                NVARCHAR(200)      NOT NULL,
    category_name            NVARCHAR(200)      NOT NULL,
    product_department_name  NVARCHAR(200)      NOT NULL,
    item_type                VARCHAR(40)        NOT NULL,
    make_buy_flag            VARCHAR(40)        NOT NULL,
    unit_of_measure          VARCHAR(40)        NOT NULL,
    list_price               DECIMAL(18, 2)     NULL,
    is_active                BIT                NOT NULL,
    effective_from           DATE               NOT NULL,
    effective_to             DATE               NOT NULL,
    is_current               BIT                NOT NULL
);
GO

-- SCD2 lookups: one version per (item_id, effective_from); facts seek on item_id + date range.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ux_dim_item_item_id_effective_from')
    CREATE UNIQUE INDEX ux_dim_item_item_id_effective_from
        ON dw.dim_item (item_id, effective_from) INCLUDE (effective_to);
GO

IF OBJECT_ID(N'dw.dim_supplier', N'U') IS NULL
CREATE TABLE dw.dim_supplier (
    supplier_key        INT IDENTITY(1, 1) NOT NULL PRIMARY KEY,
    supplier_id         INT                NOT NULL,
    supplier_code       VARCHAR(40)        NOT NULL,
    supplier_name       NVARCHAR(200)      NOT NULL,
    classification      VARCHAR(40)        NOT NULL,
    country_code        CHAR(2)            NOT NULL,
    payment_terms_days  INT                NOT NULL,
    status              VARCHAR(40)        NOT NULL,
    effective_from      DATE               NOT NULL,
    effective_to        DATE               NOT NULL,
    is_current          BIT                NOT NULL
);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ux_dim_supplier_supplier_id_effective_from')
    CREATE UNIQUE INDEX ux_dim_supplier_supplier_id_effective_from
        ON dw.dim_supplier (supplier_id, effective_from) INCLUDE (effective_to);
GO

IF OBJECT_ID(N'dw.dim_location', N'U') IS NULL
CREATE TABLE dw.dim_location (
    location_key   INT IDENTITY(1, 1) NOT NULL PRIMARY KEY,
    location_id    INT                NOT NULL UNIQUE,
    location_code  VARCHAR(40)        NOT NULL,
    location_name  NVARCHAR(200)      NOT NULL,
    location_type  VARCHAR(40)        NOT NULL,
    state_code     CHAR(2)            NOT NULL,
    region         VARCHAR(40)        NOT NULL
);
GO

IF OBJECT_ID(N'dw.dim_geography', N'U') IS NULL
CREATE TABLE dw.dim_geography (
    geography_key    INT IDENTITY(1, 1) NOT NULL PRIMARY KEY,
    state_code       CHAR(2)            NOT NULL UNIQUE,
    state_name       NVARCHAR(200)      NOT NULL,
    region           VARCHAR(40)        NOT NULL,
    serving_dc_code  VARCHAR(40)        NOT NULL,
    distance_miles   DECIMAL(18, 2)     NOT NULL
);
GO

IF OBJECT_ID(N'dw.dim_customer', N'U') IS NULL
CREATE TABLE dw.dim_customer (
    customer_key   INT IDENTITY(1, 1) NOT NULL PRIMARY KEY,
    customer_id    INT                NOT NULL UNIQUE,
    customer_code  VARCHAR(40)        NOT NULL,
    segment        VARCHAR(40)        NOT NULL,
    city           NVARCHAR(200)      NOT NULL,
    state_code     CHAR(2)            NOT NULL,
    postal_code    CHAR(5)            NOT NULL,
    region         VARCHAR(40)        NOT NULL
);
GO

IF OBJECT_ID(N'dw.dim_department', N'U') IS NULL
CREATE TABLE dw.dim_department (
    department_key   INT IDENTITY(1, 1) NOT NULL PRIMARY KEY,
    department_id    INT                NOT NULL UNIQUE,
    department_name  NVARCHAR(200)      NOT NULL
);
GO

IF OBJECT_ID(N'dw.dim_reason_code', N'U') IS NULL
CREATE TABLE dw.dim_reason_code (
    reason_code_key  INT IDENTITY(1, 1) NOT NULL PRIMARY KEY,
    reason_code      VARCHAR(40)        NOT NULL UNIQUE,
    description      NVARCHAR(200)      NOT NULL,
    reason_category  VARCHAR(40)        NOT NULL
);
GO

IF OBJECT_ID(N'dw.dim_ship_mode', N'U') IS NULL
CREATE TABLE dw.dim_ship_mode (
    ship_mode_key  INT IDENTITY(1, 1) NOT NULL PRIMARY KEY,
    ship_mode      VARCHAR(40)        NOT NULL UNIQUE,
    promised_days  INT                NOT NULL
);
GO

IF OBJECT_ID(N'dw.dim_order_profile', N'U') IS NULL
CREATE TABLE dw.dim_order_profile (
    order_profile_key  INT IDENTITY(1, 1) NOT NULL PRIMARY KEY,
    order_status       VARCHAR(40)        NOT NULL,
    payment_type       VARCHAR(40)        NOT NULL,
    is_closed_or_done  BIT                NOT NULL,
    CONSTRAINT uq_dim_order_profile UNIQUE (order_status, payment_type)
);
GO

IF OBJECT_ID(N'dw.dim_purchase_profile', N'U') IS NULL
CREATE TABLE dw.dim_purchase_profile (
    purchase_profile_key  INT         NOT NULL PRIMARY KEY,
    po_status             VARCHAR(40) NOT NULL UNIQUE,
    is_open               BIT         NOT NULL
);
GO

IF OBJECT_ID(N'dw.dim_movement_type', N'U') IS NULL
CREATE TABLE dw.dim_movement_type (
    movement_type_key   INT         NOT NULL PRIMARY KEY,
    movement_type_code  VARCHAR(40) NOT NULL UNIQUE,
    direction           VARCHAR(10) NOT NULL
);
GO

IF OBJECT_ID(N'dw.dim_expense_category', N'U') IS NULL
CREATE TABLE dw.dim_expense_category (
    expense_category_key  INT         NOT NULL PRIMARY KEY,
    expense_category      VARCHAR(40) NOT NULL UNIQUE
);
GO

IF OBJECT_ID(N'dw.dim_budget_type', N'U') IS NULL
CREATE TABLE dw.dim_budget_type (
    budget_type_key  INT         NOT NULL PRIMARY KEY,
    budget_type      VARCHAR(40) NOT NULL UNIQUE
);
GO

IF OBJECT_ID(N'dw.dim_ageing_bucket', N'U') IS NULL
CREATE TABLE dw.dim_ageing_bucket (
    ageing_bucket_key  INT         NOT NULL PRIMARY KEY,
    bucket_name        VARCHAR(30) NOT NULL UNIQUE,
    min_days_past_due  INT         NOT NULL,
    max_days_past_due  INT         NULL,
    sort_order         INT         NOT NULL
);
GO

-- Seed unknown (-1) member rows on every dimension (idempotent)
IF NOT EXISTS (SELECT 1 FROM dw.dim_date WHERE date_key = -1)
    INSERT INTO dw.dim_date (date_key, is_weekend, is_month_end) VALUES (-1, 0, 0);

IF NOT EXISTS (SELECT 1 FROM dw.dim_item WHERE item_key = -1)
BEGIN
    SET IDENTITY_INSERT dw.dim_item ON;
    INSERT INTO dw.dim_item (item_key, item_id, item_code, item_name, category_name, product_department_name, item_type, make_buy_flag, unit_of_measure, list_price, is_active, effective_from, effective_to, is_current)
    VALUES (-1, -1, 'UNKNOWN', N'Unknown Item', N'Unknown', N'Unknown', 'UNKNOWN', 'UNK', 'EA', NULL, 0, '1900-01-01', '9999-12-31', 1);
    SET IDENTITY_INSERT dw.dim_item OFF;
END;

IF NOT EXISTS (SELECT 1 FROM dw.dim_supplier WHERE supplier_key = -1)
BEGIN
    SET IDENTITY_INSERT dw.dim_supplier ON;
    INSERT INTO dw.dim_supplier (supplier_key, supplier_id, supplier_code, supplier_name, classification, country_code, payment_terms_days, status, effective_from, effective_to, is_current)
    VALUES (-1, -1, 'UNKNOWN', N'Unknown Supplier', 'UNKNOWN', 'XX', 0, 'UNKNOWN', '1900-01-01', '9999-12-31', 1);
    SET IDENTITY_INSERT dw.dim_supplier OFF;
END;

IF NOT EXISTS (SELECT 1 FROM dw.dim_location WHERE location_key = -1)
BEGIN
    SET IDENTITY_INSERT dw.dim_location ON;
    INSERT INTO dw.dim_location (location_key, location_id, location_code, location_name, location_type, state_code, region)
    VALUES (-1, -1, 'UNKNOWN', N'Unknown Location', 'UNKNOWN', 'XX', 'UNKNOWN');
    SET IDENTITY_INSERT dw.dim_location OFF;
END;

IF NOT EXISTS (SELECT 1 FROM dw.dim_geography WHERE geography_key = -1)
BEGIN
    SET IDENTITY_INSERT dw.dim_geography ON;
    INSERT INTO dw.dim_geography (geography_key, state_code, state_name, region, serving_dc_code, distance_miles)
    VALUES (-1, 'XX', N'Unknown State', 'UNKNOWN', 'UNKNOWN', 0.00);
    SET IDENTITY_INSERT dw.dim_geography OFF;
END;

IF NOT EXISTS (SELECT 1 FROM dw.dim_customer WHERE customer_key = -1)
BEGIN
    SET IDENTITY_INSERT dw.dim_customer ON;
    INSERT INTO dw.dim_customer (customer_key, customer_id, customer_code, segment, city, state_code, postal_code, region)
    VALUES (-1, -1, 'UNKNOWN', 'UNKNOWN', N'Unknown', 'XX', '00000', 'UNKNOWN');
    SET IDENTITY_INSERT dw.dim_customer OFF;
END;

IF NOT EXISTS (SELECT 1 FROM dw.dim_department WHERE department_key = -1)
BEGIN
    SET IDENTITY_INSERT dw.dim_department ON;
    INSERT INTO dw.dim_department (department_key, department_id, department_name)
    VALUES (-1, -1, N'Unknown');
    SET IDENTITY_INSERT dw.dim_department OFF;
END;

IF NOT EXISTS (SELECT 1 FROM dw.dim_reason_code WHERE reason_code_key = -1)
BEGIN
    SET IDENTITY_INSERT dw.dim_reason_code ON;
    INSERT INTO dw.dim_reason_code (reason_code_key, reason_code, description, reason_category)
    VALUES (-1, 'NONE', N'No Delay / No Rejection', 'NONE');
    SET IDENTITY_INSERT dw.dim_reason_code OFF;
END;

IF NOT EXISTS (SELECT 1 FROM dw.dim_ship_mode WHERE ship_mode_key = -1)
BEGIN
    SET IDENTITY_INSERT dw.dim_ship_mode ON;
    INSERT INTO dw.dim_ship_mode (ship_mode_key, ship_mode, promised_days)
    VALUES (-1, 'UNKNOWN', 0);
    SET IDENTITY_INSERT dw.dim_ship_mode OFF;
END;

IF NOT EXISTS (SELECT 1 FROM dw.dim_order_profile WHERE order_profile_key = -1)
BEGIN
    SET IDENTITY_INSERT dw.dim_order_profile ON;
    INSERT INTO dw.dim_order_profile (order_profile_key, order_status, payment_type, is_closed_or_done)
    VALUES (-1, 'UNKNOWN', 'UNKNOWN', 0);
    SET IDENTITY_INSERT dw.dim_order_profile OFF;
END;

IF NOT EXISTS (SELECT 1 FROM dw.dim_purchase_profile WHERE purchase_profile_key = -1)
    INSERT INTO dw.dim_purchase_profile VALUES (-1, 'UNKNOWN', 0);

IF NOT EXISTS (SELECT 1 FROM dw.dim_movement_type WHERE movement_type_key = -1)
    INSERT INTO dw.dim_movement_type VALUES (-1, 'UNKNOWN', 'NONE');

IF NOT EXISTS (SELECT 1 FROM dw.dim_expense_category WHERE expense_category_key = -1)
    INSERT INTO dw.dim_expense_category VALUES (-1, 'UNKNOWN');

IF NOT EXISTS (SELECT 1 FROM dw.dim_budget_type WHERE budget_type_key = -1)
    INSERT INTO dw.dim_budget_type VALUES (-1, 'UNKNOWN');

IF NOT EXISTS (SELECT 1 FROM dw.dim_ageing_bucket WHERE ageing_bucket_key = -1)
    INSERT INTO dw.dim_ageing_bucket VALUES (-1, 'Unknown', -1, -1, 99);
GO
