-- ============================================================================
-- Enterprise Flow (DataForge) — Key Business & Monitoring SQL Queries
-- Database : DF_DW  (SQL Server / T-SQL; one BOM query also reads DF_ERP.mfg.bom)
-- Data Span: 2010-01-01 to 2019-12-31 (daily inventory spine starts 2009-12-31)
--
-- How to use:
--   * Run any individual query block by highlighting it in SSMS / Azure Data
--     Studio / VS Code MSSQL and pressing Execute (F5), or run the full file.
--   * Multi-fact KPIs (P&L, Spend vs Output vs Revenue, Budget vs Actual,
--     Turnover, BOM usage) aggregate each fact to a common grain first (month,
--     year, or item) before joining — never join fact tables row-to-row.
--   * SQL Server BIT columns are cast via SUM(CASE WHEN ... THEN 1 ELSE 0 END)
--     to avoid "Operand data type bit is invalid for sum operator".
--
-- Sections:
--   1. Executive Pulse & Cross-Functional Scorecards
--   2. Sales, Top Customers & Top Products
--   3. Finance, Expenses, Budget & Working Capital (AR/AP & Cash)
--   4. Procurement, Top Suppliers & Three-Way Match
--   5. Inventory Health, Stockouts, Slow-Moving & Transfers
--   6. Supply Chain, Fulfillment & Logistics (OTIF & Freight)
--   7. Manufacturing, Quality & Supplier-to-Plant Delay Impact
--   8. Data Quality & Quick Warehouse Health Checks
-- ============================================================================
USE DF_DW;
GO


-- ============================================================================
-- SECTION 1: EXECUTIVE PULSE & CROSS-FUNCTIONAL SCORECARDS
-- ============================================================================

-- 1.1 Annual P&L Summary & YoY Revenue Growth
-- KPIs: KPI-FIN-01..08, KPI-EXE-01, KPI-EXE-02
;WITH rev AS (
    SELECT
        d.[year],
        SUM(f.net_amount) AS revenue,
        SUM(f.discount_amount) AS total_discounts,
        COUNT(DISTINCT f.order_number) AS shipped_orders,
        SUM(f.quantity) AS units_sold
    FROM dw.fact_sales_order_line f
    INNER JOIN dw.dim_date d ON d.date_key = f.ship_date_key
    WHERE f.is_revenue_recognised = 1
    GROUP BY d.[year]
),
cogs AS (
    SELECT
        d.[year],
        SUM(ABS(m.movement_value)) AS cogs
    FROM dw.fact_inventory_movement m
    INNER JOIN dw.dim_date d ON d.date_key = m.movement_date_key
    WHERE m.movement_type_code = 'SALES_SHIPMENT'
    GROUP BY d.[year]
),
freight AS (
    SELECT
        d.[year],
        SUM(s.freight_cost) AS freight_cost
    FROM dw.fact_shipment s
    INNER JOIN dw.dim_date d ON d.date_key = s.ship_date_key
    GROUP BY d.[year]
),
exp_po AS (
    SELECT
        d.[year],
        SUM(po.expedite_cost) AS po_expedite_cost
    FROM dw.fact_purchase_order po
    INNER JOIN dw.dim_date d ON d.date_key = po.po_date_key
    GROUP BY d.[year]
),
exp_tr AS (
    SELECT
        d.[year],
        SUM(tr.expedite_cost) AS transfer_expedite_cost
    FROM dw.fact_stock_transfer tr
    INNER JOIN dw.dim_date d ON d.date_key = tr.ship_date_key
    GROUP BY d.[year]
),
opex AS (
    SELECT
        d.[year],
        SUM(oe.expense_amount) AS operating_expenses
    FROM dw.fact_operating_expense oe
    INNER JOIN dw.dim_date d ON d.date_key = oe.expense_date_key
    GROUP BY d.[year]
),
pnl AS (
    SELECT
        r.[year],
        r.shipped_orders,
        r.units_sold,
        r.revenue,
        r.total_discounts,
        COALESCE(c.cogs, 0.00) AS cogs,
        r.revenue - COALESCE(c.cogs, 0.00) AS gross_profit,
        COALESCE(fr.freight_cost, 0.00) AS freight_cost,
        COALESCE(ep.po_expedite_cost, 0.00) + COALESCE(et.transfer_expedite_cost, 0.00) AS expedite_cost,
        COALESCE(ox.operating_expenses, 0.00) AS operating_expenses,
        r.revenue
            - COALESCE(c.cogs, 0.00)
            - COALESCE(fr.freight_cost, 0.00)
            - (COALESCE(ep.po_expedite_cost, 0.00) + COALESCE(et.transfer_expedite_cost, 0.00))
            - COALESCE(ox.operating_expenses, 0.00) AS net_profit
    FROM rev r
    LEFT JOIN cogs c ON c.[year] = r.[year]
    LEFT JOIN freight fr ON fr.[year] = r.[year]
    LEFT JOIN exp_po ep ON ep.[year] = r.[year]
    LEFT JOIN exp_tr et ON et.[year] = r.[year]
    LEFT JOIN opex ox ON ox.[year] = r.[year]
)
SELECT
    [year],
    shipped_orders,
    CAST(units_sold AS DECIMAL(18, 0)) AS units_sold,
    CAST(revenue AS DECIMAL(18, 2)) AS revenue,
    CAST(100.0 * (revenue - LAG(revenue) OVER (ORDER BY [year]))
        / NULLIF(LAG(revenue) OVER (ORDER BY [year]), 0) AS DECIMAL(8, 2)) AS rev_yoy_pct,
    CAST(cogs AS DECIMAL(18, 2)) AS cogs,
    CAST(gross_profit AS DECIMAL(18, 2)) AS gross_profit,
    CAST(100.0 * gross_profit / NULLIF(revenue, 0) AS DECIMAL(6, 2)) AS gross_margin_pct,
    CAST(freight_cost AS DECIMAL(18, 2)) AS freight_cost,
    CAST(expedite_cost AS DECIMAL(18, 2)) AS expedite_cost,
    CAST(operating_expenses AS DECIMAL(18, 2)) AS operating_expenses,
    CAST(net_profit AS DECIMAL(18, 2)) AS net_profit,
    CAST(100.0 * net_profit / NULLIF(revenue, 0) AS DECIMAL(6, 2)) AS net_margin_pct
FROM pnl
ORDER BY [year];
GO


-- 1.2 Monthly Revenue, Gross Margin & Net Profit Trend
-- KPIs: KPI-EXE-01, KPI-EXE-02
;WITH rev AS (
    SELECT d.year_month, SUM(f.net_amount) AS revenue
    FROM dw.fact_sales_order_line f
    INNER JOIN dw.dim_date d ON d.date_key = f.ship_date_key
    WHERE f.is_revenue_recognised = 1
    GROUP BY d.year_month
),
cogs AS (
    SELECT d.year_month, SUM(ABS(m.movement_value)) AS cogs
    FROM dw.fact_inventory_movement m
    INNER JOIN dw.dim_date d ON d.date_key = m.movement_date_key
    WHERE m.movement_type_code = 'SALES_SHIPMENT'
    GROUP BY d.year_month
),
freight AS (
    SELECT d.year_month, SUM(s.freight_cost) AS freight_cost
    FROM dw.fact_shipment s
    INNER JOIN dw.dim_date d ON d.date_key = s.ship_date_key
    GROUP BY d.year_month
),
exp_po AS (
    SELECT d.year_month, SUM(po.expedite_cost) AS po_exp
    FROM dw.fact_purchase_order po
    INNER JOIN dw.dim_date d ON d.date_key = po.po_date_key
    GROUP BY d.year_month
),
exp_tr AS (
    SELECT d.year_month, SUM(tr.expedite_cost) AS tr_exp
    FROM dw.fact_stock_transfer tr
    INNER JOIN dw.dim_date d ON d.date_key = tr.ship_date_key
    GROUP BY d.year_month
),
opex AS (
    SELECT d.year_month, SUM(oe.expense_amount) AS opex
    FROM dw.fact_operating_expense oe
    INNER JOIN dw.dim_date d ON d.date_key = oe.expense_date_key
    GROUP BY d.year_month
)
SELECT
    r.year_month,
    CAST(r.revenue AS DECIMAL(18, 2)) AS revenue,
    CAST(COALESCE(c.cogs, 0) AS DECIMAL(18, 2)) AS cogs,
    CAST(r.revenue - COALESCE(c.cogs, 0) AS DECIMAL(18, 2)) AS gross_profit,
    CAST(100.0 * (r.revenue - COALESCE(c.cogs, 0)) / NULLIF(r.revenue, 0) AS DECIMAL(6, 2)) AS gross_margin_pct,
    CAST(COALESCE(fr.freight_cost, 0) AS DECIMAL(18, 2)) AS freight_cost,
    CAST(COALESCE(ep.po_exp, 0) + COALESCE(et.tr_exp, 0) AS DECIMAL(18, 2)) AS expedite_cost,
    CAST(COALESCE(ox.opex, 0) AS DECIMAL(18, 2)) AS operating_expenses,
    CAST(
        r.revenue
        - COALESCE(c.cogs, 0)
        - COALESCE(fr.freight_cost, 0)
        - COALESCE(ep.po_exp, 0)
        - COALESCE(et.tr_exp, 0)
        - COALESCE(ox.opex, 0)
        AS DECIMAL(18, 2)
    ) AS net_profit
FROM rev r
LEFT JOIN cogs c ON c.year_month = r.year_month
LEFT JOIN freight fr ON fr.year_month = r.year_month
LEFT JOIN exp_po ep ON ep.year_month = r.year_month
LEFT JOIN exp_tr et ON et.year_month = r.year_month
LEFT JOIN opex ox ON ox.year_month = r.year_month
ORDER BY r.year_month;
GO


