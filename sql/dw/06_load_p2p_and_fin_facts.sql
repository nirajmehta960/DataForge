-- Loads procure-to-pay (including three-way match), budget, and operating expense facts.
USE DF_DW;
GO

TRUNCATE TABLE dw.fact_purchase_order;
INSERT INTO dw.fact_purchase_order (
    po_key, po_number, po_date, po_date_key, expected_date_key,
    supplier_key, location_key, purchase_profile_key,
    ordered_value, expedite_cost, is_expedited
)
SELECT
    po.po_id,
    po.po_number,
    po.po_date,
    YEAR(po.po_date) * 10000 + MONTH(po.po_date) * 100 + DAY(po.po_date),
    YEAR(po.expected_delivery_date) * 10000 + MONTH(po.expected_delivery_date) * 100 + DAY(po.expected_delivery_date),
    COALESCE(ds.supplier_key, -1),
    COALESCE(dl.location_key, -1),
    COALESCE(dpp.purchase_profile_key, -1),
    COALESCE(pol.ord_val, 0.00),
    po.expedite_cost,
    po.is_expedited
FROM DF_ERP.[proc].purchase_order po
LEFT JOIN (
    SELECT po_id, CAST(ROUND(SUM((ordered_quantity - canceled_quantity) * unit_price), 2) AS DECIMAL(18, 2)) AS ord_val
    FROM DF_ERP.[proc].purchase_order_line
    GROUP BY po_id
) pol ON pol.po_id = po.po_id
LEFT JOIN dw.dim_supplier ds ON ds.supplier_id = po.supplier_id AND ds.is_current = 1
LEFT JOIN dw.dim_location dl ON dl.location_id = po.location_id
LEFT JOIN dw.dim_purchase_profile dpp ON dpp.po_status = po.status;
GO

TRUNCATE TABLE dw.fact_purchase_order_line;
INSERT INTO dw.fact_purchase_order_line (
    po_line_id, po_id, po_number, po_date_key, supplier_key, item_key,
    location_key, purchase_profile_key, ordered_quantity, canceled_quantity,
    unit_price, ordered_amount
)
SELECT
    pol.po_line_id,
    po.po_id,
    po.po_number,
    YEAR(po.po_date) * 10000 + MONTH(po.po_date) * 100 + DAY(po.po_date),
    COALESCE(ds.supplier_key, -1),
    COALESCE(di.item_key, -1),
    COALESCE(dl.location_key, -1),
    COALESCE(dpp.purchase_profile_key, -1),
    pol.ordered_quantity,
    pol.canceled_quantity,
    pol.unit_price,
    CAST(ROUND(pol.ordered_quantity * pol.unit_price, 2) AS DECIMAL(18, 2))
FROM DF_ERP.[proc].purchase_order_line pol
INNER JOIN DF_ERP.[proc].purchase_order po ON po.po_id = pol.po_id
LEFT JOIN dw.dim_supplier ds ON ds.supplier_id = po.supplier_id AND ds.is_current = 1
LEFT JOIN dw.dim_item di ON di.item_id = pol.item_id AND di.is_current = 1
LEFT JOIN dw.dim_location dl ON dl.location_id = po.location_id
LEFT JOIN dw.dim_purchase_profile dpp ON dpp.po_status = po.status;
GO

TRUNCATE TABLE dw.fact_procure_to_pay;
INSERT INTO dw.fact_procure_to_pay (
    po_line_id, po_date_key, supplier_key, item_key, location_key,
    purchase_profile_key, ordered_quantity, canceled_quantity,
    accepted_quantity, invoiced_quantity, ordered_value, invoiced_value, committed_value
)
SELECT
    pol.po_line_id,
    YEAR(po.po_date) * 10000 + MONTH(po.po_date) * 100 + DAY(po.po_date),
    COALESCE(ds.supplier_key, -1),
    COALESCE(di.item_key, -1),
    COALESCE(dl.location_key, -1),
    COALESCE(dpp.purchase_profile_key, -1),
    pol.ordered_quantity,
    pol.canceled_quantity,
    COALESCE(gr.acc_qty, 0),
    COALESCE(inv.inv_qty, 0),
    CAST(ROUND((pol.ordered_quantity - pol.canceled_quantity) * pol.unit_price, 2) AS DECIMAL(18, 2)),
    COALESCE(inv.inv_val, 0.00),
    CASE
        WHEN ROUND((pol.ordered_quantity - pol.canceled_quantity) * pol.unit_price, 2) - COALESCE(inv.inv_val, 0.00) > 0
        THEN CAST(ROUND((pol.ordered_quantity - pol.canceled_quantity) * pol.unit_price, 2) - COALESCE(inv.inv_val, 0.00) AS DECIMAL(18, 2))
        ELSE 0.00
    END
