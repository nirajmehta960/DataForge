-- Creates all 18 fact tables in DF_DW matching kpi_dictionary.csv (all 51 KPIs).
USE DF_DW;
GO

-- === Order-to-cash ===
IF OBJECT_ID(N'dw.fact_sales_order_line', N'U') IS NULL
CREATE TABLE dw.fact_sales_order_line (
    order_line_id           INT            NOT NULL PRIMARY KEY,
    order_id                INT            NOT NULL,
    order_number            VARCHAR(40)    NOT NULL,
    order_date_key          INT            NOT NULL REFERENCES dw.dim_date(date_key),
    ship_date_key           INT            NOT NULL REFERENCES dw.dim_date(date_key),
    item_key                INT            NOT NULL REFERENCES dw.dim_item(item_key),
    customer_key            INT            NOT NULL REFERENCES dw.dim_customer(customer_key),
    geography_key           INT            NOT NULL REFERENCES dw.dim_geography(geography_key),
    ship_from_location_key  INT            NOT NULL REFERENCES dw.dim_location(location_key),
    ship_mode_key           INT            NOT NULL REFERENCES dw.dim_ship_mode(ship_mode_key),
    order_profile_key       INT            NOT NULL REFERENCES dw.dim_order_profile(order_profile_key),
    quantity                DECIMAL(18, 3) NOT NULL,
    unit_price              DECIMAL(18, 2) NOT NULL,
    gross_amount            DECIMAL(18, 2) NOT NULL,
    discount_amount         DECIMAL(18, 2) NOT NULL,
    net_amount              DECIMAL(18, 2) NOT NULL,
    cogs_amount             DECIMAL(18, 2) NOT NULL,
    gross_profit            DECIMAL(18, 2) NOT NULL,
    is_revenue_recognised   BIT            NOT NULL,
    is_canceled             BIT            NOT NULL,
    is_suspected_fraud      BIT            NOT NULL
);
GO

IF OBJECT_ID(N'dw.fact_shipment', N'U') IS NULL
CREATE TABLE dw.fact_shipment (
    shipment_id             INT            NOT NULL PRIMARY KEY,
    order_id                INT            NOT NULL UNIQUE,
    order_number            VARCHAR(40)    NOT NULL,
    order_date_key          INT            NOT NULL REFERENCES dw.dim_date(date_key),
    ship_date_key           INT            NOT NULL REFERENCES dw.dim_date(date_key),
    customer_key            INT            NOT NULL REFERENCES dw.dim_customer(customer_key),
    geography_key           INT            NOT NULL REFERENCES dw.dim_geography(geography_key),
    ship_from_location_key  INT            NOT NULL REFERENCES dw.dim_location(location_key),
    ship_mode_key           INT            NOT NULL REFERENCES dw.dim_ship_mode(ship_mode_key),
    order_profile_key       INT            NOT NULL REFERENCES dw.dim_order_profile(order_profile_key),
    shipped_quantity        DECIMAL(18, 3) NOT NULL,
    scheduled_ship_days     INT            NOT NULL,
    actual_ship_days        INT            NOT NULL,
    ship_days_variance      INT            NOT NULL,
    delivery_status         VARCHAR(40)    NOT NULL,
    freight_cost            DECIMAL(18, 2) NOT NULL,
    is_fulfilled            BIT            NOT NULL,
    is_late                 BIT            NOT NULL,
    is_on_time              BIT            NOT NULL,
    is_advance              BIT            NOT NULL
);
GO

IF OBJECT_ID(N'dw.fact_customer_invoice', N'U') IS NULL
CREATE TABLE dw.fact_customer_invoice (
    customer_invoice_id  INT            NOT NULL PRIMARY KEY,
    invoice_number       VARCHAR(40)    NOT NULL,
    shipment_id          INT            NOT NULL,
    invoice_date_key     INT            NOT NULL REFERENCES dw.dim_date(date_key),
    due_date_key         INT            NOT NULL REFERENCES dw.dim_date(date_key),
    customer_key         INT            NOT NULL REFERENCES dw.dim_customer(customer_key),
    geography_key        INT            NOT NULL REFERENCES dw.dim_geography(geography_key),
    invoice_amount       DECIMAL(18, 2) NOT NULL,
    terms_days           INT            NOT NULL,
    is_paid              BIT            NOT NULL
);
GO