-- 1.3 Indexed Monthly Procurement Spend vs Production Output vs Revenue (Month 1 = 100)
-- KPI: KPI-EXE-03 (Did higher procurement spend produce higher output and sales?)
;WITH spend AS (
    SELECT d.year_month, SUM(sil.line_amount) AS proc_spend
    FROM dw.fact_supplier_invoice_line sil
    INNER JOIN dw.dim_date d ON d.date_key = sil.invoice_date_key
    WHERE sil.is_duplicate_invoice = 0
    GROUP BY d.year_month
),
output AS (
    SELECT d.year_month, SUM(mo.good_quantity) AS good_units
    FROM dw.fact_production_order mo
    INNER JOIN dw.dim_date d ON d.date_key = mo.completion_date_key
    WHERE mo.completion_date_key <> -1
    GROUP BY d.year_month
),
rev AS (
    SELECT d.year_month, SUM(f.net_amount) AS revenue
    FROM dw.fact_sales_order_line f
    INNER JOIN dw.dim_date d ON d.date_key = f.ship_date_key
    WHERE f.is_revenue_recognised = 1
    GROUP BY d.year_month
),
combined AS (
    SELECT
        r.year_month,
        COALESCE(s.proc_spend, 0) AS proc_spend,
        COALESCE(o.good_units, 0) AS good_units,
        r.revenue
    FROM rev r
    LEFT JOIN spend s ON s.year_month = r.year_month
    LEFT JOIN output o ON o.year_month = r.year_month
)
SELECT
    year_month,
    CAST(proc_spend AS DECIMAL(18, 2)) AS proc_spend,
    CAST(100.0 * proc_spend / NULLIF(FIRST_VALUE(proc_spend) OVER (ORDER BY year_month), 0) AS DECIMAL(8, 2)) AS spend_index_100,
    CAST(good_units AS DECIMAL(18, 0)) AS good_units,
    CAST(100.0 * good_units / NULLIF(FIRST_VALUE(good_units) OVER (ORDER BY year_month), 0) AS DECIMAL(8, 2)) AS output_index_100,
    CAST(revenue AS DECIMAL(18, 2)) AS revenue,
    CAST(100.0 * revenue / NULLIF(FIRST_VALUE(revenue) OVER (ORDER BY year_month), 0) AS DECIMAL(8, 2)) AS revenue_index_100
FROM combined
ORDER BY year_month;
GO


-- 1.4 Annual Operational Efficiency Scorecard (Fulfillment, Customer OTD, Production Yield)
-- KPI: KPI-EXE-06 (reuses KPI-SCO-01, KPI-SCO-02, KPI-SCO-07)
;WITH ord_ful AS (
    SELECT
        d.[year],
        COUNT(DISTINCT f.order_number) AS total_orders,
        COUNT(DISTINCT CASE WHEN f.is_revenue_recognised = 1 THEN f.order_number END) AS fulfilled_orders,
        COUNT(DISTINCT CASE WHEN f.is_canceled = 1 THEN f.order_number END) AS canceled_orders,
        COUNT(DISTINCT CASE WHEN f.is_suspected_fraud = 1 THEN f.order_number END) AS fraud_orders
    FROM dw.fact_sales_order_line f
    INNER JOIN dw.dim_date d ON d.date_key = f.order_date_key
    GROUP BY d.[year]
),
otd AS (
    SELECT
        d.[year],
        COUNT(*) AS shipments,
        SUM(CASE WHEN s.delivery_status IN ('ON_TIME', 'ADVANCE') THEN 1 ELSE 0 END) AS on_time_or_advance
    FROM dw.fact_shipment s
    INNER JOIN dw.dim_date d ON d.date_key = s.ship_date_key
    GROUP BY d.[year]
),
mfg AS (
    SELECT
        d.[year],
        SUM(mo.good_quantity) AS good_qty,
        SUM(mo.scrap_quantity) AS scrap_qty
    FROM dw.fact_production_order mo
    INNER JOIN dw.dim_date d ON d.date_key = mo.completion_date_key
    WHERE mo.completion_date_key <> -1
    GROUP BY d.[year]
)
SELECT
    o.[year],
    o.total_orders,
    CAST(100.0 * o.fulfilled_orders / NULLIF(o.total_orders, 0) AS DECIMAL(6, 2)) AS order_fulfillment_pct,
    CAST(100.0 * o.canceled_orders / NULLIF(o.total_orders, 0) AS DECIMAL(6, 2)) AS cancel_rate_pct,
    CAST(100.0 * o.fraud_orders / NULLIF(o.total_orders, 0) AS DECIMAL(6, 2)) AS fraud_rate_pct,
    CAST(100.0 * ot.on_time_or_advance / NULLIF(ot.shipments, 0) AS DECIMAL(6, 2)) AS customer_otd_pct,
    CAST(100.0 * m.good_qty / NULLIF(m.good_qty + m.scrap_qty, 0) AS DECIMAL(6, 2)) AS production_yield_pct
FROM ord_ful o
LEFT JOIN otd ot ON ot.[year] = o.[year]
LEFT JOIN mfg m ON m.[year] = o.[year]
ORDER BY o.[year];
GO


-- 1.5 One-Glance Executive Company Snapshot (All-Time Totals + Latest Snapshot Balances)
DECLARE @as_of_date_key INT = (SELECT MAX(date_key) FROM dw.fact_inventory_daily);
DECLARE @last_me_key INT = (SELECT MAX(month_end_date_key) FROM dw.fact_open_item_monthly);

SELECT
    (SELECT COUNT(DISTINCT customer_key) FROM dw.dim_customer WHERE customer_key <> -1) AS total_customers,
    (SELECT COUNT(DISTINCT item_code) FROM dw.dim_item WHERE item_key <> -1 AND is_current = 1) AS total_items,
    (SELECT COUNT(DISTINCT supplier_code) FROM dw.dim_supplier WHERE supplier_key <> -1 AND is_current = 1) AS total_suppliers,
    (SELECT COUNT(DISTINCT order_number) FROM dw.fact_sales_order_line WHERE is_revenue_recognised = 1) AS total_shipped_orders,
    (SELECT CAST(SUM(net_amount) AS DECIMAL(18, 2)) FROM dw.fact_sales_order_line WHERE is_revenue_recognised = 1) AS total_revenue,
    (SELECT CAST(SUM(line_amount) AS DECIMAL(18, 2)) FROM dw.fact_supplier_invoice_line WHERE is_duplicate_invoice = 0) AS total_procurement_spend,
    (SELECT CAST(SUM(closing_value) AS DECIMAL(18, 2)) FROM dw.fact_inventory_daily WHERE date_key = @as_of_date_key) AS ending_inventory_value,
    (SELECT CAST(SUM(open_amount) AS DECIMAL(18, 2)) FROM dw.fact_open_item_monthly WHERE month_end_date_key = @last_me_key AND item_class = 'AR') AS open_ar_latest_me,
    (SELECT CAST(SUM(open_amount) AS DECIMAL(18, 2)) FROM dw.fact_open_item_monthly WHERE month_end_date_key = @last_me_key AND item_class = 'AP') AS open_ap_latest_me;
GO


-- ============================================================================
-- SECTION 2: SALES, TOP CUSTOMERS & TOP PRODUCTS
-- (Note: Product/customer gross_profit uses line-level cogs_amount already
--  populated on dw.fact_sales_order_line from SALES_SHIPMENT movements.)
-- ============================================================================

-- 2.1 Top 20 Customers by Revenue, Gross Profit, Orders & Average Order Value
;WITH cust_sales AS (
    SELECT
        c.customer_code,
        c.segment,
        c.city,
        c.state_code,
        c.region,
        COUNT(DISTINCT f.order_number) AS order_count,
        SUM(f.quantity) AS units_bought,
        SUM(f.gross_amount) AS gross_sales,
        SUM(f.discount_amount) AS discount_amount,
        SUM(f.net_amount) AS net_revenue,
        SUM(f.gross_profit) AS gross_profit
    FROM dw.fact_sales_order_line f
    INNER JOIN dw.dim_customer c ON c.customer_key = f.customer_key
    WHERE f.is_revenue_recognised = 1
    GROUP BY c.customer_code, c.segment, c.city, c.state_code, c.region
)
SELECT TOP (20)
    ROW_NUMBER() OVER (ORDER BY net_revenue DESC) AS revenue_rank,
    customer_code,
    segment,
    city,
    state_code,
    region,
    order_count,
    CAST(units_bought AS DECIMAL(18, 0)) AS units_bought,
    CAST(net_revenue AS DECIMAL(18, 2)) AS net_revenue,
    CAST(100.0 * net_revenue / NULLIF(SUM(net_revenue) OVER (), 0) AS DECIMAL(6, 3)) AS share_of_revenue_pct,
    CAST(net_revenue / NULLIF(order_count, 0) AS DECIMAL(18, 2)) AS avg_order_value,
    CAST(100.0 * discount_amount / NULLIF(gross_sales, 0) AS DECIMAL(6, 2)) AS avg_discount_pct,
    CAST(gross_profit AS DECIMAL(18, 2)) AS gross_profit,
    CAST(100.0 * gross_profit / NULLIF(net_revenue, 0) AS DECIMAL(6, 2)) AS gross_margin_pct
FROM cust_sales
ORDER BY net_revenue DESC;
GO


-- 2.2 Top 20 Customers with Highest Lost/At-Risk Order Value (Canceled + Fraud)
SELECT TOP (20)
    c.customer_code,
    c.segment,
    c.state_code,
    c.region,
    COUNT(DISTINCT f.order_number) AS total_orders,
    COUNT(DISTINCT CASE WHEN f.is_canceled = 1 THEN f.order_number END) AS canceled_orders,
    COUNT(DISTINCT CASE WHEN f.is_suspected_fraud = 1 THEN f.order_number END) AS fraud_orders,
    CAST(SUM(CASE WHEN f.is_canceled = 1 THEN f.net_amount ELSE 0 END) AS DECIMAL(18, 2)) AS canceled_value,
    CAST(SUM(CASE WHEN f.is_suspected_fraud = 1 THEN f.net_amount ELSE 0 END) AS DECIMAL(18, 2)) AS fraud_value,
    CAST(SUM(CASE WHEN f.is_canceled = 1 OR f.is_suspected_fraud = 1 THEN f.net_amount ELSE 0 END) AS DECIMAL(18, 2)) AS total_at_risk_value
FROM dw.fact_sales_order_line f
INNER JOIN dw.dim_customer c ON c.customer_key = f.customer_key
GROUP BY c.customer_code, c.segment, c.state_code, c.region
HAVING SUM(CASE WHEN f.is_canceled = 1 OR f.is_suspected_fraud = 1 THEN 1 ELSE 0 END) > 0
ORDER BY total_at_risk_value DESC;
GO


-- 2.3 Top 20 Products by Sales Revenue (with Pareto Cumulative Share & ABC Tier)
;WITH prod_sales AS (
    SELECT
        i.item_code,
        i.item_name,
        i.category_name,
        i.product_department_name,
        i.make_buy_flag,
        COUNT(DISTINCT f.order_number) AS order_count,
        SUM(f.quantity) AS units_sold,
        SUM(f.gross_amount) AS gross_sales,
        SUM(f.discount_amount) AS discount_amount,
        SUM(f.net_amount) AS net_revenue,
        SUM(f.cogs_amount) AS cogs,
        SUM(f.gross_profit) AS gross_profit
    FROM dw.fact_sales_order_line f
    INNER JOIN dw.dim_item i ON i.item_key = f.item_key
    WHERE f.is_revenue_recognised = 1
    GROUP BY i.item_code, i.item_name, i.category_name, i.product_department_name, i.make_buy_flag
),
ranked AS (
    SELECT
        *,
        SUM(net_revenue) OVER (ORDER BY net_revenue DESC ROWS UNBOUNDED PRECEDING)
            / NULLIF(SUM(net_revenue) OVER (), 0) AS cum_share
    FROM prod_sales
)
SELECT TOP (20)
    ROW_NUMBER() OVER (ORDER BY net_revenue DESC) AS revenue_rank,
    item_code,
    item_name,
    category_name,
    product_department_name,
    make_buy_flag,
    order_count,
    CAST(units_sold AS DECIMAL(18, 0)) AS units_sold,
    CAST(net_revenue AS DECIMAL(18, 2)) AS net_revenue,
    CAST(100.0 * net_revenue / NULLIF(SUM(net_revenue) OVER (), 0) AS DECIMAL(6, 2)) AS share_pct,
    CAST(100.0 * cum_share AS DECIMAL(6, 2)) AS cumulative_share_pct,
    CASE WHEN cum_share <= 0.80 THEN 'A' WHEN cum_share <= 0.95 THEN 'B' ELSE 'C' END AS abc_tier,
    CAST(gross_profit AS DECIMAL(18, 2)) AS gross_profit,
    CAST(100.0 * gross_profit / NULLIF(net_revenue, 0) AS DECIMAL(6, 2)) AS gross_margin_pct,
    CAST(100.0 * discount_amount / NULLIF(gross_sales, 0) AS DECIMAL(6, 2)) AS avg_discount_pct
