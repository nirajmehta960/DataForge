-- Reconciliation checks comparing DF_DW directly against DF_ERP.
-- Run after scripts 01 through 08 in SSMS. Every diff should equal 0.00 and orphan_count = 0.
USE DF_DW;
GO

-- 1. Financial total reconciliations (DF_DW vs DF_ERP)
SELECT
    'Revenue (shipped sales vs customer_invoice)' AS check_name,
    (SELECT SUM(net_amount) FROM dw.fact_sales_order_line WHERE is_revenue_recognised = 1) AS dw_value,
    (SELECT SUM(amount) FROM DF_ERP.fin.customer_invoice) AS erp_value,
    (SELECT SUM(net_amount) FROM dw.fact_sales_order_line WHERE is_revenue_recognised = 1)
      - (SELECT SUM(amount) FROM DF_ERP.fin.customer_invoice) AS diff
UNION ALL
SELECT
    'COGS (SALES_SHIPMENT movements)',
    (SELECT SUM(ABS(movement_value)) FROM dw.fact_inventory_movement WHERE movement_type_code = 'SALES_SHIPMENT'),
    (SELECT SUM(ABS(value)) FROM DF_ERP.inv.inventory_transaction WHERE transaction_type = 'SALES_SHIPMENT'),
    (SELECT SUM(ABS(movement_value)) FROM dw.fact_inventory_movement WHERE movement_type_code = 'SALES_SHIPMENT')
      - (SELECT SUM(ABS(value)) FROM DF_ERP.inv.inventory_transaction WHERE transaction_type = 'SALES_SHIPMENT')
UNION ALL
SELECT
    'Supplier Spend (invoice lines)',
    (SELECT SUM(line_amount) FROM dw.fact_supplier_invoice_line),
    (SELECT SUM(line_amount) FROM DF_ERP.fin.supplier_invoice_line),
    (SELECT SUM(line_amount) FROM dw.fact_supplier_invoice_line)
      - (SELECT SUM(line_amount) FROM DF_ERP.fin.supplier_invoice_line)
UNION ALL
SELECT
    'Inventory Ending Value (2019-12-31)',
    (SELECT SUM(closing_value) FROM dw.fact_inventory_daily WHERE date_key = 20191231),
    (SELECT SUM(value) FROM DF_ERP.inv.inventory_transaction),
    (SELECT SUM(closing_value) FROM dw.fact_inventory_daily WHERE date_key = 20191231)
      - (SELECT SUM(value) FROM DF_ERP.inv.inventory_transaction)
UNION ALL
SELECT
    'Operating Expenses',
    (SELECT SUM(expense_amount) FROM dw.fact_operating_expense),
    (SELECT SUM(amount) FROM DF_ERP.fin.operating_expense),
    (SELECT SUM(expense_amount) FROM dw.fact_operating_expense)
      - (SELECT SUM(amount) FROM DF_ERP.fin.operating_expense);
GO

-- 2. Unknown-member (-1) check on clean load (all counts should be 0 except nullable ship/completion/delay links)
SELECT
    (SELECT COUNT(*) FROM dw.fact_sales_order_line WHERE item_key = -1 OR customer_key = -1 OR geography_key = -1) AS sol_orphans,
    (SELECT COUNT(*) FROM dw.fact_shipment WHERE customer_key = -1 OR ship_from_location_key = -1 OR ship_mode_key = -1) AS ship_orphans,
    (SELECT COUNT(*) FROM dw.fact_supplier_invoice_line WHERE supplier_key = -1 OR item_key = -1 OR location_key = -1) AS sil_orphans,
    (SELECT COUNT(*) FROM dw.fact_inventory_movement WHERE item_key = -1 OR location_key = -1 OR movement_type_key = -1) AS inv_orphans;
GO

-- 3. Three-way-match status summary (KPI-PRO-11)
SELECT
    match_status,
    COUNT(*) AS line_count,
    CAST(SUM(line_amount) AS DECIMAL(18, 2)) AS total_billed,
    CAST(SUM(ABS(price_variance_amount) + ABS(quantity_variance_amount)) AS DECIMAL(18, 2)) AS variance_value
FROM dw.fact_supplier_invoice_line
GROUP BY match_status
ORDER BY line_count DESC;
GO

-- 3b. SCD2 integrity: every count should be 0.
--     gaps/overlaps: consecutive versions of an item/supplier must touch (next from = previous to + 1)
--     current_rows: exactly one is_current version per item/supplier
--     version_count_diff: dim_item versions vs DF_ERP price-history rows (+ items without history)
--     out_of_range_facts: fact rows whose item version does not cover the fact date
;WITH iv AS (
    SELECT item_id, effective_from, effective_to,
           LEAD(effective_from) OVER (PARTITION BY item_id ORDER BY effective_from) AS next_from
    FROM dw.dim_item WHERE item_key <> -1
),
sv AS (
    SELECT supplier_id, effective_from, effective_to,
           LEAD(effective_from) OVER (PARTITION BY supplier_id ORDER BY effective_from) AS next_from
    FROM dw.dim_supplier WHERE supplier_key <> -1
)
SELECT
    -- compare against next_from - 1 day: effective_to + 1 day overflows on the open-ended 9999-12-31
    (SELECT COUNT(*) FROM iv WHERE next_from IS NOT NULL AND DATEADD(DAY, -1, next_from) <> effective_to) AS item_gaps_or_overlaps,
    (SELECT COUNT(*) FROM sv WHERE next_from IS NOT NULL AND DATEADD(DAY, -1, next_from) <> effective_to) AS supplier_gaps_or_overlaps,
    (SELECT COUNT(*) FROM (SELECT item_id FROM dw.dim_item WHERE item_key <> -1 GROUP BY item_id
                           HAVING SUM(CAST(is_current AS INT)) <> 1) x) AS item_current_rows_bad,
    (SELECT COUNT(*) FROM (SELECT supplier_id FROM dw.dim_supplier WHERE supplier_key <> -1 GROUP BY supplier_id
                           HAVING SUM(CAST(is_current AS INT)) <> 1) x) AS supplier_current_rows_bad,
    (SELECT COUNT(*) FROM dw.dim_item WHERE item_key <> -1)
      - (SELECT COUNT(*) FROM DF_ERP.ref.item_price_history)
      - (SELECT COUNT(*) FROM DF_ERP.ref.item i
         WHERE NOT EXISTS (SELECT 1 FROM DF_ERP.ref.item_price_history h WHERE h.item_id = i.item_id)) AS item_version_count_diff,
    (SELECT COUNT(*) FROM dw.fact_sales_order_line f
     INNER JOIN dw.dim_date d ON d.date_key = f.order_date_key
     INNER JOIN dw.dim_item i ON i.item_key = f.item_key
     WHERE d.full_date NOT BETWEEN i.effective_from AND i.effective_to) AS sales_line_out_of_range_facts;
GO

-- 4. Gross margin by product department and year (expected 33.9% to 46.5%)
SELECT
    product_department_name,
    ship_year,
    CAST(SUM(net_amount) AS DECIMAL(18, 2)) AS revenue,
    CAST(SUM(cogs_amount) AS DECIMAL(18, 2)) AS cogs,
    CAST(100.0 * SUM(gross_profit) / NULLIF(SUM(net_amount), 0) AS DECIMAL(6, 2)) AS gross_margin_pct
FROM rpt.vw_sales_performance
WHERE is_revenue_recognised = 1
GROUP BY product_department_name, ship_year
ORDER BY product_department_name, ship_year;
GO
