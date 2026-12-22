-- Creates star-schema reporting views under rpt.* for Power BI Desktop.
-- Exposes 15 dimensions (+ dim_component), 18 facts, and standard BOM reference.
-- Run in SSMS after sql/dw/01 through 09. Safe to re-run (CREATE OR ALTER VIEW).
USE DF_DW;
GO

-- === Conformed Dimensions (15 + rpt.vw_dim_component) ===

CREATE OR ALTER VIEW rpt.vw_dim_date AS
SELECT
    date_key,
    full_date,
    [year],
    quarter,
    quarter_name,
    [month],
    month_name,
    year_month,
    day_of_month,
    day_of_week,
    day_name,
    week_of_year,
    is_weekend,
    is_month_end,
    CASE
        WHEN full_date >= CAST('2010-01-01' AS DATE)
         AND full_date <= CAST('2019-12-31' AS DATE)
        THEN '2010-2019 Operating'
        ELSE 'Boundary Date'
    END AS is_operating_period
FROM dw.dim_date
WHERE date_key <> -1;
GO

CREATE OR ALTER VIEW rpt.vw_dim_item AS
SELECT
    item_key,
    item_id,
    item_code,
    item_name,
    category_name,
    product_department_name,
    item_type,
    make_buy_flag,
    unit_of_measure,
    list_price,
    is_active,
    effective_from,
    effective_to,
    is_current
FROM dw.dim_item;
GO

CREATE OR ALTER VIEW rpt.vw_dim_component AS
SELECT
    item_key,
    item_id,
    item_code,
    item_name,
    category_name,
    product_department_name,
    unit_of_measure,
    is_active
FROM dw.dim_item
-- All versions (not only is_current): production issues reference the version in force at the
-- issue date. Raw materials carry no list price, so today each has a single version.
WHERE item_type = 'RAW_MATERIAL'
   OR item_key = -1;
GO

CREATE OR ALTER VIEW rpt.vw_dim_supplier AS
SELECT
    supplier_key,
    supplier_id,
    supplier_code,
    supplier_name,
    classification,
    country_code,
    payment_terms_days,
    status,
    effective_from,
    effective_to,
    is_current
FROM dw.dim_supplier;
GO

CREATE OR ALTER VIEW rpt.vw_dim_location AS
SELECT
    location_key,
    location_id,
    location_code,
    location_name,
    location_type,
    state_code,
    region
FROM dw.dim_location;
GO

CREATE OR ALTER VIEW rpt.vw_dim_geography AS
SELECT
    geography_key,
    state_code,
    state_name,
    region,
    serving_dc_code,
    distance_miles
FROM dw.dim_geography;
GO

CREATE OR ALTER VIEW rpt.vw_dim_customer AS
SELECT
    customer_key,
    customer_id,
    customer_code,
    segment,
    city,
    state_code,
    postal_code,
    region
FROM dw.dim_customer;
GO

CREATE OR ALTER VIEW rpt.vw_dim_department AS
SELECT
    department_key,
    department_id,
    department_name
FROM dw.dim_department;
GO

CREATE OR ALTER VIEW rpt.vw_dim_reason_code AS
SELECT
    reason_code_key,
    reason_code,
    description,
    reason_category
FROM dw.dim_reason_code;
GO

CREATE OR ALTER VIEW rpt.vw_dim_ship_mode AS
SELECT
    ship_mode_key,
    ship_mode,
    promised_days
FROM dw.dim_ship_mode;
GO

CREATE OR ALTER VIEW rpt.vw_dim_order_profile AS
SELECT
    order_profile_key,
    order_status,
    payment_type,
    is_closed_or_done
FROM dw.dim_order_profile;
GO

CREATE OR ALTER VIEW rpt.vw_dim_purchase_profile AS
SELECT
    purchase_profile_key,
    po_status,
    is_open
FROM dw.dim_purchase_profile;
GO

CREATE OR ALTER VIEW rpt.vw_dim_movement_type AS
SELECT
    movement_type_key,
    movement_type_code,
    direction
FROM dw.dim_movement_type;
GO

CREATE OR ALTER VIEW rpt.vw_dim_expense_category AS
SELECT
    expense_category_key,
    expense_category
FROM dw.dim_expense_category;
GO

CREATE OR ALTER VIEW rpt.vw_dim_budget_type AS
SELECT
    budget_type_key,
    budget_type
FROM dw.dim_budget_type;
GO

CREATE OR ALTER VIEW rpt.vw_dim_ageing_bucket AS
SELECT
    ageing_bucket_key,
    bucket_name,
    min_days_past_due,
    max_days_past_due,
    sort_order
FROM dw.dim_ageing_bucket;
GO

-- === Reference View (Standard BOM for KPI-SCO-11) ===