FROM ranked
ORDER BY net_revenue DESC;
GO


-- 2.4 Bottom 15 Products by Gross Profit Margin % (Margin Erosion Watchlist)
SELECT TOP (15)
    i.item_code,
    i.item_name,
    i.category_name,
    i.product_department_name,
    i.make_buy_flag,
    CAST(SUM(f.quantity) AS DECIMAL(18, 0)) AS units_sold,
    CAST(SUM(f.net_amount) AS DECIMAL(18, 2)) AS net_revenue,
    CAST(SUM(f.cogs_amount) AS DECIMAL(18, 2)) AS cogs,
    CAST(SUM(f.gross_profit) AS DECIMAL(18, 2)) AS gross_profit,
    CAST(100.0 * SUM(f.gross_profit) / NULLIF(SUM(f.net_amount), 0) AS DECIMAL(6, 2)) AS gross_margin_pct,
    CAST(100.0 * SUM(f.discount_amount) / NULLIF(SUM(f.gross_amount), 0) AS DECIMAL(6, 2)) AS avg_discount_pct
FROM dw.fact_sales_order_line f
INNER JOIN dw.dim_item i ON i.item_key = f.item_key
WHERE f.is_revenue_recognised = 1
GROUP BY i.item_code, i.item_name, i.category_name, i.product_department_name, i.make_buy_flag
ORDER BY gross_margin_pct ASC;
GO


-- 2.5 Revenue, Units & Margin by Product Department, Category & Make/Buy Flag
SELECT
    i.product_department_name,
    i.category_name,
    i.make_buy_flag,
    COUNT(DISTINCT i.item_code) AS sku_count,
    COUNT(DISTINCT f.order_number) AS shipped_orders,
    CAST(SUM(f.quantity) AS DECIMAL(18, 0)) AS units_sold,
    CAST(SUM(f.net_amount) AS DECIMAL(18, 2)) AS net_revenue,
    CAST(100.0 * SUM(f.net_amount) / NULLIF(SUM(SUM(f.net_amount)) OVER (), 0) AS DECIMAL(6, 2)) AS share_of_revenue_pct,
    CAST(SUM(f.gross_profit) AS DECIMAL(18, 2)) AS gross_profit,
    CAST(100.0 * SUM(f.gross_profit) / NULLIF(SUM(f.net_amount), 0) AS DECIMAL(6, 2)) AS gross_margin_pct
FROM dw.fact_sales_order_line f
INNER JOIN dw.dim_item i ON i.item_key = f.item_key
WHERE f.is_revenue_recognised = 1
GROUP BY i.product_department_name, i.category_name, i.make_buy_flag
ORDER BY net_revenue DESC;
GO


-- 2.6 Revenue, Discounting & Profitability by Customer Segment
SELECT
    c.segment,
    COUNT(DISTINCT c.customer_key) AS active_customers,
    COUNT(DISTINCT f.order_number) AS shipped_orders,
    CAST(SUM(f.quantity) AS DECIMAL(18, 0)) AS units_sold,
    CAST(SUM(f.net_amount) AS DECIMAL(18, 2)) AS net_revenue,
    CAST(100.0 * SUM(f.net_amount) / NULLIF(SUM(SUM(f.net_amount)) OVER (), 0) AS DECIMAL(6, 2)) AS share_of_revenue_pct,
    CAST(SUM(f.net_amount) / NULLIF(COUNT(DISTINCT f.order_number), 0) AS DECIMAL(18, 2)) AS avg_order_value,
    CAST(SUM(f.net_amount) / NULLIF(COUNT(DISTINCT c.customer_key), 0) AS DECIMAL(18, 2)) AS revenue_per_customer,
    CAST(100.0 * SUM(f.discount_amount) / NULLIF(SUM(f.gross_amount), 0) AS DECIMAL(6, 2)) AS avg_discount_pct,
    CAST(100.0 * SUM(f.gross_profit) / NULLIF(SUM(f.net_amount), 0) AS DECIMAL(6, 2)) AS gross_margin_pct
FROM dw.fact_sales_order_line f
INNER JOIN dw.dim_customer c ON c.customer_key = f.customer_key
WHERE f.is_revenue_recognised = 1
GROUP BY c.segment
ORDER BY net_revenue DESC;
GO


-- 2.7 Sales Performance by US Region & State (Top/Bottom States Visible)
SELECT
    g.region,
    g.state_code,
    g.state_name,
    g.serving_dc_code,
    COUNT(DISTINCT f.customer_key) AS active_customers,
    COUNT(DISTINCT f.order_number) AS shipped_orders,
    CAST(SUM(f.net_amount) AS DECIMAL(18, 2)) AS net_revenue,
    CAST(100.0 * SUM(f.net_amount) / NULLIF(SUM(SUM(f.net_amount)) OVER (), 0) AS DECIMAL(6, 2)) AS share_of_revenue_pct,
    CAST(SUM(f.gross_profit) AS DECIMAL(18, 2)) AS gross_profit,
    CAST(100.0 * SUM(f.gross_profit) / NULLIF(SUM(f.net_amount), 0) AS DECIMAL(6, 2)) AS gross_margin_pct
FROM dw.fact_sales_order_line f
INNER JOIN dw.dim_geography g ON g.geography_key = f.geography_key
WHERE f.is_revenue_recognised = 1
GROUP BY g.region, g.state_code, g.state_name, g.serving_dc_code
ORDER BY net_revenue DESC;
GO


-- 2.8 Seasonality Pattern (Average Monthly Sales Across Years)
;WITH monthly AS (
    SELECT
        d.[year],
        d.[month],
        d.month_name,
        COUNT(DISTINCT f.order_number) AS orders,
        SUM(f.quantity) AS units,
        SUM(f.net_amount) AS revenue
    FROM dw.fact_sales_order_line f
    INNER JOIN dw.dim_date d ON d.date_key = f.ship_date_key
    WHERE f.is_revenue_recognised = 1
    GROUP BY d.[year], d.[month], d.month_name
)
SELECT
    [month],
    month_name,
    CAST(AVG(orders * 1.0) AS DECIMAL(10, 1)) AS avg_orders,
    CAST(AVG(units) AS DECIMAL(18, 0)) AS avg_units,
    CAST(AVG(revenue) AS DECIMAL(18, 2)) AS avg_revenue,
    CAST(100.0 * AVG(revenue) / NULLIF(AVG(AVG(revenue)) OVER (), 0) AS DECIMAL(6, 1)) AS seasonality_index_100
FROM monthly
GROUP BY [month], month_name
ORDER BY [month];
GO


-- 2.9 Order Status & Payment Type Mix (Including Canceled & Suspected Fraud Impact)
SELECT
    op.order_status,
    op.payment_type,
    COUNT(DISTINCT f.order_number) AS order_count,
    CAST(SUM(f.net_amount) AS DECIMAL(18, 2)) AS order_value,
    CAST(100.0 * SUM(f.net_amount) / NULLIF(SUM(SUM(f.net_amount)) OVER (), 0) AS DECIMAL(6, 2)) AS share_of_order_value_pct,
    CAST(SUM(CASE WHEN f.is_revenue_recognised = 1 THEN f.net_amount ELSE 0 END) AS DECIMAL(18, 2)) AS recognised_revenue
FROM dw.fact_sales_order_line f
INNER JOIN dw.dim_order_profile op ON op.order_profile_key = f.order_profile_key
GROUP BY op.order_status, op.payment_type
ORDER BY order_value DESC;
GO


-- 2.10 Customer Value Tiers (Spend Quintiles / Frequency Summary)
;WITH cust AS (
    SELECT
        f.customer_key,
        COUNT(DISTINCT f.order_number) AS order_count,
        SUM(f.net_amount) AS lifetime_revenue,
        MIN(d.full_date) AS first_order_date,
        MAX(d.full_date) AS last_order_date
    FROM dw.fact_sales_order_line f
    INNER JOIN dw.dim_date d ON d.date_key = f.order_date_key
    WHERE f.is_revenue_recognised = 1
    GROUP BY f.customer_key
),
tiered AS (
    SELECT
        *,
        CASE
            WHEN order_count >= 10 THEN '4. VIP (10+ orders)'
            WHEN order_count >= 5  THEN '3. Loyal (5-9 orders)'
            WHEN order_count >= 2  THEN '2. Repeat (2-4 orders)'
            ELSE '1. One-Time (1 order)'
        END AS loyalty_tier
    FROM cust
)
SELECT
    loyalty_tier,
    COUNT(*) AS customer_count,
    CAST(100.0 * COUNT(*) / NULLIF(SUM(COUNT(*)) OVER (), 0) AS DECIMAL(6, 2)) AS pct_of_customers,
    CAST(SUM(lifetime_revenue) AS DECIMAL(18, 2)) AS total_revenue,
    CAST(100.0 * SUM(lifetime_revenue) / NULLIF(SUM(SUM(lifetime_revenue)) OVER (), 0) AS DECIMAL(6, 2)) AS pct_of_revenue,
    CAST(AVG(lifetime_revenue) AS DECIMAL(18, 2)) AS avg_ltv
FROM tiered
GROUP BY loyalty_tier
ORDER BY loyalty_tier DESC;
GO


-- ============================================================================
-- SECTION 3: FINANCE, EXPENSES, BUDGET & WORKING CAPITAL
-- ============================================================================

-- 3.1 Operating Expenses by Department and Category
-- KPI: KPI-FIN-05
SELECT
    dep.department_name,
    ec.expense_category,
    CAST(SUM(oe.expense_amount) AS DECIMAL(18, 2)) AS total_expense,
    CAST(100.0 * SUM(oe.expense_amount) / NULLIF(SUM(SUM(oe.expense_amount)) OVER (), 0) AS DECIMAL(6, 2)) AS share_of_opex_pct,
    CAST(SUM(oe.expense_amount) / NULLIF(COUNT(DISTINCT d.year_month), 0) AS DECIMAL(18, 2)) AS avg_monthly_expense