IF OBJECT_ID(N'dw.fact_customer_receipt', N'U') IS NULL
CREATE TABLE dw.fact_customer_receipt (
    customer_receipt_id  INT            NOT NULL PRIMARY KEY,
    customer_invoice_id  INT            NOT NULL,
    receipt_date_key     INT            NOT NULL REFERENCES dw.dim_date(date_key),
    customer_key         INT            NOT NULL REFERENCES dw.dim_customer(customer_key),
    geography_key        INT            NOT NULL REFERENCES dw.dim_geography(geography_key),
    receipt_amount       DECIMAL(18, 2) NOT NULL,
    days_to_pay          INT            NOT NULL,
    days_past_due        INT            NOT NULL,
    is_late_payment      BIT            NOT NULL
);
GO

-- === Procure-to-pay ===
IF OBJECT_ID(N'dw.fact_purchase_order', N'U') IS NULL
CREATE TABLE dw.fact_purchase_order (
    po_key                INT            NOT NULL PRIMARY KEY,  -- = po_id
    po_number             VARCHAR(40)    NOT NULL,
    po_date               DATE           NOT NULL,
    po_date_key           INT            NOT NULL REFERENCES dw.dim_date(date_key),
    expected_date_key     INT            NOT NULL REFERENCES dw.dim_date(date_key),
    supplier_key          INT            NOT NULL REFERENCES dw.dim_supplier(supplier_key),
    location_key          INT            NOT NULL REFERENCES dw.dim_location(location_key),
    purchase_profile_key  INT            NOT NULL REFERENCES dw.dim_purchase_profile(purchase_profile_key),
    ordered_value         DECIMAL(18, 2) NOT NULL,
    expedite_cost         DECIMAL(18, 2) NOT NULL,
    is_expedited          BIT            NOT NULL
);
GO

IF OBJECT_ID(N'dw.fact_purchase_order_line', N'U') IS NULL
CREATE TABLE dw.fact_purchase_order_line (
    po_line_id            INT            NOT NULL PRIMARY KEY,
    po_id                 INT            NOT NULL,
    po_number             VARCHAR(40)    NOT NULL,
    po_date_key           INT            NOT NULL REFERENCES dw.dim_date(date_key),
    supplier_key          INT            NOT NULL REFERENCES dw.dim_supplier(supplier_key),
    item_key              INT            NOT NULL REFERENCES dw.dim_item(item_key),
    location_key          INT            NOT NULL REFERENCES dw.dim_location(location_key),
    purchase_profile_key  INT            NOT NULL REFERENCES dw.dim_purchase_profile(purchase_profile_key),
    ordered_quantity      DECIMAL(18, 3) NOT NULL,
    canceled_quantity     DECIMAL(18, 3) NOT NULL,
    unit_price            DECIMAL(18, 4) NOT NULL,
    ordered_amount        DECIMAL(18, 2) NOT NULL
);
GO

IF OBJECT_ID(N'dw.fact_procure_to_pay', N'U') IS NULL
CREATE TABLE dw.fact_procure_to_pay (
    po_line_id            INT            NOT NULL PRIMARY KEY,
    po_date_key           INT            NOT NULL REFERENCES dw.dim_date(date_key),
    supplier_key          INT            NOT NULL REFERENCES dw.dim_supplier(supplier_key),
    item_key              INT            NOT NULL REFERENCES dw.dim_item(item_key),
    location_key          INT            NOT NULL REFERENCES dw.dim_location(location_key),
    purchase_profile_key  INT            NOT NULL REFERENCES dw.dim_purchase_profile(purchase_profile_key),
    ordered_quantity      DECIMAL(18, 3) NOT NULL,
    canceled_quantity     DECIMAL(18, 3) NOT NULL,
    accepted_quantity     DECIMAL(18, 3) NOT NULL,
    invoiced_quantity     DECIMAL(18, 3) NOT NULL,
    ordered_value         DECIMAL(18, 2) NOT NULL,
    invoiced_value        DECIMAL(18, 2) NOT NULL,
    committed_value       DECIMAL(18, 2) NOT NULL
);
GO

