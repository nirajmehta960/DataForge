-- Populates all 15 conformed dimensions in DF_DW from DF_ERP.
-- Safe to re-run; preserves the seeded -1 unknown member on every dimension.
USE DF_DW;
GO

-- Month and day names, the weekend flag and day_of_week (1 = Sunday) depend on the session's
-- language and DATEFIRST. Pin them so every team member's login builds the same dim_date.
SET LANGUAGE us_english;
SET DATEFIRST 7;
GO

-- 1. dim_date (2009-01-01 to 2020-12-31)
IF NOT EXISTS (SELECT 1 FROM dw.dim_date WHERE date_key = 20090101)
BEGIN
    ;WITH nums AS (
        SELECT TOP (4383) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS n
        FROM sys.all_objects a
        CROSS JOIN sys.all_objects b
    ),
    dates AS (
        SELECT DATEADD(DAY, n, CAST('2009-01-01' AS DATE)) AS d
        FROM nums
    )
    INSERT INTO dw.dim_date (
        date_key, full_date, [year], quarter, quarter_name,
        [month], month_name, year_month, day_of_month,
        day_of_week, day_name, week_of_year, is_weekend, is_month_end
    )
    SELECT
        YEAR(d) * 10000 + MONTH(d) * 100 + DAY(d),
        d,
        YEAR(d),
        DATEPART(QUARTER, d),
        'Q' + CAST(DATEPART(QUARTER, d) AS VARCHAR(1)),
        MONTH(d),
        DATENAME(MONTH, d),
        CONVERT(CHAR(7), d, 120),
        DAY(d),
        DATEPART(WEEKDAY, d),
        DATENAME(WEEKDAY, d),
        DATEPART(ISO_WEEK, d),
        CASE WHEN DATENAME(WEEKDAY, d) IN ('Saturday', 'Sunday') THEN 1 ELSE 0 END,
        CASE WHEN d = EOMONTH(d) THEN 1 ELSE 0 END
    FROM dates
    WHERE d <= '2020-12-31';
END;
GO

-- 2. Static dimensions
INSERT INTO dw.dim_purchase_profile (purchase_profile_key, po_status, is_open)
SELECT v.k, v.s, v.o
FROM (VALUES
    (1, 'OPEN', 1),
    (2, 'PARTIALLY_RECEIVED', 1),
    (3, 'CLOSED', 0),
    (4, 'CANCELED', 0)
) v(k, s, o)
WHERE NOT EXISTS (SELECT 1 FROM dw.dim_purchase_profile d WHERE d.purchase_profile_key = v.k);

INSERT INTO dw.dim_movement_type (movement_type_key, movement_type_code, direction)
SELECT v.k, v.c, v.dir
FROM (VALUES
    (1, 'OPENING_BALANCE', 'IN'),
    (2, 'PURCHASE_RECEIPT', 'IN'),
    (3, 'PRODUCTION_RECEIPT', 'IN'),
    (4, 'TRANSFER_IN', 'IN'),
    (5, 'PRODUCTION_ISSUE', 'OUT'),
    (6, 'TRANSFER_OUT', 'OUT'),
    (7, 'SALES_SHIPMENT', 'OUT')
) v(k, c, dir)
WHERE NOT EXISTS (SELECT 1 FROM dw.dim_movement_type d WHERE d.movement_type_key = v.k);

INSERT INTO dw.dim_expense_category (expense_category_key, expense_category)
SELECT v.k, v.c
FROM (VALUES
    (1, 'SALARIES'),
    (2, 'RENT'),
    (3, 'UTILITIES'),
    (4, 'OTHER')
) v(k, c)
WHERE NOT EXISTS (SELECT 1 FROM dw.dim_expense_category d WHERE d.expense_category_key = v.k);

INSERT INTO dw.dim_budget_type (budget_type_key, budget_type)
SELECT v.k, v.c
FROM (VALUES
    (1, 'OPERATING'),
    (2, 'PURCHASING')
) v(k, c)
WHERE NOT EXISTS (SELECT 1 FROM dw.dim_budget_type d WHERE d.budget_type_key = v.k);

