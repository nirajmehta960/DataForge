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

-- 4. Gross margin by product department and year (expected 33.8% to 46.5%)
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