IF OBJECT_ID(N'dw.fact_goods_receipt_line', N'U') IS NULL
CREATE TABLE dw.fact_goods_receipt_line (
    receipt_line_id       INT            NOT NULL PRIMARY KEY,
    receipt_id            INT            NOT NULL,
    po_line_id            INT            NOT NULL,
    receipt_date_key      INT            NOT NULL REFERENCES dw.dim_date(date_key),
    supplier_key          INT            NOT NULL REFERENCES dw.dim_supplier(supplier_key),
    item_key              INT            NOT NULL REFERENCES dw.dim_item(item_key),
    location_key          INT            NOT NULL REFERENCES dw.dim_location(location_key),
    reason_code_key       INT            NOT NULL REFERENCES dw.dim_reason_code(reason_code_key),
    received_quantity     DECIMAL(18, 3) NOT NULL,
    accepted_quantity     DECIMAL(18, 3) NOT NULL,
    rejected_quantity     DECIMAL(18, 3) NOT NULL,
    lead_time_days        INT            NOT NULL,
    days_late_vs_expected INT            NOT NULL,
    is_on_time            BIT            NOT NULL
);
GO

IF OBJECT_ID(N'dw.fact_supplier_invoice_line', N'U') IS NULL
CREATE TABLE dw.fact_supplier_invoice_line (
    supplier_invoice_line_id  INT            NOT NULL PRIMARY KEY,
    supplier_invoice_id       INT            NOT NULL,
    supplier_invoice_number   VARCHAR(40)    NOT NULL,
    po_line_id                INT            NOT NULL,
    invoice_date_key          INT            NOT NULL REFERENCES dw.dim_date(date_key),
    supplier_key              INT            NOT NULL REFERENCES dw.dim_supplier(supplier_key),
    item_key                  INT            NOT NULL REFERENCES dw.dim_item(item_key),
    location_key              INT            NOT NULL REFERENCES dw.dim_location(location_key),
    invoiced_quantity         DECIMAL(18, 3) NOT NULL,
    invoiced_unit_price       DECIMAL(18, 4) NOT NULL,
    line_amount               DECIMAL(18, 2) NOT NULL,
    po_unit_price             DECIMAL(18, 4) NOT NULL,
    accepted_qty_total        DECIMAL(18, 3) NOT NULL,
    price_variance_amount     DECIMAL(18, 2) NOT NULL,
    quantity_variance_amount  DECIMAL(18, 2) NOT NULL,
    is_duplicate_invoice      BIT            NOT NULL,
    match_status              VARCHAR(30)    NOT NULL
);
GO

IF OBJECT_ID(N'dw.fact_supplier_payment', N'U') IS NULL
CREATE TABLE dw.fact_supplier_payment (
    supplier_payment_id  INT            NOT NULL PRIMARY KEY,
    supplier_invoice_id  INT            NOT NULL,
    payment_date_key     INT            NOT NULL REFERENCES dw.dim_date(date_key),
    supplier_key         INT            NOT NULL REFERENCES dw.dim_supplier(supplier_key),
    payment_amount       DECIMAL(18, 2) NOT NULL,
    days_to_pay          INT            NOT NULL,
    days_past_due        INT            NOT NULL,
    is_late_payment      BIT            NOT NULL
);
GO