FROM DF_ERP.[proc].purchase_order_line pol
INNER JOIN DF_ERP.[proc].purchase_order po ON po.po_id = pol.po_id
LEFT JOIN (
    SELECT po_line_id, SUM(accepted_quantity) AS acc_qty
    FROM DF_ERP.[proc].goods_receipt_line
    GROUP BY po_line_id
) gr ON gr.po_line_id = pol.po_line_id
LEFT JOIN (
    SELECT po_line_id, SUM(invoiced_quantity) AS inv_qty, SUM(line_amount) AS inv_val
    FROM DF_ERP.fin.supplier_invoice_line
    GROUP BY po_line_id
) inv ON inv.po_line_id = pol.po_line_id
LEFT JOIN dw.dim_supplier ds ON ds.supplier_id = po.supplier_id AND ds.is_current = 1
LEFT JOIN dw.dim_item di ON di.item_id = pol.item_id AND di.is_current = 1
LEFT JOIN dw.dim_location dl ON dl.location_id = po.location_id
LEFT JOIN dw.dim_purchase_profile dpp ON dpp.po_status = po.status;
GO

TRUNCATE TABLE dw.fact_goods_receipt_line;
INSERT INTO dw.fact_goods_receipt_line (
    receipt_line_id, receipt_id, po_line_id, receipt_date_key,
    supplier_key, item_key, location_key, reason_code_key,
    received_quantity, accepted_quantity, rejected_quantity,
    lead_time_days, days_late_vs_expected, is_on_time
)
SELECT
    grl.receipt_line_id,
    gr.receipt_id,
    grl.po_line_id,
    YEAR(gr.receipt_date) * 10000 + MONTH(gr.receipt_date) * 100 + DAY(gr.receipt_date),
    COALESCE(ds.supplier_key, -1),
    COALESCE(di.item_key, -1),
    COALESCE(dl.location_key, -1),
    COALESCE(drc.reason_code_key, -1),
    grl.received_quantity,
    grl.accepted_quantity,
    grl.rejected_quantity,
    DATEDIFF(DAY, po.po_date, gr.receipt_date),
    DATEDIFF(DAY, po.expected_delivery_date, gr.receipt_date),
    CASE WHEN gr.receipt_date <= po.expected_delivery_date THEN 1 ELSE 0 END
FROM DF_ERP.[proc].goods_receipt_line grl
INNER JOIN DF_ERP.[proc].goods_receipt gr ON gr.receipt_id = grl.receipt_id
INNER JOIN DF_ERP.[proc].purchase_order_line pol ON pol.po_line_id = grl.po_line_id
INNER JOIN DF_ERP.[proc].purchase_order po ON po.po_id = pol.po_id
LEFT JOIN dw.dim_supplier ds ON ds.supplier_id = po.supplier_id AND ds.is_current = 1
LEFT JOIN dw.dim_item di ON di.item_id = pol.item_id AND di.is_current = 1
LEFT JOIN dw.dim_location dl ON dl.location_id = gr.location_id
LEFT JOIN dw.dim_reason_code drc ON drc.reason_code = grl.rejection_reason_code;
GO

TRUNCATE TABLE dw.fact_supplier_invoice_line;
;WITH tol AS (
    SELECT qty_tolerance_units, price_tolerance_pct
    FROM etl.match_tolerance
    WHERE tolerance_id = 1
),
gr_tot AS (
    SELECT po_line_id, SUM(accepted_quantity) AS accepted_qty_total
    FROM DF_ERP.[proc].goods_receipt_line
    GROUP BY po_line_id
)
INSERT INTO dw.fact_supplier_invoice_line (
    supplier_invoice_line_id, supplier_invoice_id, supplier_invoice_number, po_line_id,
    invoice_date_key, supplier_key, item_key, location_key,
    invoiced_quantity, invoiced_unit_price, line_amount, po_unit_price,
    accepted_qty_total, price_variance_amount, quantity_variance_amount,
    is_duplicate_invoice, match_status
)
SELECT
    sil.supplier_invoice_line_id,
    si.supplier_invoice_id,
    si.supplier_invoice_number,
    sil.po_line_id,
    YEAR(si.invoice_date) * 10000 + MONTH(si.invoice_date) * 100 + DAY(si.invoice_date),
    COALESCE(ds.supplier_key, -1),
    COALESCE(di.item_key, -1),
    COALESCE(dl.location_key, -1),
    sil.invoiced_quantity,
    sil.unit_price,
    sil.line_amount,
    pol.unit_price,
    COALESCE(g.accepted_qty_total, 0),
    CAST(ROUND((sil.unit_price - pol.unit_price) * sil.invoiced_quantity, 2) AS DECIMAL(18, 2)),
    CAST(ROUND((sil.invoiced_quantity - COALESCE(g.accepted_qty_total, 0)) * pol.unit_price, 2) AS DECIMAL(18, 2)),
    CASE WHEN si.supplier_invoice_number LIKE '%-DUP' THEN 1 ELSE 0 END,
    CASE
        WHEN si.supplier_invoice_number LIKE '%-DUP' THEN 'DUPLICATE'
        WHEN ABS(sil.unit_price - pol.unit_price) > pol.unit_price * t.price_tolerance_pct
         AND ABS(sil.invoiced_quantity - COALESCE(g.accepted_qty_total, 0)) > t.qty_tolerance_units
            THEN 'BOTH_VARIANCE'
        WHEN ABS(sil.unit_price - pol.unit_price) > pol.unit_price * t.price_tolerance_pct
            THEN 'PRICE_VARIANCE'
        WHEN ABS(sil.invoiced_quantity - COALESCE(g.accepted_qty_total, 0)) > t.qty_tolerance_units
            THEN 'QTY_VARIANCE'
        ELSE 'MATCHED'
    END