INSERT INTO dw.dim_ageing_bucket (ageing_bucket_key, bucket_name, min_days_past_due, max_days_past_due, sort_order)
SELECT v.k, v.n, v.mn, v.mx, v.so
FROM (VALUES
    (1, 'Current',    0,  0,    1),
    (2, '1-30 Days',  1,  30,   2),
    (3, '31-60 Days', 31, 60,   3),
    (4, '61-90 Days', 61, 90,   4),
    (5, '90+ Days',   91, NULL, 5)
) v(k, n, mn, mx, so)
WHERE NOT EXISTS (SELECT 1 FROM dw.dim_ageing_bucket d WHERE d.ageing_bucket_key = v.k);
GO

-- 3. SCD Type 2 dimensions
-- 3a. dim_item: one version per list-price period from DF_ERP.ref.item_price_history (sellable
--     items); raw materials have no list price and keep a single version. list_price is the
--     tracked (Type 2) attribute; name, category, department, type and flags are Type 1 and are
--     overwritten on every version. Facts pick the version whose effective_from..effective_to
--     range contains the fact date. Re-runnable: versions are matched on (item_id, effective_from).
;WITH src AS (
    SELECT
        i.item_id, i.item_code, i.item_name, c.category_name, pd.product_department_name,
        i.item_type, i.make_buy_flag, i.unit_of_measure,
        COALESCE(ph.list_price, i.list_price) AS list_price,
        i.is_active,
        COALESCE(ph.effective_from, CAST('2009-12-31' AS DATE)) AS effective_from,
        COALESCE(ph.effective_to, CAST('9999-12-31' AS DATE)) AS effective_to
    FROM DF_ERP.ref.item i
    INNER JOIN DF_ERP.ref.item_category c ON c.category_id = i.category_id
    INNER JOIN DF_ERP.ref.product_department pd ON pd.product_department_id = c.product_department_id
    LEFT JOIN DF_ERP.ref.item_price_history ph ON ph.item_id = i.item_id
)
MERGE dw.dim_item AS d
USING src AS s
    ON d.item_id = s.item_id AND d.effective_from = s.effective_from
WHEN MATCHED THEN UPDATE SET
    d.item_code = s.item_code,
    d.item_name = s.item_name,
    d.category_name = s.category_name,
    d.product_department_name = s.product_department_name,
    d.item_type = s.item_type,
    d.make_buy_flag = s.make_buy_flag,
    d.unit_of_measure = s.unit_of_measure,
    d.list_price = s.list_price,
    d.is_active = s.is_active,
    d.effective_to = s.effective_to,
    d.is_current = CASE WHEN s.effective_to = '9999-12-31' THEN 1 ELSE 0 END
WHEN NOT MATCHED BY TARGET THEN INSERT (
    item_id, item_code, item_name, category_name, product_department_name,
    item_type, make_buy_flag, unit_of_measure, list_price, is_active,
    effective_from, effective_to, is_current
) VALUES (
    s.item_id, s.item_code, s.item_name, s.category_name, s.product_department_name,
    s.item_type, s.make_buy_flag, s.unit_of_measure, s.list_price, s.is_active,
    s.effective_from, s.effective_to, CASE WHEN s.effective_to = '9999-12-31' THEN 1 ELSE 0 END
);
GO

-- 3b. dim_supplier: DF_ERP keeps only the current supplier row, so versions are created on change.
--     Tracked attributes: classification, country, payment terms and status (name is Type 1).
--     When a tracked attribute differs from the current version, that version is closed the day
--     before the supplier's modified_at date and a new current version starts on that date.
UPDATE d SET d.supplier_name = s.supplier_name
FROM dw.dim_supplier d
INNER JOIN DF_ERP.[proc].supplier s ON s.supplier_id = d.supplier_id
WHERE d.supplier_name <> s.supplier_name;

DECLARE @changed TABLE (supplier_id INT PRIMARY KEY, change_date DATE);
INSERT INTO @changed (supplier_id, change_date)
SELECT s.supplier_id, CAST(s.modified_at AS DATE)
FROM DF_ERP.[proc].supplier s
INNER JOIN dw.dim_supplier d ON d.supplier_id = s.supplier_id AND d.is_current = 1
WHERE d.classification <> s.classification
   OR d.country_code <> s.country_code
   OR d.payment_terms_days <> s.payment_terms_days
   OR d.status <> s.status;