FROM dw.fact_operating_expense oe
INNER JOIN dw.dim_department dep ON dep.department_key = oe.department_key
INNER JOIN dw.dim_expense_category ec ON ec.expense_category_key = oe.expense_category_key
INNER JOIN dw.dim_date d ON d.date_key = oe.expense_date_key
GROUP BY dep.department_name, ec.expense_category
ORDER BY dep.department_name, total_expense DESC;
GO


-- 3.2 Budget vs Actual — Operating Expenses by Department & Year
-- KPI: KPI-FIN-09
;WITH op_bud AS (
    SELECT d.[year], b.department_key, SUM(b.budget_amount) AS budget_amount
    FROM dw.fact_budget b
    INNER JOIN dw.dim_date d ON d.date_key = b.budget_date_key
    WHERE b.budget_type = 'OPERATING'
    GROUP BY d.[year], b.department_key
),
op_act AS (
    SELECT d.[year], oe.department_key, SUM(oe.expense_amount) AS actual_amount
    FROM dw.fact_operating_expense oe
    INNER JOIN dw.dim_date d ON d.date_key = oe.expense_date_key
    GROUP BY d.[year], oe.department_key
)
SELECT
    ob.[year],
    dep.department_name,
    CAST(ob.budget_amount AS DECIMAL(18, 2)) AS budget_amount,
    CAST(COALESCE(oa.actual_amount, 0) AS DECIMAL(18, 2)) AS actual_amount,
    CAST(COALESCE(oa.actual_amount, 0) - ob.budget_amount AS DECIMAL(18, 2)) AS variance_amount,
    CAST(100.0 * (COALESCE(oa.actual_amount, 0) - ob.budget_amount) / NULLIF(ob.budget_amount, 0) AS DECIMAL(6, 2)) AS variance_pct,
    CASE WHEN COALESCE(oa.actual_amount, 0) > ob.budget_amount THEN 'OVER BUDGET' ELSE 'WITHIN BUDGET' END AS status
FROM op_bud ob
INNER JOIN dw.dim_department dep ON dep.department_key = ob.department_key
LEFT JOIN op_act oa ON oa.[year] = ob.[year] AND oa.department_key = ob.department_key
ORDER BY ob.[year] DESC, variance_amount DESC;
GO


-- 3.3 Budget vs Actual + Open Commitments — Purchasing by Year
-- KPIs: KPI-FIN-10, KPI-FIN-11
;WITH p_bud AS (
    SELECT d.[year], SUM(b.budget_amount) AS budget_amount
    FROM dw.fact_budget b
    INNER JOIN dw.dim_date d ON d.date_key = b.budget_date_key
    WHERE b.budget_type = 'PURCHASING'
    GROUP BY d.[year]
),
p_act AS (
    SELECT d.[year], SUM(sil.line_amount) AS invoiced_spend
    FROM dw.fact_supplier_invoice_line sil
    INNER JOIN dw.dim_date d ON d.date_key = sil.invoice_date_key
    WHERE sil.is_duplicate_invoice = 0
    GROUP BY d.[year]
),
p_com AS (
    SELECT d.[year], SUM(p2p.committed_value) AS committed_amount
    FROM dw.fact_procure_to_pay p2p
    INNER JOIN dw.dim_date d ON d.date_key = p2p.po_date_key
    INNER JOIN dw.dim_purchase_profile pp ON pp.purchase_profile_key = p2p.purchase_profile_key
    WHERE pp.is_open = 1
    GROUP BY d.[year]
)
SELECT
    pb.[year],
    CAST(pb.budget_amount AS DECIMAL(18, 2)) AS purchasing_budget,
    CAST(COALESCE(pa.invoiced_spend, 0) AS DECIMAL(18, 2)) AS invoiced_spend,
    CAST(COALESCE(pc.committed_amount, 0) AS DECIMAL(18, 2)) AS open_committed,
    CAST(COALESCE(pa.invoiced_spend, 0) + COALESCE(pc.committed_amount, 0) AS DECIMAL(18, 2)) AS total_actual_plus_committed,
    CAST(pb.budget_amount - (COALESCE(pa.invoiced_spend, 0) + COALESCE(pc.committed_amount, 0)) AS DECIMAL(18, 2)) AS remaining_budget,
    CAST(100.0 * (COALESCE(pa.invoiced_spend, 0) + COALESCE(pc.committed_amount, 0)) / NULLIF(pb.budget_amount, 0) AS DECIMAL(6, 2)) AS utilization_pct
FROM p_bud pb
LEFT JOIN p_act pa ON pa.[year] = pb.[year]
LEFT JOIN p_com pc ON pc.[year] = pb.[year]
ORDER BY pb.[year];
GO


-- 3.4 AR & AP Ageing Summary at Latest Month-End
-- KPIs: KPI-FIN-12, KPI-FIN-13
DECLARE @last_me_key INT = (SELECT MAX(month_end_date_key) FROM dw.fact_open_item_monthly);

SELECT
    d.full_date AS month_end_date,
    f.item_class,
    ab.bucket_name AS ageing_bucket,
    ab.sort_order,
    COUNT(*) AS open_invoice_count,
    CAST(SUM(f.open_amount) AS DECIMAL(18, 2)) AS open_amount,
    CAST(100.0 * SUM(f.open_amount) / NULLIF(SUM(SUM(f.open_amount)) OVER (PARTITION BY f.item_class), 0) AS DECIMAL(6, 2)) AS share_of_class_pct
FROM dw.fact_open_item_monthly f
INNER JOIN dw.dim_date d ON d.date_key = f.month_end_date_key
INNER JOIN dw.dim_ageing_bucket ab ON ab.ageing_bucket_key = f.ageing_bucket_key
WHERE f.month_end_date_key = @last_me_key
GROUP BY d.full_date, f.item_class, ab.bucket_name, ab.sort_order
ORDER BY f.item_class, ab.sort_order;
GO


-- 3.5 Top 15 Overdue Customers (AR) & Top 15 Overdue Suppliers (AP) at Latest Month-End
DECLARE @last_me_key INT = (SELECT MAX(month_end_date_key) FROM dw.fact_open_item_monthly);

SELECT TOP (15)
    'AR' AS item_class,
    c.customer_code AS party_code,
    c.segment AS party_group,
    COUNT(*) AS overdue_invoices,
    MAX(f.days_past_due) AS max_days_past_due,
    CAST(SUM(f.open_amount) AS DECIMAL(18, 2)) AS overdue_amount
FROM dw.fact_open_item_monthly f
INNER JOIN dw.dim_customer c ON c.customer_key = f.customer_key
WHERE f.month_end_date_key = @last_me_key
  AND f.item_class = 'AR'
  AND f.days_past_due > 0
GROUP BY c.customer_code, c.segment
ORDER BY overdue_amount DESC;

SELECT TOP (15)
    'AP' AS item_class,
    s.supplier_code AS party_code,
    s.supplier_name AS party_group,
    COUNT(*) AS overdue_invoices,
    MAX(f.days_past_due) AS max_days_past_due,
    CAST(SUM(f.open_amount) AS DECIMAL(18, 2)) AS overdue_amount
FROM dw.fact_open_item_monthly f
INNER JOIN dw.dim_supplier s ON s.supplier_key = f.supplier_key
WHERE f.month_end_date_key = @last_me_key
  AND f.item_class = 'AP'
  AND f.days_past_due > 0
GROUP BY s.supplier_code, s.supplier_name
ORDER BY overdue_amount DESC;
GO


-- 3.6 Monthly Cash Flow: Cash Received vs Cash Paid & Net Cash Flow
-- KPIs: KPI-FIN-14, KPI-FIN-15
;WITH cash_in AS (
    SELECT d.year_month, SUM(cr.receipt_amount) AS cash_received
    FROM dw.fact_customer_receipt cr
    INNER JOIN dw.dim_date d ON d.date_key = cr.receipt_date_key
    GROUP BY d.year_month
),
sup_pay AS (
    SELECT d.year_month, SUM(sp.payment_amount) AS supplier_payments
    FROM dw.fact_supplier_payment sp
    INNER JOIN dw.dim_date d ON d.date_key = sp.payment_date_key
    GROUP BY d.year_month
),
opex AS (
    SELECT d.year_month, SUM(oe.expense_amount) AS operating_expenses
    FROM dw.fact_operating_expense oe
    INNER JOIN dw.dim_date d ON d.date_key = oe.expense_date_key
    GROUP BY d.year_month
)
SELECT
    COALESCE(ci.year_month, sp.year_month, ox.year_month) AS year_month,
    CAST(COALESCE(ci.cash_received, 0) AS DECIMAL(18, 2)) AS cash_received,
    CAST(COALESCE(sp.supplier_payments, 0) AS DECIMAL(18, 2)) AS supplier_payments,
    CAST(COALESCE(ox.operating_expenses, 0) AS DECIMAL(18, 2)) AS opex_paid,
    CAST(COALESCE(sp.supplier_payments, 0) + COALESCE(ox.operating_expenses, 0) AS DECIMAL(18, 2)) AS total_cash_paid,
    CAST(
        COALESCE(ci.cash_received, 0)
        - (COALESCE(sp.supplier_payments, 0) + COALESCE(ox.operating_expenses, 0))
        AS DECIMAL(18, 2)
    ) AS net_cash_flow
FROM cash_in ci
FULL OUTER JOIN sup_pay sp ON sp.year_month = ci.year_month
FULL OUTER JOIN opex ox ON ox.year_month = COALESCE(ci.year_month, sp.year_month)
ORDER BY year_month;
GO


-- 3.7 Payment Discipline: Average Days to Pay & Late Payment Rate (Customers vs Suppliers)
SELECT
    'Customer Receipts (DSO proxy)' AS metric_group,
    COUNT(*) AS payment_count,
    CAST(AVG(days_to_pay * 1.0) AS DECIMAL(6, 2)) AS avg_days_to_pay,
    CAST(AVG(days_past_due * 1.0) AS DECIMAL(6, 2)) AS avg_days_past_due,
    CAST(100.0 * SUM(CASE WHEN is_late_payment = 1 THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0) AS DECIMAL(6, 2)) AS late_payment_pct,
    CAST(SUM(receipt_amount) AS DECIMAL(18, 2)) AS total_amount
FROM dw.fact_customer_receipt
UNION ALL
SELECT
    'Supplier Payments (DPO proxy)',
    COUNT(*),
    CAST(AVG(days_to_pay * 1.0) AS DECIMAL(6, 2)),
    CAST(AVG(days_past_due * 1.0) AS DECIMAL(6, 2)),
    CAST(100.0 * SUM(CASE WHEN is_late_payment = 1 THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0) AS DECIMAL(6, 2)),
    CAST(SUM(payment_amount) AS DECIMAL(18, 2))