-- === Inventory and Manufacturing ===
IF OBJECT_ID(N'dw.fact_inventory_movement', N'U') IS NULL
CREATE TABLE dw.fact_inventory_movement (
    transaction_id      INT            NOT NULL PRIMARY KEY,
    movement_date_key   INT            NOT NULL REFERENCES dw.dim_date(date_key),
    item_key            INT            NOT NULL REFERENCES dw.dim_item(item_key),
    location_key        INT            NOT NULL REFERENCES dw.dim_location(location_key),
    movement_type_key   INT            NOT NULL REFERENCES dw.dim_movement_type(movement_type_key),
    movement_type_code  VARCHAR(40)    NOT NULL,
    quantity            DECIMAL(18, 3) NOT NULL,
    unit_cost           DECIMAL(18, 4) NOT NULL,
    movement_value      DECIMAL(18, 2) NOT NULL,
    average_cost_after  DECIMAL(18, 4) NOT NULL
);
GO

IF OBJECT_ID(N'dw.fact_inventory_daily', N'U') IS NULL
CREATE TABLE dw.fact_inventory_daily (
    date_key                  INT            NOT NULL REFERENCES dw.dim_date(date_key),
    item_key                  INT            NOT NULL REFERENCES dw.dim_item(item_key),
    location_key              INT            NOT NULL REFERENCES dw.dim_location(location_key),
    closing_quantity          DECIMAL(18, 3) NOT NULL,
    closing_value             DECIMAL(18, 2) NOT NULL,
    reorder_point             DECIMAL(18, 3) NOT NULL,
    days_since_last_movement  INT            NOT NULL,
    is_stockout               BIT            NOT NULL,
    is_below_reorder_point    BIT            NOT NULL,
    CONSTRAINT pk_fact_inventory_daily PRIMARY KEY (date_key, item_key, location_key)
);
GO

IF OBJECT_ID(N'dw.fact_stock_transfer', N'U') IS NULL
CREATE TABLE dw.fact_stock_transfer (
    transfer_id         INT            NOT NULL PRIMARY KEY,
    transfer_number     VARCHAR(40)    NOT NULL,
    ship_date_key       INT            NOT NULL REFERENCES dw.dim_date(date_key),
    receipt_date_key    INT            NOT NULL REFERENCES dw.dim_date(date_key),
    item_key            INT            NOT NULL REFERENCES dw.dim_item(item_key),
    from_location_key   INT            NOT NULL REFERENCES dw.dim_location(location_key),
    to_location_key     INT            NOT NULL REFERENCES dw.dim_location(location_key),
    quantity            DECIMAL(18, 3) NOT NULL,
    transit_days        INT            NULL,
    expedite_cost       DECIMAL(18, 2) NOT NULL,
    is_expedited        BIT            NOT NULL
);
GO

IF OBJECT_ID(N'dw.fact_production_order', N'U') IS NULL
CREATE TABLE dw.fact_production_order (
    production_order_id      INT            NOT NULL PRIMARY KEY,
    production_order_number  VARCHAR(40)    NOT NULL,
    planned_start_date_key   INT            NOT NULL REFERENCES dw.dim_date(date_key),
    completion_date_key      INT            NOT NULL REFERENCES dw.dim_date(date_key),
    item_key                 INT            NOT NULL REFERENCES dw.dim_item(item_key),
    location_key             INT            NOT NULL REFERENCES dw.dim_location(location_key),
    reason_code_key          INT            NOT NULL REFERENCES dw.dim_reason_code(reason_code_key),
    delay_supplier_key       INT            NOT NULL REFERENCES dw.dim_supplier(supplier_key),
    delayed_by_po_line_id    INT            NULL,
    status                   VARCHAR(40)    NOT NULL,
    delay_reason_code        VARCHAR(40)    NULL,
    planned_quantity         DECIMAL(18, 3) NOT NULL,
    good_quantity            DECIMAL(18, 3) NOT NULL,
    scrap_quantity           DECIMAL(18, 3) NOT NULL,
    scrap_value              DECIMAL(18, 2) NOT NULL,
    delay_days               INT            NOT NULL
);
GO

