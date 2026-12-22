-- Loads manufacturing facts, daily inventory snapshot (~1.47M rows), and monthly AP/AR open items.
USE DF_DW;
GO

TRUNCATE TABLE dw.fact_production_order;
INSERT INTO dw.fact_production_order (
    production_order_id, production_order_number, planned_start_date_key,
    completion_date_key, item_key, location_key, reason_code_key,
    delay_supplier_key, delayed_by_po_line_id, status, delay_reason_code,
    planned_quantity, good_quantity, scrap_quantity, scrap_value, delay_days
)
SELECT
    mo.production_order_id,
    mo.production_order_number,
    YEAR(mo.planned_start_date) * 10000 + MONTH(mo.planned_start_date) * 100 + DAY(mo.planned_start_date),
    COALESCE(YEAR(mo.completion_date) * 10000 + MONTH(mo.completion_date) * 100 + DAY(mo.completion_date), -1),
    COALESCE(di.item_key, -1),
    COALESCE(dl.location_key, -1),
    COALESCE(drc.reason_code_key, -1),
    COALESCE(ds.supplier_key, -1),
    mo.delayed_by_po_line_id,
    mo.status,
    mo.delay_reason_code,
    mo.planned_quantity,
    mo.good_quantity,
    mo.scrap_quantity,
    CAST(ROUND(mo.scrap_quantity * COALESCE(pr.unit_cost, 0.0), 2) AS DECIMAL(18, 2)),
    mo.delay_days
FROM DF_ERP.mfg.production_order mo
LEFT JOIN (
    SELECT production_order_id, AVG(unit_cost) AS unit_cost
    FROM DF_ERP.inv.inventory_transaction
    WHERE transaction_type = 'PRODUCTION_RECEIPT'
    GROUP BY production_order_id
) pr ON pr.production_order_id = mo.production_order_id
LEFT JOIN DF_ERP.[proc].purchase_order_line pol ON pol.po_line_id = mo.delayed_by_po_line_id
LEFT JOIN DF_ERP.[proc].purchase_order po ON po.po_id = pol.po_id
LEFT JOIN dw.dim_item di ON di.item_id = mo.item_id AND mo.planned_start_date BETWEEN di.effective_from AND di.effective_to
LEFT JOIN dw.dim_location dl ON dl.location_id = mo.location_id
LEFT JOIN dw.dim_reason_code drc ON drc.reason_code = mo.delay_reason_code
LEFT JOIN dw.dim_supplier ds ON ds.supplier_id = po.supplier_id AND po.po_date BETWEEN ds.effective_from AND ds.effective_to;
GO

TRUNCATE TABLE dw.fact_production_issue;
INSERT INTO dw.fact_production_issue (
    production_issue_id, production_order_id, issue_date_key,
    product_item_key, component_item_key, location_key,
    issued_quantity, issue_value
)
SELECT
    pi.production_issue_id,
    pi.production_order_id,
    YEAR(pi.issue_date) * 10000 + MONTH(pi.issue_date) * 100 + DAY(pi.issue_date),
    COALESCE(dpi.item_key, -1),
    COALESCE(dci.item_key, -1),
    COALESCE(dl.location_key, -1),
    pi.issued_quantity,
    COALESCE(ABS(tx.val), 0.00)
FROM DF_ERP.mfg.production_issue pi
INNER JOIN DF_ERP.mfg.production_order mo ON mo.production_order_id = pi.production_order_id
LEFT JOIN (
    SELECT production_issue_id, SUM(value) AS val
    FROM DF_ERP.inv.inventory_transaction
    WHERE transaction_type = 'PRODUCTION_ISSUE'
    GROUP BY production_issue_id
) tx ON tx.production_issue_id = pi.production_issue_id
LEFT JOIN dw.dim_item dpi ON dpi.item_id = mo.item_id AND pi.issue_date BETWEEN dpi.effective_from AND dpi.effective_to
LEFT JOIN dw.dim_item dci ON dci.item_id = pi.component_item_id AND pi.issue_date BETWEEN dci.effective_from AND dci.effective_to
LEFT JOIN dw.dim_location dl ON dl.location_id = mo.location_id;
GO

-- Daily inventory snapshot (402 item-locations x 3,653 days = ~1.47M rows)
TRUNCATE TABLE dw.fact_inventory_daily;
;WITH daily_mov AS (
    SELECT
        item_id,
        location_id,
        transaction_date,
        SUM(quantity) AS net_qty,
        SUM(value) AS net_val
    FROM DF_ERP.inv.inventory_transaction
    GROUP BY item_id, location_id, transaction_date
),
spine AS (
    SELECT
        d.date_key,
        d.full_date,
        p.item_id,
        p.location_id,
        p.reorder_point,
        COALESCE(m.net_qty, 0) AS net_qty,
        COALESCE(m.net_val, 0) AS net_val,
        CASE WHEN m.net_qty IS NOT NULL THEN d.full_date ELSE NULL END AS mov_date
    FROM DF_ERP.inv.item_location_policy p
    CROSS JOIN dw.dim_date d
    LEFT JOIN daily_mov m
        ON m.item_id = p.item_id
       AND m.location_id = p.location_id
       AND m.transaction_date = d.full_date
    WHERE d.full_date BETWEEN '2009-12-31' AND '2019-12-31'
),
running AS (
    SELECT
        date_key,
        full_date,
        item_id,
        location_id,
        reorder_point,
        SUM(net_qty) OVER (PARTITION BY item_id, location_id ORDER BY full_date ROWS UNBOUNDED PRECEDING) AS closing_qty,
        SUM(net_val) OVER (PARTITION BY item_id, location_id ORDER BY full_date ROWS UNBOUNDED PRECEDING) AS closing_val,
        MAX(mov_date) OVER (PARTITION BY item_id, location_id ORDER BY full_date ROWS UNBOUNDED PRECEDING) AS last_mov_date
    FROM spine
)
INSERT INTO dw.fact_inventory_daily (
    date_key, item_key, location_key, closing_quantity, closing_value,
    reorder_point, days_since_last_movement, is_stockout, is_below_reorder_point
)
SELECT
    r.date_key,
    COALESCE(di.item_key, -1),
    COALESCE(dl.location_key, -1),
    r.closing_qty,
    r.closing_val,
    r.reorder_point,
    COALESCE(DATEDIFF(DAY, r.last_mov_date, r.full_date), 0),
    CASE WHEN r.closing_qty <= 0 THEN 1 ELSE 0 END,
    CASE WHEN r.closing_qty < r.reorder_point THEN 1 ELSE 0 END