FROM dw.fact_supplier_payment;
GO


-- 3.8 Expedite Cost Breakdown by Year (Supplier PO Expedites vs Stock Transfers)
-- KPI: KPI-FIN-07
;WITH po_exp AS (
    SELECT
        d.[year],
        SUM(CASE WHEN po.is_expedited = 1 THEN 1 ELSE 0 END) AS expedited_pos,
        SUM(po.expedite_cost) AS po_expedite_cost
    FROM dw.fact_purchase_order po
    INNER JOIN dw.dim_date d ON d.date_key = po.po_date_key
    GROUP BY d.[year]
),
tr_exp AS (
    SELECT
        d.[year],
        SUM(CASE WHEN tr.is_expedited = 1 THEN 1 ELSE 0 END) AS expedited_transfers,
        SUM(tr.expedite_cost) AS transfer_expedite_cost
    FROM dw.fact_stock_transfer tr
    INNER JOIN dw.dim_date d ON d.date_key = tr.ship_date_key
    GROUP BY d.[year]
)
SELECT
    COALESCE(p.[year], t.[year]) AS [year],
    COALESCE(p.expedited_pos, 0) AS expedited_pos,
    CAST(COALESCE(p.po_expedite_cost, 0) AS DECIMAL(18, 2)) AS po_expedite_cost,
    COALESCE(t.expedited_transfers, 0) AS expedited_transfers,
    CAST(COALESCE(t.transfer_expedite_cost, 0) AS DECIMAL(18, 2)) AS transfer_expedite_cost,
    CAST(COALESCE(p.po_expedite_cost, 0) + COALESCE(t.transfer_expedite_cost, 0) AS DECIMAL(18, 2)) AS total_expedite_cost
FROM po_exp p
FULL OUTER JOIN tr_exp t ON t.[year] = p.[year]
ORDER BY [year];
GO


-- ============================================================================
-- SECTION 4: PROCUREMENT, TOP SUPPLIERS & THREE-WAY MATCH
-- ============================================================================

-- 4.1 Top 20 Suppliers by Total Procurement Spend (Pareto Cumulative Share & Tier)
-- KPIs: KPI-PRO-01, KPI-PRO-02
;WITH sup_spend AS (
    SELECT
        s.supplier_code,
        s.supplier_name,
        s.classification,
        s.country_code,
        s.payment_terms_days,
        COUNT(DISTINCT sil.supplier_invoice_id) AS invoice_count,
        SUM(sil.line_amount) AS total_spend,
        SUM(sil.price_variance_amount) AS total_ppv
    FROM dw.fact_supplier_invoice_line sil
    INNER JOIN dw.dim_supplier s ON s.supplier_key = sil.supplier_key
    WHERE sil.is_duplicate_invoice = 0
    GROUP BY s.supplier_code, s.supplier_name, s.classification, s.country_code, s.payment_terms_days
),
ranked AS (
    SELECT
        *,
        SUM(total_spend) OVER (ORDER BY total_spend DESC ROWS UNBOUNDED PRECEDING)
            / NULLIF(SUM(total_spend) OVER (), 0) AS cum_share
    FROM sup_spend
)
SELECT TOP (20)
    ROW_NUMBER() OVER (ORDER BY total_spend DESC) AS spend_rank,
    supplier_code,
    supplier_name,
    classification,
    country_code,
    payment_terms_days,
    invoice_count,
    CAST(total_spend AS DECIMAL(18, 2)) AS total_spend,
    CAST(100.0 * total_spend / NULLIF(SUM(total_spend) OVER (), 0) AS DECIMAL(6, 2)) AS share_pct,
    CAST(100.0 * cum_share AS DECIMAL(6, 2)) AS cumulative_share_pct,
    CASE WHEN cum_share <= 0.80 THEN 'A' WHEN cum_share <= 0.95 THEN 'B' ELSE 'C' END AS abc_tier,
    CAST(total_ppv AS DECIMAL(18, 2)) AS net_ppv
FROM ranked
ORDER BY total_spend DESC;
GO


-- 4.2 Procurement Spend by Item Category & Department
-- KPI: KPI-PRO-03
SELECT
    i.product_department_name,
    i.category_name,
    i.item_type,
    COUNT(DISTINCT sil.supplier_key) AS supplier_count,
    COUNT(*) AS invoice_lines,
    CAST(SUM(sil.invoiced_quantity) AS DECIMAL(18, 0)) AS invoiced_qty,
    CAST(SUM(sil.line_amount) AS DECIMAL(18, 2)) AS total_spend,
    CAST(100.0 * SUM(sil.line_amount) / NULLIF(SUM(SUM(sil.line_amount)) OVER (), 0) AS DECIMAL(6, 2)) AS share_of_spend_pct
FROM dw.fact_supplier_invoice_line sil
INNER JOIN dw.dim_item i ON i.item_key = sil.item_key
WHERE sil.is_duplicate_invoice = 0
GROUP BY i.product_department_name, i.category_name, i.item_type
ORDER BY total_spend DESC;
GO


-- 4.3 Comprehensive Supplier Performance Scorecard
-- KPIs: KPI-PRO-02, KPI-PRO-06, KPI-PRO-08, KPI-PRO-09, KPI-PRO-10, KPI-PRO-11
-- Facts carry the SCD2 supplier version in force at the event date, so roll every version up to the
-- supplier (supplier_id) and show it against the current version's attributes.
;WITH spend AS (
    SELECT
        v.supplier_id,
        SUM(CASE WHEN f.is_duplicate_invoice = 0 THEN f.line_amount ELSE 0 END) AS total_spend,
        SUM(CASE WHEN f.is_duplicate_invoice = 0 THEN f.price_variance_amount ELSE 0 END) AS net_ppv,
        SUM(CASE WHEN f.match_status <> 'MATCHED' THEN 1 ELSE 0 END) AS exception_lines,
        SUM(CASE WHEN f.is_duplicate_invoice = 1 THEN 1 ELSE 0 END) AS duplicate_lines,
        COUNT(*) AS invoice_lines
    FROM dw.fact_supplier_invoice_line f
    INNER JOIN dw.dim_supplier v ON v.supplier_key = f.supplier_key
    GROUP BY v.supplier_id
),
gr AS (
    SELECT
        v.supplier_id,
        COUNT(*) AS receipt_lines,
        SUM(CASE WHEN f.is_on_time = 1 THEN 1 ELSE 0 END) AS on_time_lines,
        AVG(f.lead_time_days * 1.0) AS avg_lead_time_days,
        AVG(f.days_late_vs_expected * 1.0) AS avg_days_late,
        SUM(f.received_quantity) AS received_qty,
        SUM(f.rejected_quantity) AS rejected_qty
    FROM dw.fact_goods_receipt_line f
    INNER JOIN dw.dim_supplier v ON v.supplier_key = f.supplier_key
    GROUP BY v.supplier_id
)
SELECT
    s.supplier_code,
    s.supplier_name,
    s.country_code,
    s.classification,
    CAST(COALESCE(sp.total_spend, 0) AS DECIMAL(18, 2)) AS total_spend,
    COALESCE(g.receipt_lines, 0) AS receipt_lines,
    CAST(100.0 * g.on_time_lines / NULLIF(g.receipt_lines, 0) AS DECIMAL(6, 2)) AS otd_pct,
    CAST(g.avg_lead_time_days AS DECIMAL(6, 2)) AS avg_lead_time_days,
    CAST(g.avg_days_late AS DECIMAL(6, 2)) AS avg_days_late_vs_expected,
    CAST(100.0 * g.rejected_qty / NULLIF(g.received_qty, 0) AS DECIMAL(6, 2)) AS rejection_rate_pct,
    CAST(COALESCE(sp.net_ppv, 0) AS DECIMAL(18, 2)) AS net_ppv,
    CAST(100.0 * sp.exception_lines / NULLIF(sp.invoice_lines, 0) AS DECIMAL(6, 2)) AS match_exception_pct,
    COALESCE(sp.duplicate_lines, 0) AS duplicate_invoice_lines
FROM dw.dim_supplier s
LEFT JOIN spend sp ON sp.supplier_id = s.supplier_id
LEFT JOIN gr g ON g.supplier_id = s.supplier_id
WHERE s.supplier_key <> -1
  AND s.is_current = 1
ORDER BY total_spend DESC;
GO


-- 4.4 Supplier Receipt Rejections by Reason Code
-- KPI: KPI-PRO-10
SELECT
    s.supplier_code,
    s.supplier_name,
    rc.reason_code,
    rc.description AS reason_description,
    COUNT(*) AS rejected_line_count,
    CAST(SUM(gr.rejected_quantity) AS DECIMAL(18, 0)) AS total_rejected_qty
FROM dw.fact_goods_receipt_line gr
INNER JOIN dw.dim_supplier s ON s.supplier_key = gr.supplier_key
INNER JOIN dw.dim_reason_code rc ON rc.reason_code_key = gr.reason_code_key
WHERE gr.rejected_quantity > 0
GROUP BY s.supplier_code, s.supplier_name, rc.reason_code, rc.description
ORDER BY total_rejected_qty DESC;
GO


-- 4.5 Purchase Order Pipeline Status Summary
-- KPI: KPI-PRO-04
SELECT
    pp.po_status,
    pp.is_open,
    COUNT(*) AS po_count,
    CAST(SUM(po.ordered_value) AS DECIMAL(18, 2)) AS total_ordered_value,
    CAST(SUM(po.expedite_cost) AS DECIMAL(18, 2)) AS total_expedite_cost
FROM dw.fact_purchase_order po
INNER JOIN dw.dim_purchase_profile pp ON pp.purchase_profile_key = po.purchase_profile_key
GROUP BY pp.po_status, pp.is_open
ORDER BY total_ordered_value DESC;
GO


-- 4.6 Open Purchase Order Ageing Bands (as of 2019-12-31)
-- KPI: KPI-PRO-05
DECLARE @as_of_date DATE = '2019-12-31';

;WITH open_pos AS (
    SELECT
        po.po_number,
        po.po_date,
        pp.po_status,
        po.ordered_value,
        DATEDIFF(DAY, po.po_date, @as_of_date) AS age_days
    FROM dw.fact_purchase_order po
    INNER JOIN dw.dim_purchase_profile pp ON pp.purchase_profile_key = po.purchase_profile_key
    WHERE pp.po_status IN ('OPEN', 'PARTIALLY_RECEIVED')
      AND po.po_date <= @as_of_date
),
banded AS (
    SELECT
        *,
        CASE
            WHEN age_days <= 30 THEN '0-30 Days'
            WHEN age_days <= 60 THEN '31-60 Days'
            WHEN age_days <= 90 THEN '61-90 Days'
            ELSE '90+ Days'
        END AS age_band,
        CASE
            WHEN age_days <= 30 THEN 1
            WHEN age_days <= 60 THEN 2
            WHEN age_days <= 90 THEN 3
            ELSE 4
        END AS sort_order
    FROM open_pos
)
SELECT
    age_band,
    COUNT(*) AS open_po_count,
    CAST(AVG(age_days * 1.0) AS DECIMAL(8, 1)) AS avg_age_days,
    CAST(SUM(ordered_value) AS DECIMAL(18, 2)) AS ordered_value
