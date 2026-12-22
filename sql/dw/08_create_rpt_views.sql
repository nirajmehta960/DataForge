-- Creates 8 Power BI-facing reporting views under rpt.* (portable standard SQL).
-- Power BI Desktop reads ONLY rpt.* views; multi-fact KPIs aggregate by month first.
USE DF_DW;
GO

CREATE OR ALTER VIEW rpt.vw_sales_performance AS
SELECT
    f.order_line_id,
    f.order_number,
    d_ord.full_date AS order_date,
    d_ship.full_date AS ship_date,
    d_ship.year_month AS ship_year_month,
    d_ship.[year] AS ship_year,
    i.item_code,
    i.item_name,
    i.category_name,
    i.product_department_name,
    i.make_buy_flag,
    c.customer_code,
    c.segment,
    g.state_code,
    g.state_name,
    g.region,
    l.location_code AS ship_from_dc,
    sm.ship_mode,
    op.order_status,
    op.payment_type,
    f.quantity,
    f.unit_price,
    f.gross_amount,
    f.discount_amount,
    f.net_amount,
    f.cogs_amount,
    f.gross_profit,
    f.is_revenue_recognised,
    f.is_canceled,
    f.is_suspected_fraud
FROM dw.fact_sales_order_line f
INNER JOIN dw.dim_date d_ord ON d_ord.date_key = f.order_date_key
INNER JOIN dw.dim_date d_ship ON d_ship.date_key = f.ship_date_key
INNER JOIN dw.dim_item i ON i.item_key = f.item_key
INNER JOIN dw.dim_customer c ON c.customer_key = f.customer_key
INNER JOIN dw.dim_geography g ON g.geography_key = f.geography_key
INNER JOIN dw.dim_location l ON l.location_key = f.ship_from_location_key
INNER JOIN dw.dim_ship_mode sm ON sm.ship_mode_key = f.ship_mode_key
INNER JOIN dw.dim_order_profile op ON op.order_profile_key = f.order_profile_key;
GO

CREATE OR ALTER VIEW rpt.vw_shipments_and_otif AS
SELECT
    f.shipment_id,
    f.order_number,
    d_ord.full_date AS order_date,
    d_ship.full_date AS ship_date,
    d_ship.year_month AS ship_year_month,
    c.segment,
    g.state_code,
    g.state_name,
    g.region,
    l.location_code AS ship_from_dc,
    sm.ship_mode,
    sm.promised_days,
    f.shipped_quantity,
    f.scheduled_ship_days,
    f.actual_ship_days,
    f.ship_days_variance,
    f.delivery_status,
    f.freight_cost,
    f.is_fulfilled,
    f.is_late,
    f.is_on_time,
    f.is_advance
FROM dw.fact_shipment f
INNER JOIN dw.dim_date d_ord ON d_ord.date_key = f.order_date_key
INNER JOIN dw.dim_date d_ship ON d_ship.date_key = f.ship_date_key
INNER JOIN dw.dim_customer c ON c.customer_key = f.customer_key
INNER JOIN dw.dim_geography g ON g.geography_key = f.geography_key
INNER JOIN dw.dim_location l ON l.location_key = f.ship_from_location_key
INNER JOIN dw.dim_ship_mode sm ON sm.ship_mode_key = f.ship_mode_key;
GO

CREATE OR ALTER VIEW rpt.vw_procurement_p2p AS
SELECT
    gr.receipt_line_id,
    d_rec.full_date AS receipt_date,
    d_rec.year_month AS receipt_year_month,
    s.supplier_code,
    s.supplier_name,
    s.country_code,
    i.item_code,
    i.item_name,
    i.category_name,
    l.location_code,
    rc.reason_code AS rejection_reason_code,
    gr.received_quantity,
    gr.accepted_quantity,
    gr.rejected_quantity,
    gr.lead_time_days,
    gr.days_late_vs_expected,
    gr.is_on_time
FROM dw.fact_goods_receipt_line gr
INNER JOIN dw.dim_date d_rec ON d_rec.date_key = gr.receipt_date_key
INNER JOIN dw.dim_supplier s ON s.supplier_key = gr.supplier_key
INNER JOIN dw.dim_item i ON i.item_key = gr.item_key
INNER JOIN dw.dim_location l ON l.location_key = gr.location_key
INNER JOIN dw.dim_reason_code rc ON rc.reason_code_key = gr.reason_code_key;
GO

CREATE OR ALTER VIEW rpt.vw_three_way_match AS
SELECT
    f.supplier_invoice_line_id,
    f.supplier_invoice_number,
    d_inv.full_date AS invoice_date,
    d_inv.year_month AS invoice_year_month,
    s.supplier_code,
    s.supplier_name,
    s.country_code,
    i.item_code,
    i.item_name,
    i.category_name,
    l.location_code,
    f.invoiced_quantity,
    f.invoiced_unit_price,
    f.line_amount,
    f.po_unit_price,
    f.accepted_qty_total,
    f.price_variance_amount,
    f.quantity_variance_amount,
    f.is_duplicate_invoice,
    f.match_status
FROM dw.fact_supplier_invoice_line f
INNER JOIN dw.dim_date d_inv ON d_inv.date_key = f.invoice_date_key
INNER JOIN dw.dim_supplier s ON s.supplier_key = f.supplier_key
INNER JOIN dw.dim_item i ON i.item_key = f.item_key
INNER JOIN dw.dim_location l ON l.location_key = f.location_key;
GO