CREATE OR ALTER VIEW rpt.vw_bom_standard AS
SELECT
    COALESCE(dp.item_key, -1) AS product_item_key,
    COALESCE(dc.item_key, -1) AS component_item_key,
    b.quantity_per_unit
FROM DF_ERP.mfg.bom b
LEFT JOIN dw.dim_item dp
    ON dp.item_id = b.finished_item_id AND dp.is_current = 1
LEFT JOIN dw.dim_item dc
    ON dc.item_id = b.component_item_id AND dc.is_current = 1;
GO

-- === Order-to-Cash Facts (4) ===

CREATE OR ALTER VIEW rpt.vw_fact_sales_order_line AS
SELECT
    order_line_id,
    order_id,
    order_number,
    order_date_key,
    ship_date_key,
    item_key,
    customer_key,
    geography_key,
    ship_from_location_key,
    ship_mode_key,
    order_profile_key,
    quantity,
    unit_price,
    gross_amount,
    discount_amount,
    net_amount,
    cogs_amount,
    gross_profit,
    is_revenue_recognised,
    is_canceled,
    is_suspected_fraud
FROM dw.fact_sales_order_line;
GO

CREATE OR ALTER VIEW rpt.vw_fact_shipment AS
SELECT
    shipment_id,
    order_id,
    order_number,
    order_date_key,
    ship_date_key,
    customer_key,
    geography_key,
    ship_from_location_key,
    ship_mode_key,
    order_profile_key,
    shipped_quantity,
    scheduled_ship_days,
    actual_ship_days,
    ship_days_variance,
    CASE
        WHEN ship_days_variance <= -2 THEN '2+ Days Early'
        WHEN ship_days_variance = -1  THEN '1 Day Early'
        WHEN ship_days_variance = 0   THEN 'Exact On Time'
        WHEN ship_days_variance = 1   THEN '1 Day Late'
        WHEN ship_days_variance = 2   THEN '2 Days Late'
        ELSE '3+ Days Late'
    END AS variance_band,
    CASE
        WHEN ship_days_variance <= -2 THEN 1
        WHEN ship_days_variance = -1  THEN 2
        WHEN ship_days_variance = 0   THEN 3
        WHEN ship_days_variance = 1   THEN 4
        WHEN ship_days_variance = 2   THEN 5
        ELSE 6
    END AS variance_band_sort,
    delivery_status,
    freight_cost,
    is_fulfilled,
    is_late,
    is_on_time,
    is_advance
FROM dw.fact_shipment;
GO

CREATE OR ALTER VIEW rpt.vw_fact_customer_invoice AS
SELECT
    customer_invoice_id,
    invoice_number,
    shipment_id,
    invoice_date_key,
    due_date_key,
    customer_key,
    geography_key,
    invoice_amount,
    terms_days,
    is_paid
FROM dw.fact_customer_invoice;
GO

CREATE OR ALTER VIEW rpt.vw_fact_customer_receipt AS
SELECT
    customer_receipt_id,
    customer_invoice_id,
    receipt_date_key,
    customer_key,
    geography_key,
    receipt_amount,
    days_to_pay,
    days_past_due,
    is_late_payment
FROM dw.fact_customer_receipt;
GO

-- === Procure-to-Pay Facts (6) ===

CREATE OR ALTER VIEW rpt.vw_fact_purchase_order AS
SELECT
    po_key,
    po_number,
    po_date,
    po_date_key,
    expected_date_key,
    supplier_key,
    location_key,
    purchase_profile_key,
    ordered_value,
    expedite_cost,
    is_expedited
FROM dw.fact_purchase_order;
GO

CREATE OR ALTER VIEW rpt.vw_fact_purchase_order_line AS
SELECT
    po_line_id,
    po_id,
    po_number,
    po_date_key,
    supplier_key,
    item_key,
    location_key,
    purchase_profile_key,
    ordered_quantity,
    canceled_quantity,
    unit_price,
    ordered_amount
FROM dw.fact_purchase_order_line;
GO

CREATE OR ALTER VIEW rpt.vw_fact_procure_to_pay AS
SELECT
    po_line_id,
    po_date_key,
    supplier_key,
    item_key,
    location_key,
    purchase_profile_key,
    ordered_quantity,
    canceled_quantity,
    accepted_quantity,
    invoiced_quantity,
    ordered_value,
    invoiced_value,
    committed_value
FROM dw.fact_procure_to_pay;
GO

CREATE OR ALTER VIEW rpt.vw_fact_goods_receipt_line AS
SELECT
    receipt_line_id,
    receipt_id,
    po_line_id,
    receipt_date_key,
    supplier_key,
    item_key,
    location_key,
    reason_code_key,
    received_quantity,
    accepted_quantity,
    rejected_quantity,
    lead_time_days,
    days_late_vs_expected,
    is_on_time