FROM banded
GROUP BY age_band, sort_order
ORDER BY sort_order;
GO


-- 4.7 Top 20 Worst Purchase Price Variance (PPV) Supplier-Item Pairs
-- KPI: KPI-PRO-06 (positive = billed above agreed PO price)
SELECT TOP (20)
    s.supplier_code,
    s.supplier_name,
    i.item_code,
    i.item_name,
    COUNT(*) AS invoice_lines,
    CAST(SUM(sil.invoiced_quantity) AS DECIMAL(18, 0)) AS invoiced_qty,
    CAST(AVG(sil.po_unit_price) AS DECIMAL(18, 4)) AS avg_po_price,
    CAST(AVG(sil.invoiced_unit_price) AS DECIMAL(18, 4)) AS avg_invoiced_price,
    CAST(SUM((sil.invoiced_unit_price - sil.po_unit_price) * sil.invoiced_quantity) AS DECIMAL(18, 2)) AS total_ppv_amount
FROM dw.fact_supplier_invoice_line sil
INNER JOIN dw.dim_supplier s ON s.supplier_key = sil.supplier_key
INNER JOIN dw.dim_item i ON i.item_key = sil.item_key
GROUP BY s.supplier_code, s.supplier_name, i.item_code, i.item_name
HAVING ABS(SUM((sil.invoiced_unit_price - sil.po_unit_price) * sil.invoiced_quantity)) > 0
ORDER BY total_ppv_amount DESC;
GO


-- 4.8 Purchase Price Inflation: Items with Largest First-to-Last-Year Unit Price Change
-- KPI: KPI-PRO-07
;WITH yearly_price AS (
    SELECT
        i.item_code,
        i.item_name,
        i.category_name,
        d.[year],
        SUM(pol.ordered_quantity * pol.unit_price) / NULLIF(SUM(pol.ordered_quantity), 0) AS wavg_unit_price
    FROM dw.fact_purchase_order_line pol
    INNER JOIN dw.dim_item i ON i.item_key = pol.item_key
    INNER JOIN dw.dim_date d ON d.date_key = pol.po_date_key
    GROUP BY i.item_code, i.item_name, i.category_name, d.[year]
),
bounds AS (
    SELECT
        item_code,
        item_name,
        category_name,
        MIN([year]) AS first_year,
        MAX([year]) AS last_year
    FROM yearly_price
    GROUP BY item_code, item_name, category_name
)
SELECT TOP (20)
    b.item_code,
    b.item_name,
    b.category_name,
    b.first_year,
    CAST(y1.wavg_unit_price AS DECIMAL(18, 4)) AS first_year_price,
    b.last_year,
    CAST(y2.wavg_unit_price AS DECIMAL(18, 4)) AS last_year_price,
    CAST(100.0 * (y2.wavg_unit_price - y1.wavg_unit_price) / NULLIF(y1.wavg_unit_price, 0) AS DECIMAL(8, 2)) AS total_price_change_pct
FROM bounds b
INNER JOIN yearly_price y1 ON y1.item_code = b.item_code AND y1.[year] = b.first_year
INNER JOIN yearly_price y2 ON y2.item_code = b.item_code AND y2.[year] = b.last_year
WHERE b.first_year < b.last_year
ORDER BY total_price_change_pct DESC;
GO


-- 4.9 Three-Way Match Exception Summary & Top Flagged Invoice Lines
-- KPI: KPI-PRO-11
SELECT
    match_status,
    COUNT(*) AS line_count,
    CAST(100.0 * COUNT(*) / NULLIF(SUM(COUNT(*)) OVER (), 0) AS DECIMAL(6, 2)) AS pct_of_lines,
    CAST(SUM(line_amount) AS DECIMAL(18, 2)) AS total_billed,
    CAST(SUM(price_variance_amount) AS DECIMAL(18, 2)) AS price_variance_total,
    CAST(SUM(quantity_variance_amount) AS DECIMAL(18, 2)) AS qty_variance_total,
    CAST(SUM(ABS(price_variance_amount) + ABS(quantity_variance_amount)) AS DECIMAL(18, 2)) AS total_abs_variance
FROM dw.fact_supplier_invoice_line
GROUP BY match_status
ORDER BY total_abs_variance DESC;

SELECT TOP (25)
    sil.supplier_invoice_number,
    d.full_date AS invoice_date,
    s.supplier_code,
    s.supplier_name,
    i.item_code,
    sil.match_status,
    sil.is_duplicate_invoice,
    CAST(sil.line_amount AS DECIMAL(18, 2)) AS line_amount,
    CAST(sil.price_variance_amount AS DECIMAL(18, 2)) AS price_variance_amount,
    CAST(sil.quantity_variance_amount AS DECIMAL(18, 2)) AS quantity_variance_amount
FROM dw.fact_supplier_invoice_line sil
INNER JOIN dw.dim_date d ON d.date_key = sil.invoice_date_key
INNER JOIN dw.dim_supplier s ON s.supplier_key = sil.supplier_key
INNER JOIN dw.dim_item i ON i.item_key = sil.item_key
WHERE sil.match_status <> 'MATCHED'
ORDER BY (ABS(sil.price_variance_amount) + ABS(sil.quantity_variance_amount)) DESC;
GO


-- ============================================================================
-- SECTION 5: INVENTORY HEALTH, STOCKOUTS, SLOW-MOVING & TRANSFERS
-- ============================================================================

-- 5.1 Latest Inventory Snapshot by Location (PLANT & DCs)
-- KPIs: KPI-INV-01, KPI-INV-02, KPI-INV-08
DECLARE @as_of_date_key INT = (SELECT MAX(date_key) FROM dw.fact_inventory_daily);

SELECT
    d.full_date AS snapshot_date,
    l.location_code,
    l.location_type,
    l.region,
    COUNT(*) AS sku_count,
    CAST(SUM(f.closing_quantity) AS DECIMAL(18, 0)) AS total_qty_on_hand,
    CAST(SUM(f.closing_value) AS DECIMAL(18, 2)) AS total_inventory_value,
    SUM(CASE WHEN f.is_stockout = 1 THEN 1 ELSE 0 END) AS stockout_skus,
    SUM(CASE WHEN f.is_below_reorder_point = 1 THEN 1 ELSE 0 END) AS below_rop_skus,
    SUM(CASE WHEN f.days_since_last_movement >= 90 AND f.closing_quantity > 0 THEN 1 ELSE 0 END) AS slow_moving_skus
FROM dw.fact_inventory_daily f
INNER JOIN dw.dim_date d ON d.date_key = f.date_key
INNER JOIN dw.dim_location l ON l.location_key = f.location_key
WHERE f.date_key = @as_of_date_key
GROUP BY d.full_date, l.location_code, l.location_type, l.region
ORDER BY total_inventory_value DESC;
GO


-- 5.2 Annual Inventory Turnover by Category (COGS / Avg Daily Inventory Value)
-- KPI: KPI-INV-03
;WITH cogs_cat AS (
    SELECT
        d.[year],
        i.category_name,
        SUM(ABS(m.movement_value)) AS cogs
    FROM dw.fact_inventory_movement m
    INNER JOIN dw.dim_date d ON d.date_key = m.movement_date_key
    INNER JOIN dw.dim_item i ON i.item_key = m.item_key
    WHERE m.movement_type_code = 'SALES_SHIPMENT'
    GROUP BY d.[year], i.category_name
),
avg_inv AS (
    SELECT
        d.[year],
        daily.category_name,
        AVG(daily.daily_val) AS avg_inventory_value
    FROM (
        SELECT
            f.date_key,
            i.category_name,
            SUM(f.closing_value) AS daily_val
        FROM dw.fact_inventory_daily f
        INNER JOIN dw.dim_item i ON i.item_key = f.item_key
        GROUP BY f.date_key, i.category_name
    ) daily
    INNER JOIN dw.dim_date d ON d.date_key = daily.date_key
    WHERE d.[year] >= 2010
    GROUP BY d.[year], daily.category_name
)
SELECT
    a.[year],
    a.category_name,
    CAST(COALESCE(c.cogs, 0) AS DECIMAL(18, 2)) AS annual_cogs,
    CAST(a.avg_inventory_value AS DECIMAL(18, 2)) AS avg_inventory_value,
    CAST(COALESCE(c.cogs, 0) / NULLIF(a.avg_inventory_value, 0) AS DECIMAL(8, 2)) AS inventory_turnover,
    CAST(365.0 * a.avg_inventory_value / NULLIF(c.cogs, 0) AS DECIMAL(8, 1)) AS days_of_supply
FROM avg_inv a
LEFT JOIN cogs_cat c ON c.[year] = a.[year] AND c.category_name = a.category_name
WHERE a.[year] = 2019  -- Change or remove filter to view all years (2010-2019)
ORDER BY inventory_turnover ASC;
GO


-- 5.3 Top 25 Most Stocked-Out Item-Locations (All Time)
-- KPIs: KPI-INV-04, KPI-INV-05
SELECT TOP (25)
    l.location_code,
    i.item_code,
    i.item_name,
    i.category_name,
    i.item_type,
    COUNT(*) AS total_days,
    SUM(CASE WHEN f.is_stockout = 1 THEN 1 ELSE 0 END) AS stockout_days,
    CAST(100.0 * SUM(CASE WHEN f.is_stockout = 1 THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0) AS DECIMAL(6, 2)) AS stockout_rate_pct
FROM dw.fact_inventory_daily f
INNER JOIN dw.dim_item i ON i.item_key = f.item_key
INNER JOIN dw.dim_location l ON l.location_key = f.location_key
INNER JOIN dw.dim_date d ON d.date_key = f.date_key
WHERE d.[year] >= 2010
GROUP BY l.location_code, i.item_code, i.item_name, i.category_name, i.item_type
HAVING SUM(CASE WHEN f.is_stockout = 1 THEN 1 ELSE 0 END) > 0
ORDER BY stockout_days DESC;
GO


-- 5.4 Slow-Moving & Dead Stock Watchlist (90+ Days No Movement at Latest Snapshot)
-- KPIs: KPI-INV-06, KPI-INV-07
DECLARE @as_of_date_key INT = (SELECT MAX(date_key) FROM dw.fact_inventory_daily);

SELECT
    l.location_code,
    i.item_code,
    i.item_name,
    i.category_name,
    i.item_type,
    f.days_since_last_movement,
    CAST(f.closing_quantity AS DECIMAL(18, 2)) AS closing_quantity,
    CAST(f.closing_value AS DECIMAL(18, 2)) AS capital_tied_up