IF OBJECT_ID(N'dw.fact_production_issue', N'U') IS NULL
CREATE TABLE dw.fact_production_issue (
    production_issue_id  INT            NOT NULL PRIMARY KEY,
    production_order_id  INT            NOT NULL,
    issue_date_key       INT            NOT NULL REFERENCES dw.dim_date(date_key),
    product_item_key     INT            NOT NULL REFERENCES dw.dim_item(item_key),
    component_item_key   INT            NOT NULL REFERENCES dw.dim_item(item_key),
    location_key         INT            NOT NULL REFERENCES dw.dim_location(location_key),
    issued_quantity      DECIMAL(18, 3) NOT NULL,
    issue_value          DECIMAL(18, 2) NOT NULL
);
GO

-- === Finance and Planning ===
IF OBJECT_ID(N'dw.fact_open_item_monthly', N'U') IS NULL
CREATE TABLE dw.fact_open_item_monthly (
    month_end_date_key  INT            NOT NULL REFERENCES dw.dim_date(date_key),
    item_class          CHAR(2)        NOT NULL,  -- 'AP' or 'AR'
    invoice_id          INT            NOT NULL,
    supplier_key        INT            NOT NULL REFERENCES dw.dim_supplier(supplier_key),
    customer_key        INT            NOT NULL REFERENCES dw.dim_customer(customer_key),
    geography_key       INT            NOT NULL REFERENCES dw.dim_geography(geography_key),
    ageing_bucket_key   INT            NOT NULL REFERENCES dw.dim_ageing_bucket(ageing_bucket_key),
    days_past_due       INT            NOT NULL,
    open_amount         DECIMAL(18, 2) NOT NULL,
    CONSTRAINT pk_fact_open_item_monthly PRIMARY KEY (month_end_date_key, item_class, invoice_id)
);
GO

IF OBJECT_ID(N'dw.fact_budget', N'U') IS NULL
CREATE TABLE dw.fact_budget (
    budget_id        INT            NOT NULL PRIMARY KEY,
    budget_date_key  INT            NOT NULL REFERENCES dw.dim_date(date_key),
    department_key   INT            NOT NULL REFERENCES dw.dim_department(department_key),
    budget_type_key  INT            NOT NULL REFERENCES dw.dim_budget_type(budget_type_key),
    budget_type      VARCHAR(40)    NOT NULL,
    budget_amount    DECIMAL(18, 2) NOT NULL
);
GO

IF OBJECT_ID(N'dw.fact_operating_expense', N'U') IS NULL
CREATE TABLE dw.fact_operating_expense (
    expense_id            INT            NOT NULL PRIMARY KEY,
    expense_date_key      INT            NOT NULL REFERENCES dw.dim_date(date_key),
    department_key        INT            NOT NULL REFERENCES dw.dim_department(department_key),
    expense_category_key  INT            NOT NULL REFERENCES dw.dim_expense_category(expense_category_key),
    expense_category      VARCHAR(40)    NOT NULL,
    expense_amount        DECIMAL(18, 2) NOT NULL
);
GO

-- Practical analytical indexes (idempotent)
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_fact_sol_ship_date' AND object_id = OBJECT_ID(N'dw.fact_sales_order_line'))
    CREATE INDEX ix_fact_sol_ship_date ON dw.fact_sales_order_line (ship_date_key, item_key);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_fact_inv_mov_date' AND object_id = OBJECT_ID(N'dw.fact_inventory_movement'))
    CREATE INDEX ix_fact_inv_mov_date ON dw.fact_inventory_movement (movement_date_key, movement_type_code);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_fact_sil_inv_date' AND object_id = OBJECT_ID(N'dw.fact_supplier_invoice_line'))
    CREATE INDEX ix_fact_sil_inv_date ON dw.fact_supplier_invoice_line (invoice_date_key, supplier_key, match_status);
GO