FROM dw.fact_goods_receipt_line;
GO

CREATE OR ALTER VIEW rpt.vw_fact_supplier_invoice_line AS
SELECT
    supplier_invoice_line_id,
    supplier_invoice_id,
    supplier_invoice_number,
    po_line_id,
    invoice_date_key,
    supplier_key,
    item_key,
    location_key,
    invoiced_quantity,
    invoiced_unit_price,
    line_amount,
    po_unit_price,
    accepted_qty_total,
    price_variance_amount,
    quantity_variance_amount,
    is_duplicate_invoice,
    match_status
FROM dw.fact_supplier_invoice_line;
GO

CREATE OR ALTER VIEW rpt.vw_fact_supplier_payment AS
SELECT
    supplier_payment_id,
    supplier_invoice_id,
    payment_date_key,
    supplier_key,
    payment_amount,
    days_to_pay,
    days_past_due,
    is_late_payment
FROM dw.fact_supplier_payment;
GO

-- === Inventory and Manufacturing Facts (5) ===

CREATE OR ALTER VIEW rpt.vw_fact_inventory_movement AS
SELECT
    transaction_id,
    movement_date_key,
    item_key,
    location_key,
    movement_type_key,
    movement_type_code,
    quantity,
    unit_cost,
    movement_value,
    average_cost_after
FROM dw.fact_inventory_movement;
GO

CREATE OR ALTER VIEW rpt.vw_fact_inventory_daily AS
SELECT
    date_key,
    item_key,
    location_key,
    closing_quantity,
    closing_value,
    reorder_point,
    days_since_last_movement,
    CASE
        WHEN days_since_last_movement <= 30  THEN '0-30 Days'
        WHEN days_since_last_movement <= 60  THEN '31-60 Days'
        WHEN days_since_last_movement <= 90  THEN '61-90 Days'
        WHEN days_since_last_movement <= 180 THEN '91-180 Days'
        ELSE '180+ Days'
    END AS movement_age_band,
    CASE
        WHEN days_since_last_movement <= 30  THEN 1
        WHEN days_since_last_movement <= 60  THEN 2
        WHEN days_since_last_movement <= 90  THEN 3
        WHEN days_since_last_movement <= 180 THEN 4
        ELSE 5
    END AS movement_age_sort,
    is_stockout,
    is_below_reorder_point
FROM dw.fact_inventory_daily;
GO

CREATE OR ALTER VIEW rpt.vw_fact_stock_transfer AS
SELECT
    transfer_id,
    transfer_number,
    ship_date_key,
    receipt_date_key,
    item_key,
    from_location_key,
    to_location_key,
    quantity,
    transit_days,
    expedite_cost,
    is_expedited
FROM dw.fact_stock_transfer;
GO

CREATE OR ALTER VIEW rpt.vw_fact_production_order AS
SELECT
    production_order_id,
    production_order_number,
    planned_start_date_key,
    completion_date_key,
    item_key,
    location_key,
    reason_code_key,
    delay_supplier_key,
    delayed_by_po_line_id,
    status,
    delay_reason_code,
    planned_quantity,
    good_quantity,
    scrap_quantity,
    scrap_value,
    delay_days
FROM dw.fact_production_order;
GO

CREATE OR ALTER VIEW rpt.vw_fact_production_issue AS
SELECT
    production_issue_id,
    production_order_id,
    issue_date_key,
    product_item_key,
    component_item_key,
    location_key,
    issued_quantity,
    issue_value
FROM dw.fact_production_issue;
GO

-- === Finance and Planning Facts (3) ===

CREATE OR ALTER VIEW rpt.vw_fact_open_item_monthly AS
SELECT
    month_end_date_key,
    item_class,
    invoice_id,
    supplier_key,
    customer_key,
    geography_key,
    ageing_bucket_key,
    days_past_due,
    open_amount
FROM dw.fact_open_item_monthly;
GO

CREATE OR ALTER VIEW rpt.vw_fact_budget AS
SELECT
    budget_id,
    budget_date_key,
    department_key,
    budget_type_key,
    budget_type,
    budget_amount
FROM dw.fact_budget;
GO

CREATE OR ALTER VIEW rpt.vw_fact_operating_expense AS
SELECT
    expense_id,
    expense_date_key,
    department_key,
    expense_category_key,
    expense_category,
    expense_amount
FROM dw.fact_operating_expense;
GO

-- === Verification Summary ===
SELECT
    COUNT(*) AS rpt_view_count
FROM sys.views
WHERE schema_id = SCHEMA_ID(N'rpt');

SELECT
    MIN(full_date) AS min_date,
    MAX(full_date) AS max_date,
    COUNT(*) AS calendar_days
FROM rpt.vw_dim_date;
GO