FROM running r
LEFT JOIN dw.dim_item di ON di.item_id = r.item_id AND r.full_date BETWEEN di.effective_from AND di.effective_to
LEFT JOIN dw.dim_location dl ON dl.location_id = r.location_id;
GO

-- Monthly AP and AR open items with ageing buckets (KPI-FIN-12, KPI-FIN-13)
TRUNCATE TABLE dw.fact_open_item_monthly;
;WITH month_ends AS (
    SELECT date_key, full_date AS month_end
    FROM dw.dim_date
    WHERE is_month_end = 1 AND full_date BETWEEN '2010-01-31' AND '2019-12-31'
),
ap_inv AS (
    SELECT
        si.supplier_invoice_id,
        si.supplier_id,
        si.invoice_date,
        si.due_date,
        sp.payment_date,
        SUM(sil.line_amount) AS invoice_amount
    FROM DF_ERP.fin.supplier_invoice si
    INNER JOIN DF_ERP.fin.supplier_invoice_line sil ON sil.supplier_invoice_id = si.supplier_invoice_id
    LEFT JOIN DF_ERP.fin.supplier_payment sp ON sp.supplier_invoice_id = si.supplier_invoice_id
    GROUP BY si.supplier_invoice_id, si.supplier_id, si.invoice_date, si.due_date, sp.payment_date
),
open_ap AS (
    SELECT
        me.date_key AS month_end_date_key,
        'AP' AS item_class,
        a.supplier_invoice_id AS invoice_id,
        COALESCE(ds.supplier_key, -1) AS supplier_key,
        -1 AS customer_key,
        -1 AS geography_key,
        CASE WHEN me.month_end > a.due_date THEN DATEDIFF(DAY, a.due_date, me.month_end) ELSE 0 END AS days_past_due,
        a.invoice_amount AS open_amount
    FROM month_ends me
    INNER JOIN ap_inv a
        ON a.invoice_date <= me.month_end
       AND (a.payment_date IS NULL OR a.payment_date > me.month_end)
    LEFT JOIN dw.dim_supplier ds ON ds.supplier_id = a.supplier_id AND me.month_end BETWEEN ds.effective_from AND ds.effective_to
),
open_ar AS (
    SELECT
        me.date_key AS month_end_date_key,
        'AR' AS item_class,
        ci.customer_invoice_id AS invoice_id,
        -1 AS supplier_key,
        COALESCE(dc.customer_key, -1) AS customer_key,
        COALESCE(dg.geography_key, -1) AS geography_key,
        CASE WHEN me.month_end > ci.due_date THEN DATEDIFF(DAY, ci.due_date, me.month_end) ELSE 0 END AS days_past_due,
        ci.amount AS open_amount
    FROM month_ends me
    INNER JOIN DF_ERP.fin.customer_invoice ci
        ON ci.invoice_date <= me.month_end
    INNER JOIN DF_ERP.sales.shipment sh ON sh.shipment_id = ci.shipment_id
    INNER JOIN DF_ERP.sales.sales_order o ON o.order_id = sh.order_id
    LEFT JOIN DF_ERP.fin.customer_receipt cr ON cr.customer_invoice_id = ci.customer_invoice_id
    LEFT JOIN dw.dim_customer dc ON dc.customer_id = o.customer_id
    LEFT JOIN dw.dim_geography dg ON dg.state_code = dc.state_code
    WHERE cr.receipt_date IS NULL OR cr.receipt_date > me.month_end
),
all_open AS (
    SELECT * FROM open_ap
    UNION ALL
    SELECT * FROM open_ar
)
INSERT INTO dw.fact_open_item_monthly (
    month_end_date_key, item_class, invoice_id, supplier_key, customer_key,
    geography_key, ageing_bucket_key, days_past_due, open_amount
)
SELECT
    ao.month_end_date_key,
    ao.item_class,
    ao.invoice_id,
    ao.supplier_key,
    ao.customer_key,
    ao.geography_key,
    COALESCE(ab.ageing_bucket_key, -1),
    ao.days_past_due,
    ao.open_amount
FROM all_open ao
LEFT JOIN dw.dim_ageing_bucket ab
    ON ao.days_past_due >= ab.min_days_past_due
   AND (ab.max_days_past_due IS NULL OR ao.days_past_due <= ab.max_days_past_due)
   AND ab.ageing_bucket_key <> -1;
GO

INSERT INTO etl.load_run (step_name, rows_loaded)
VALUES ('07_load_mfg_and_snapshot_facts', (SELECT COUNT(*) FROM dw.fact_inventory_daily));
GO