FROM DF_ERP.fin.supplier_invoice_line sil
INNER JOIN DF_ERP.fin.supplier_invoice si ON si.supplier_invoice_id = sil.supplier_invoice_id
INNER JOIN DF_ERP.[proc].purchase_order_line pol ON pol.po_line_id = sil.po_line_id
INNER JOIN DF_ERP.[proc].purchase_order po ON po.po_id = pol.po_id
LEFT JOIN gr_tot g ON g.po_line_id = sil.po_line_id
CROSS JOIN tol t
LEFT JOIN dw.dim_supplier ds ON ds.supplier_id = si.supplier_id AND ds.is_current = 1
LEFT JOIN dw.dim_item di ON di.item_id = pol.item_id AND di.is_current = 1
LEFT JOIN dw.dim_location dl ON dl.location_id = po.location_id;
GO

TRUNCATE TABLE dw.fact_supplier_payment;
INSERT INTO dw.fact_supplier_payment (
    supplier_payment_id, supplier_invoice_id, payment_date_key,
    supplier_key, payment_amount, days_to_pay, days_past_due, is_late_payment
)
SELECT
    sp.supplier_payment_id,
    sp.supplier_invoice_id,
    YEAR(sp.payment_date) * 10000 + MONTH(sp.payment_date) * 100 + DAY(sp.payment_date),
    COALESCE(ds.supplier_key, -1),
    sp.amount,
    DATEDIFF(DAY, si.invoice_date, sp.payment_date),
    CASE WHEN sp.payment_date > si.due_date THEN DATEDIFF(DAY, si.due_date, sp.payment_date) ELSE 0 END,
    CASE WHEN sp.payment_date > si.due_date THEN 1 ELSE 0 END
FROM DF_ERP.fin.supplier_payment sp
INNER JOIN DF_ERP.fin.supplier_invoice si ON si.supplier_invoice_id = sp.supplier_invoice_id
LEFT JOIN dw.dim_supplier ds ON ds.supplier_id = si.supplier_id AND ds.is_current = 1;
GO

TRUNCATE TABLE dw.fact_budget;
INSERT INTO dw.fact_budget (
    budget_id, budget_date_key, department_key, budget_type_key, budget_type, budget_amount
)
SELECT
    b.budget_id,
    YEAR(b.budget_month) * 10000 + MONTH(b.budget_month) * 100 + DAY(b.budget_month),
    COALESCE(dd.department_key, -1),
    COALESCE(dbt.budget_type_key, -1),
    b.budget_type,
    b.budget_amount
FROM DF_ERP.fin.budget b
LEFT JOIN dw.dim_department dd ON dd.department_id = b.department_id
LEFT JOIN dw.dim_budget_type dbt ON dbt.budget_type = b.budget_type;
GO

TRUNCATE TABLE dw.fact_operating_expense;
INSERT INTO dw.fact_operating_expense (
    expense_id, expense_date_key, department_key,
    expense_category_key, expense_category, expense_amount
)
SELECT
    oe.expense_id,
    YEAR(oe.expense_date) * 10000 + MONTH(oe.expense_date) * 100 + DAY(oe.expense_date),
    COALESCE(dd.department_key, -1),
    COALESCE(dxc.expense_category_key, -1),
    oe.expense_category,
    oe.amount
FROM DF_ERP.fin.operating_expense oe
LEFT JOIN dw.dim_department dd ON dd.department_id = oe.department_id
LEFT JOIN dw.dim_expense_category dxc ON dxc.expense_category = oe.expense_category;
GO

INSERT INTO etl.load_run (step_name, rows_loaded)
VALUES ('06_load_p2p_and_fin_facts', (SELECT COUNT(*) FROM dw.fact_supplier_invoice_line));
GO