FROM dw.fact_inventory_daily f
INNER JOIN dw.dim_item i ON i.item_key = f.item_key
INNER JOIN dw.dim_location l ON l.location_key = f.location_key
WHERE f.date_key = @as_of_date_key
  AND f.days_since_last_movement >= 90
  AND f.closing_quantity > 0
ORDER BY f.closing_value DESC;
GO


-- 5.5 Reorder Action List (Below Reorder Point at Latest Snapshot)
-- KPI: KPI-INV-08
DECLARE @as_of_date_key INT = (SELECT MAX(date_key) FROM dw.fact_inventory_daily);

SELECT
    l.location_code,
    i.item_code,
    i.item_name,
    i.category_name,
    i.make_buy_flag,
    CAST(f.closing_quantity AS DECIMAL(18, 2)) AS closing_quantity,
    CAST(f.reorder_point AS DECIMAL(18, 2)) AS reorder_point,
    CAST(f.reorder_point - f.closing_quantity AS DECIMAL(18, 2)) AS units_below_rop,
    CAST(f.closing_value AS DECIMAL(18, 2)) AS closing_value,
    f.is_stockout
FROM dw.fact_inventory_daily f
INNER JOIN dw.dim_item i ON i.item_key = f.item_key
INNER JOIN dw.dim_location l ON l.location_key = f.location_key
WHERE f.date_key = @as_of_date_key
  AND f.is_below_reorder_point = 1
ORDER BY f.is_stockout DESC, units_below_rop DESC;
GO


-- 5.6 Monthly Inventory Investment Trend (Month-End Balance Only — Semi-Additive)
-- KPI: KPI-EXE-04
SELECT
    d.year_month,
    d.full_date AS month_end_date,
    CAST(SUM(f.closing_quantity) AS DECIMAL(18, 0)) AS total_qty_on_hand,
    CAST(SUM(f.closing_value) AS DECIMAL(18, 2)) AS ending_inventory_value,
    SUM(CASE WHEN f.is_stockout = 1 THEN 1 ELSE 0 END) AS stockout_item_locations,
    SUM(CASE WHEN f.is_below_reorder_point = 1 THEN 1 ELSE 0 END) AS below_rop_item_locations
FROM dw.fact_inventory_daily f
INNER JOIN dw.dim_date d ON d.date_key = f.date_key
WHERE d.is_month_end = 1
  AND d.[year] >= 2010
GROUP BY d.year_month, d.full_date
ORDER BY d.year_month;
GO


-- 5.7 Inter-Location Stock Transfer Performance (PLANT -> DCs)
SELECT
    fl.location_code AS from_location,
    tl.location_code AS to_location,
    COUNT(*) AS transfer_count,
    CAST(SUM(tr.quantity) AS DECIMAL(18, 0)) AS total_units_transferred,
    CAST(AVG(tr.transit_days * 1.0) AS DECIMAL(6, 2)) AS avg_transit_days,
    SUM(CASE WHEN tr.is_expedited = 1 THEN 1 ELSE 0 END) AS expedited_transfers,
    CAST(SUM(tr.expedite_cost) AS DECIMAL(18, 2)) AS total_expedite_cost
FROM dw.fact_stock_transfer tr
INNER JOIN dw.dim_location fl ON fl.location_key = tr.from_location_key
INNER JOIN dw.dim_location tl ON tl.location_key = tr.to_location_key
GROUP BY fl.location_code, tl.location_code
ORDER BY total_units_transferred DESC;
GO


-- ============================================================================
-- SECTION 6: SUPPLY CHAIN, FULFILLMENT & LOGISTICS
-- ============================================================================

-- 6.1 Order Fulfillment & Cancellation/Fraud Funnel by Year
-- KPI: KPI-SCO-01
SELECT
    d.[year],
    COUNT(DISTINCT f.order_number) AS orders_placed,
    COUNT(DISTINCT CASE WHEN f.is_revenue_recognised = 1 THEN f.order_number END) AS fulfilled_orders,
    COUNT(DISTINCT CASE WHEN f.is_canceled = 1 THEN f.order_number END) AS canceled_orders,
    COUNT(DISTINCT CASE WHEN f.is_suspected_fraud = 1 THEN f.order_number END) AS suspected_fraud_orders,
    CAST(100.0 * COUNT(DISTINCT CASE WHEN f.is_revenue_recognised = 1 THEN f.order_number END)
        / NULLIF(COUNT(DISTINCT f.order_number), 0) AS DECIMAL(6, 2)) AS fulfillment_rate_pct,
    CAST(SUM(CASE WHEN f.is_canceled = 1 THEN f.net_amount ELSE 0 END) AS DECIMAL(18, 2)) AS lost_to_cancellations,
    CAST(SUM(CASE WHEN f.is_suspected_fraud = 1 THEN f.net_amount ELSE 0 END) AS DECIMAL(18, 2)) AS lost_to_fraud
FROM dw.fact_sales_order_line f
INNER JOIN dw.dim_date d ON d.date_key = f.order_date_key
GROUP BY d.[year]
ORDER BY d.[year];
GO


-- 6.2 Ship Mode Performance: OTIF, Delivery Days & Variance
-- KPIs: KPI-SCO-02, KPI-SCO-03, KPI-SCO-04
SELECT
    sm.ship_mode,
    sm.promised_days,
    COUNT(*) AS shipments,
    CAST(100.0 * SUM(CASE WHEN s.delivery_status = 'ON_TIME' THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0) AS DECIMAL(6, 2)) AS on_time_pct,
    CAST(100.0 * SUM(CASE WHEN s.delivery_status = 'ADVANCE' THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0) AS DECIMAL(6, 2)) AS advance_pct,
    CAST(100.0 * SUM(CASE WHEN s.delivery_status IN ('ON_TIME', 'ADVANCE') THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0) AS DECIMAL(6, 2)) AS total_otd_pct,
    CAST(100.0 * SUM(CASE WHEN s.delivery_status = 'LATE' THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0) AS DECIMAL(6, 2)) AS late_pct,
    CAST(AVG(s.scheduled_ship_days * 1.0) AS DECIMAL(6, 2)) AS avg_scheduled_days,
    CAST(AVG(s.actual_ship_days * 1.0) AS DECIMAL(6, 2)) AS avg_actual_days,
    CAST(AVG(s.ship_days_variance * 1.0) AS DECIMAL(6, 2)) AS avg_days_variance
FROM dw.fact_shipment s
INNER JOIN dw.dim_ship_mode sm ON sm.ship_mode_key = s.ship_mode_key
GROUP BY sm.ship_mode, sm.promised_days
ORDER BY sm.promised_days;
GO


-- 6.3 Distribution Center (DC) Shipping & OTIF Scorecard
SELECT
    l.location_code AS ship_from_dc,
    l.region AS dc_region,
    COUNT(*) AS shipments,
    CAST(SUM(s.shipped_quantity) AS DECIMAL(18, 0)) AS units_shipped,
    CAST(100.0 * SUM(CASE WHEN s.delivery_status IN ('ON_TIME', 'ADVANCE') THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0) AS DECIMAL(6, 2)) AS otd_pct,
    CAST(100.0 * SUM(CASE WHEN s.delivery_status = 'LATE' THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0) AS DECIMAL(6, 2)) AS late_pct,
    CAST(AVG(s.actual_ship_days * 1.0) AS DECIMAL(6, 2)) AS avg_actual_days,
    CAST(AVG(s.ship_days_variance * 1.0) AS DECIMAL(6, 2)) AS avg_days_variance,
    CAST(SUM(s.freight_cost) AS DECIMAL(18, 2)) AS total_freight_cost,
    CAST(SUM(s.freight_cost) / NULLIF(COUNT(*), 0) AS DECIMAL(18, 2)) AS freight_per_shipment
FROM dw.fact_shipment s
INNER JOIN dw.dim_location l ON l.location_key = s.ship_from_location_key
GROUP BY l.location_code, l.region
ORDER BY shipments DESC;
GO


-- 6.4 Freight Economics by Destination Region & Ship Mode
-- KPIs: KPI-SCO-05, KPI-FIN-06
SELECT
    g.region,
    sm.ship_mode,
    COUNT(*) AS shipments,
    CAST(SUM(s.shipped_quantity) AS DECIMAL(18, 0)) AS units_shipped,
    CAST(SUM(s.freight_cost) AS DECIMAL(18, 2)) AS total_freight_cost,
    CAST(SUM(s.freight_cost) / NULLIF(COUNT(*), 0) AS DECIMAL(18, 2)) AS freight_per_shipment,
    CAST(SUM(s.freight_cost) / NULLIF(SUM(s.shipped_quantity), 0) AS DECIMAL(18, 2)) AS freight_per_unit
FROM dw.fact_shipment s
INNER JOIN dw.dim_geography g ON g.geography_key = s.geography_key
INNER JOIN dw.dim_ship_mode sm ON sm.ship_mode_key = s.ship_mode_key
GROUP BY g.region, sm.ship_mode
ORDER BY g.region, total_freight_cost DESC;
GO


-- 6.5 Top 20 Worst Delivery Routes (DC -> State) by Late Rate
SELECT TOP (20)
    l.location_code AS ship_from_dc,
    g.state_code,
    g.state_name,
    g.region,
    g.distance_miles,
    COUNT(*) AS shipments,
    CAST(100.0 * SUM(CASE WHEN s.delivery_status = 'LATE' THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0) AS DECIMAL(6, 2)) AS late_pct,
    CAST(AVG(s.actual_ship_days * 1.0) AS DECIMAL(6, 2)) AS avg_actual_days,
    CAST(AVG(s.ship_days_variance * 1.0) AS DECIMAL(6, 2)) AS avg_days_variance,
    CAST(SUM(s.freight_cost) / NULLIF(COUNT(*), 0) AS DECIMAL(18, 2)) AS freight_per_shipment
FROM dw.fact_shipment s
INNER JOIN dw.dim_location l ON l.location_key = s.ship_from_location_key
INNER JOIN dw.dim_geography g ON g.geography_key = s.geography_key
GROUP BY l.location_code, g.state_code, g.state_name, g.region, g.distance_miles
HAVING COUNT(*) >= 100
ORDER BY late_pct DESC, avg_days_variance DESC;
GO


-- ============================================================================
-- SECTION 7: MANUFACTURING, QUALITY & SUPPLIER-TO-PLANT DELAY IMPACT
-- ============================================================================