UPDATE d SET
    d.effective_to = DATEADD(DAY, -1, c.change_date),
    d.is_current = 0
FROM dw.dim_supplier d
INNER JOIN @changed c ON c.supplier_id = d.supplier_id
WHERE d.is_current = 1;

INSERT INTO dw.dim_supplier (
    supplier_id, supplier_code, supplier_name, classification,
    country_code, payment_terms_days, status,
    effective_from, effective_to, is_current
)
SELECT
    s.supplier_id, s.supplier_code, s.supplier_name, s.classification,
    s.country_code, s.payment_terms_days, s.status,
    COALESCE(c.change_date, CAST('2009-12-31' AS DATE)), CAST('9999-12-31' AS DATE), 1
FROM DF_ERP.[proc].supplier s
LEFT JOIN @changed c ON c.supplier_id = s.supplier_id
WHERE NOT EXISTS (
    SELECT 1 FROM dw.dim_supplier d WHERE d.supplier_id = s.supplier_id AND d.is_current = 1
);
GO

-- 4. SCD Type 1 dimensions
INSERT INTO dw.dim_location (location_id, location_code, location_name, location_type, state_code, region)
SELECT l.location_id, l.location_code, l.location_name, l.location_type, l.state_code, st.region
FROM DF_ERP.ref.location l
INNER JOIN DF_ERP.ref.state st ON st.state_code = l.state_code
WHERE NOT EXISTS (SELECT 1 FROM dw.dim_location d WHERE d.location_id = l.location_id);

INSERT INTO dw.dim_geography (state_code, state_name, region, serving_dc_code, distance_miles)
SELECT st.state_code, st.state_name, st.region, l.location_code, sa.distance_miles
FROM DF_ERP.ref.state st
INNER JOIN DF_ERP.ref.service_area sa ON sa.state_code = st.state_code
INNER JOIN DF_ERP.ref.location l ON l.location_id = sa.location_id
WHERE NOT EXISTS (SELECT 1 FROM dw.dim_geography d WHERE d.state_code = st.state_code);

INSERT INTO dw.dim_customer (customer_id, customer_code, segment, city, state_code, postal_code, region)
SELECT c.customer_id, c.customer_code, c.segment, c.city, c.state_code, c.postal_code, st.region
FROM DF_ERP.sales.customer c
INNER JOIN DF_ERP.ref.state st ON st.state_code = c.state_code
WHERE NOT EXISTS (SELECT 1 FROM dw.dim_customer d WHERE d.customer_id = c.customer_id);

INSERT INTO dw.dim_department (department_id, department_name)
SELECT dp.department_id, dp.department_name
FROM DF_ERP.ref.department dp
WHERE NOT EXISTS (SELECT 1 FROM dw.dim_department d WHERE d.department_id = dp.department_id);

INSERT INTO dw.dim_reason_code (reason_code, description, reason_category)
SELECT rc.reason_code, rc.description, rc.reason_category
FROM DF_ERP.ref.reason_code rc
WHERE NOT EXISTS (SELECT 1 FROM dw.dim_reason_code d WHERE d.reason_code = rc.reason_code);

INSERT INTO dw.dim_ship_mode (ship_mode, promised_days)
SELECT v.mode_name, v.days
FROM (VALUES
    ('STANDARD_CLASS', 4),
    ('SECOND_CLASS',   2),
    ('FIRST_CLASS',    1),
    ('SAME_DAY',       0)
) v(mode_name, days)
WHERE NOT EXISTS (SELECT 1 FROM dw.dim_ship_mode d WHERE d.ship_mode = v.mode_name);

INSERT INTO dw.dim_order_profile (order_status, payment_type, is_closed_or_done)
SELECT DISTINCT
    o.order_status,
    o.payment_type,
    CASE WHEN o.order_status IN ('COMPLETE', 'CLOSED') THEN 1 ELSE 0 END
FROM DF_ERP.sales.sales_order o
WHERE NOT EXISTS (
    SELECT 1 FROM dw.dim_order_profile d
    WHERE d.order_status = o.order_status AND d.payment_type = o.payment_type
);
GO

INSERT INTO etl.load_run (step_name, rows_loaded)
VALUES ('04_load_dimensions', (SELECT COUNT(*) FROM dw.dim_customer WHERE customer_key <> -1));
GO