CREATE OR ALTER VIEW rpt.vw_inventory_daily AS
SELECT
    d.full_date AS snapshot_date,
    d.year_month,
    d.is_month_end,
    i.item_code,
    i.item_name,
    i.category_name,
    i.product_department_name,
    i.item_type,
    l.location_code,
    l.location_type,
    f.closing_quantity,
    f.closing_value,
    f.reorder_point,
    f.days_since_last_movement,
    f.is_stockout,
    f.is_below_reorder_point
FROM dw.fact_inventory_daily f
INNER JOIN dw.dim_date d ON d.date_key = f.date_key
INNER JOIN dw.dim_item i ON i.item_key = f.item_key
INNER JOIN dw.dim_location l ON l.location_key = f.location_key;
GO

CREATE OR ALTER VIEW rpt.vw_manufacturing AS
SELECT
    mo.production_order_id,
    mo.production_order_number,
    d_start.full_date AS planned_start_date,
    d_done.full_date AS completion_date,
    d_done.year_month AS completion_year_month,
    i.item_code,
    i.item_name,
    i.category_name,
    l.location_code,
    rc.reason_code AS delay_reason_code,
    ds.supplier_code AS delay_supplier_code,
    ds.supplier_name AS delay_supplier_name,
    mo.delayed_by_po_line_id,
    mo.status,
    mo.planned_quantity,
    mo.good_quantity,
    mo.scrap_quantity,
    mo.scrap_value,
    mo.delay_days
FROM dw.fact_production_order mo
INNER JOIN dw.dim_date d_start ON d_start.date_key = mo.planned_start_date_key
INNER JOIN dw.dim_date d_done ON d_done.date_key = mo.completion_date_key
INNER JOIN dw.dim_item i ON i.item_key = mo.item_key
INNER JOIN dw.dim_location l ON l.location_key = mo.location_key
INNER JOIN dw.dim_reason_code rc ON rc.reason_code_key = mo.reason_code_key
INNER JOIN dw.dim_supplier ds ON ds.supplier_key = mo.delay_supplier_key;
GO

CREATE OR ALTER VIEW rpt.vw_finance_ar_ap_cash AS
SELECT
    d.full_date AS month_end_date,
    d.year_month,
    f.item_class,
    f.invoice_id,
    s.supplier_code,
    s.supplier_name,
    c.customer_code,
    c.segment,
    g.state_code,
    g.region,
    ab.bucket_name AS ageing_bucket,
    ab.sort_order AS ageing_sort_order,
    f.days_past_due,
    f.open_amount
FROM dw.fact_open_item_monthly f
INNER JOIN dw.dim_date d ON d.date_key = f.month_end_date_key
INNER JOIN dw.dim_supplier s ON s.supplier_key = f.supplier_key
INNER JOIN dw.dim_customer c ON c.customer_key = f.customer_key
INNER JOIN dw.dim_geography g ON g.geography_key = f.geography_key
INNER JOIN dw.dim_ageing_bucket ab ON ab.ageing_bucket_key = f.ageing_bucket_key;
GO

CREATE OR ALTER VIEW rpt.vw_budget_vs_actual AS
WITH op_act AS (
    SELECT
        d.year_month,
        oe.department_key,
        SUM(oe.expense_amount) AS actual_amount
    FROM dw.fact_operating_expense oe
    INNER JOIN dw.dim_date d ON d.date_key = oe.expense_date_key
    GROUP BY d.year_month, oe.department_key
),
pur_act AS (
    SELECT
        d.year_month,
        SUM(sil.line_amount) AS actual_amount
    FROM dw.fact_supplier_invoice_line sil
    INNER JOIN dw.dim_date d ON d.date_key = sil.invoice_date_key
    WHERE sil.is_duplicate_invoice = 0
    GROUP BY d.year_month
),
pur_com AS (
    SELECT
        d.year_month,
        SUM(p2p.committed_value) AS committed_amount
    FROM dw.fact_procure_to_pay p2p
    INNER JOIN dw.dim_date d ON d.date_key = p2p.po_date_key
    INNER JOIN dw.dim_purchase_profile pp ON pp.purchase_profile_key = p2p.purchase_profile_key
    WHERE pp.is_open = 1
    GROUP BY d.year_month
)
SELECT
    d.full_date AS budget_month,
    d.year_month,
    dep.department_name,
    b.budget_type,
    b.budget_amount,
    CASE
        WHEN b.budget_type = 'OPERATING' THEN COALESCE(oa.actual_amount, 0.00)
        ELSE COALESCE(pa.actual_amount, 0.00)
    END AS actual_amount,
    CASE
        WHEN b.budget_type = 'PURCHASING' THEN COALESCE(pc.committed_amount, 0.00)
        ELSE 0.00
    END AS committed_amount
FROM dw.fact_budget b
INNER JOIN dw.dim_date d ON d.date_key = b.budget_date_key
INNER JOIN dw.dim_department dep ON dep.department_key = b.department_key
LEFT JOIN op_act oa ON oa.year_month = d.year_month AND oa.department_key = b.department_key
LEFT JOIN pur_act pa ON pa.year_month = d.year_month
LEFT JOIN pur_com pc ON pc.year_month = d.year_month;
GO