-- 7.1 Annual Manufacturing Summary: Attainment, Yield, Scrap & Delays
-- KPIs: KPI-SCO-06, KPI-SCO-07, KPI-SCO-08, KPI-SCO-09
SELECT
    d.[year],
    COUNT(*) AS completed_runs,
    CAST(SUM(mo.planned_quantity) AS DECIMAL(18, 0)) AS planned_qty,
    CAST(SUM(mo.good_quantity) AS DECIMAL(18, 0)) AS good_qty,
    CAST(SUM(mo.scrap_quantity) AS DECIMAL(18, 0)) AS scrap_qty,
    CAST(100.0 * SUM(mo.good_quantity) / NULLIF(SUM(mo.planned_quantity), 0) AS DECIMAL(6, 2)) AS plan_attainment_pct,
    CAST(100.0 * SUM(mo.good_quantity) / NULLIF(SUM(mo.good_quantity) + SUM(mo.scrap_quantity), 0) AS DECIMAL(6, 2)) AS yield_pct,
    CAST(100.0 * SUM(mo.scrap_quantity) / NULLIF(SUM(mo.good_quantity) + SUM(mo.scrap_quantity), 0) AS DECIMAL(6, 2)) AS scrap_rate_pct,
    CAST(SUM(mo.scrap_value) AS DECIMAL(18, 2)) AS total_scrap_value,
    CAST(AVG(mo.delay_days * 1.0) AS DECIMAL(6, 2)) AS avg_delay_days
FROM dw.fact_production_order mo
INNER JOIN dw.dim_date d ON d.date_key = mo.completion_date_key
WHERE mo.completion_date_key <> -1
GROUP BY d.[year]
ORDER BY d.[year];
GO


-- 7.2 Top 20 Finished Products by Scrap Value & Lowest Yield
-- KPIs: KPI-SCO-07, KPI-SCO-08
SELECT TOP (20)
    i.item_code,
    i.item_name,
    i.category_name,
    COUNT(*) AS production_runs,
    CAST(SUM(mo.good_quantity) AS DECIMAL(18, 0)) AS good_qty,
    CAST(SUM(mo.scrap_quantity) AS DECIMAL(18, 0)) AS scrap_qty,
    CAST(100.0 * SUM(mo.good_quantity) / NULLIF(SUM(mo.good_quantity) + SUM(mo.scrap_quantity), 0) AS DECIMAL(6, 2)) AS yield_pct,
    CAST(100.0 * SUM(mo.scrap_quantity) / NULLIF(SUM(mo.good_quantity) + SUM(mo.scrap_quantity), 0) AS DECIMAL(6, 2)) AS scrap_rate_pct,
    CAST(SUM(mo.scrap_value) AS DECIMAL(18, 2)) AS total_scrap_value
FROM dw.fact_production_order mo
INNER JOIN dw.dim_item i ON i.item_key = mo.item_key
WHERE mo.completion_date_key <> -1
GROUP BY i.item_code, i.item_name, i.category_name
ORDER BY total_scrap_value DESC;
GO


-- 7.3 Production Delays by Reason Code
-- KPI: KPI-SCO-10
SELECT
    rc.reason_code,
    rc.description AS reason_description,
    COUNT(*) AS affected_runs,
    SUM(mo.delay_days) AS total_delay_days,
    CAST(AVG(mo.delay_days * 1.0) AS DECIMAL(6, 2)) AS avg_delay_days,
    MAX(mo.delay_days) AS max_delay_days,
    CAST(SUM(mo.scrap_value) AS DECIMAL(18, 2)) AS scrap_value_on_runs
FROM dw.fact_production_order mo
INNER JOIN dw.dim_reason_code rc ON rc.reason_code_key = mo.reason_code_key
WHERE mo.delay_days > 0
GROUP BY rc.reason_code, rc.description
ORDER BY total_delay_days DESC;
GO


-- 7.4 Cross-Department Watch: Suppliers Causing Material-Shortage Production Delays
-- KPI: KPI-EXE-05 (What did a late supplier delivery cost production?)
SELECT
    ds.supplier_code,
    ds.supplier_name,
    ds.country_code,
    COUNT(*) AS delayed_production_orders,
    COUNT(DISTINCT mo.delayed_by_po_line_id) AS distinct_late_po_lines,
    SUM(mo.delay_days) AS total_production_delay_days,
    CAST(AVG(mo.delay_days * 1.0) AS DECIMAL(6, 2)) AS avg_delay_days_per_run,
    CAST(SUM(mo.planned_quantity) AS DECIMAL(18, 0)) AS impacted_planned_units
FROM dw.fact_production_order mo
INNER JOIN dw.dim_supplier ds ON ds.supplier_key = mo.delay_supplier_key
WHERE mo.delay_reason_code = 'MATERIAL_SHORTAGE'
GROUP BY ds.supplier_code, ds.supplier_name, ds.country_code
ORDER BY total_production_delay_days DESC;
GO


-- 7.5 Actual Raw Material Consumed per Good Unit vs Standard BOM
-- KPI: KPI-SCO-11 (Reads DF_ERP.mfg.bom for standard quantity_per_unit)
-- Aggregated by item_id, not item_key: dim_item is SCD2 (one key per list-price version), and orders
-- and issues pick their version by different dates.
;WITH prod_good AS (
    SELECT
        v.item_id AS product_item_id,
        SUM(mo.good_quantity) AS total_good_qty
    FROM dw.fact_production_order mo
    INNER JOIN dw.dim_item v ON v.item_key = mo.item_key
    WHERE mo.completion_date_key <> -1
    GROUP BY v.item_id
),
mat_issued AS (
    SELECT
        vp.item_id AS product_item_id,
        vc.item_id AS component_item_id,
        SUM(pi.issued_quantity) AS total_issued_qty,
        SUM(pi.issue_value) AS total_issue_value
    FROM dw.fact_production_issue pi
    INNER JOIN dw.dim_item vp ON vp.item_key = pi.product_item_key
    INNER JOIN dw.dim_item vc ON vc.item_key = pi.component_item_key
    GROUP BY vp.item_id, vc.item_id
)
SELECT TOP (30)
    p.item_code AS product_code,
    p.item_name AS product_name,
    c.item_code AS component_code,
    c.item_name AS component_name,
    CAST(pg.total_good_qty AS DECIMAL(18, 0)) AS good_units_produced,
    CAST(mi.total_issued_qty AS DECIMAL(18, 2)) AS total_material_issued,
    CAST(mi.total_issued_qty / NULLIF(pg.total_good_qty, 0) AS DECIMAL(18, 4)) AS actual_qty_per_unit,
    CAST(bom.quantity_per_unit AS DECIMAL(18, 4)) AS standard_bom_qty_per_unit,
    CAST((mi.total_issued_qty / NULLIF(pg.total_good_qty, 0)) - bom.quantity_per_unit AS DECIMAL(18, 4)) AS usage_variance_per_unit,
    CAST(100.0 * ((mi.total_issued_qty / NULLIF(pg.total_good_qty, 0)) - bom.quantity_per_unit)
        / NULLIF(bom.quantity_per_unit, 0) AS DECIMAL(8, 2)) AS usage_variance_pct
FROM mat_issued mi
INNER JOIN prod_good pg ON pg.product_item_id = mi.product_item_id
INNER JOIN dw.dim_item p ON p.item_id = mi.product_item_id AND p.is_current = 1
INNER JOIN dw.dim_item c ON c.item_id = mi.component_item_id AND c.is_current = 1
LEFT JOIN DF_ERP.mfg.bom bom
    ON bom.finished_item_id = p.item_id
   AND bom.component_item_id = c.item_id
ORDER BY ABS(100.0 * ((mi.total_issued_qty / NULLIF(pg.total_good_qty, 0)) - bom.quantity_per_unit)
    / NULLIF(bom.quantity_per_unit, 0)) DESC;
GO


-- ============================================================================
-- SECTION 8: DATA QUALITY & QUICK WAREHOUSE HEALTH CHECKS
-- ============================================================================

-- 8.1 Fact Table Row Counts at a Glance
SELECT 'dw.fact_sales_order_line' AS table_name, COUNT(*) AS row_count FROM dw.fact_sales_order_line
UNION ALL SELECT 'dw.fact_shipment', COUNT(*) FROM dw.fact_shipment
UNION ALL SELECT 'dw.fact_customer_invoice', COUNT(*) FROM dw.fact_customer_invoice
UNION ALL SELECT 'dw.fact_customer_receipt', COUNT(*) FROM dw.fact_customer_receipt
UNION ALL SELECT 'dw.fact_purchase_order', COUNT(*) FROM dw.fact_purchase_order
UNION ALL SELECT 'dw.fact_purchase_order_line', COUNT(*) FROM dw.fact_purchase_order_line
UNION ALL SELECT 'dw.fact_procure_to_pay', COUNT(*) FROM dw.fact_procure_to_pay
UNION ALL SELECT 'dw.fact_goods_receipt_line', COUNT(*) FROM dw.fact_goods_receipt_line
UNION ALL SELECT 'dw.fact_supplier_invoice_line', COUNT(*) FROM dw.fact_supplier_invoice_line
UNION ALL SELECT 'dw.fact_supplier_payment', COUNT(*) FROM dw.fact_supplier_payment
UNION ALL SELECT 'dw.fact_inventory_movement', COUNT(*) FROM dw.fact_inventory_movement
UNION ALL SELECT 'dw.fact_inventory_daily', COUNT(*) FROM dw.fact_inventory_daily
UNION ALL SELECT 'dw.fact_stock_transfer', COUNT(*) FROM dw.fact_stock_transfer
UNION ALL SELECT 'dw.fact_production_order', COUNT(*) FROM dw.fact_production_order
UNION ALL SELECT 'dw.fact_production_issue', COUNT(*) FROM dw.fact_production_issue
UNION ALL SELECT 'dw.fact_open_item_monthly', COUNT(*) FROM dw.fact_open_item_monthly
UNION ALL SELECT 'dw.fact_budget', COUNT(*) FROM dw.fact_budget
UNION ALL SELECT 'dw.fact_operating_expense', COUNT(*) FROM dw.fact_operating_expense
ORDER BY row_count DESC;
GO


-- 8.2 Unknown-Member (-1) Key Health Check (expects 0 on required business keys)
SELECT
    (SELECT COUNT(*) FROM dw.fact_sales_order_line WHERE item_key = -1 OR customer_key = -1 OR geography_key = -1) AS sol_missing_core_keys,
    (SELECT COUNT(*) FROM dw.fact_shipment WHERE customer_key = -1 OR ship_from_location_key = -1 OR ship_mode_key = -1) AS shipment_missing_core_keys,
    (SELECT COUNT(*) FROM dw.fact_supplier_invoice_line WHERE supplier_key = -1 OR item_key = -1 OR location_key = -1) AS supplier_inv_missing_core_keys,
    (SELECT COUNT(*) FROM dw.fact_goods_receipt_line WHERE supplier_key = -1 OR item_key = -1 OR location_key = -1) AS gr_missing_core_keys,
    (SELECT COUNT(*) FROM dw.fact_inventory_daily WHERE item_key = -1 OR location_key = -1) AS inv_daily_missing_core_keys,
    (SELECT COUNT(*) FROM dw.fact_production_order WHERE item_key = -1 OR location_key = -1) AS prod_order_missing_core_keys;
GO
