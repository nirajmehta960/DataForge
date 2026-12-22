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
LEFT JOIN dw.dim_supplier ds ON ds.supplier_id = po.supplier_id AND po.po_date BETWEEN ds.effective_from AND ds.effective_to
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
LEFT JOIN dw.dim_supplier ds ON ds.supplier_id = po.supplier_id AND po.po_date BETWEEN ds.effective_from AND ds.effective_to
LEFT JOIN dw.dim_item di ON di.item_id = pol.item_id AND po.po_date BETWEEN di.effective_from AND di.effective_to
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
    -- Duplicate (-DUP) invoices are billing errors, not spend against the PO line.
    SELECT sil.po_line_id, SUM(sil.invoiced_quantity) AS inv_qty, SUM(sil.line_amount) AS inv_val
    FROM DF_ERP.fin.supplier_invoice_line sil
    INNER JOIN DF_ERP.fin.supplier_invoice si ON si.supplier_invoice_id = sil.supplier_invoice_id
    WHERE si.supplier_invoice_number NOT LIKE '%-DUP'
    GROUP BY sil.po_line_id
) inv ON inv.po_line_id = pol.po_line_id
LEFT JOIN dw.dim_supplier ds ON ds.supplier_id = po.supplier_id AND po.po_date BETWEEN ds.effective_from AND ds.effective_to
LEFT JOIN dw.dim_item di ON di.item_id = pol.item_id AND po.po_date BETWEEN di.effective_from AND di.effective_to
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
LEFT JOIN dw.dim_supplier ds ON ds.supplier_id = po.supplier_id AND gr.receipt_date BETWEEN ds.effective_from AND ds.effective_to
LEFT JOIN dw.dim_item di ON di.item_id = pol.item_id AND gr.receipt_date BETWEEN di.effective_from AND di.effective_to
LEFT JOIN dw.dim_location dl ON dl.location_id = gr.location_id
LEFT JOIN dw.dim_reason_code drc ON drc.reason_code = grl.rejection_reason_code;
GO

-- Three-way match (KPI-PRO-11). Supplier invoices bill individual receipts, and a PO line can be
-- received (and invoiced) several times, so each invoice line is matched cumulatively at PO-line level:
--   cum_invoiced_qty = non-duplicate quantity invoiced on the PO line up to and including this line
--   accepted_qty_asof = quantity accepted on the PO line on or before this invoice date
--   excess_qty        = MAX(0, cum_invoiced_qty - accepted_qty_asof)
-- The quantity variance of a line is the over-billed quantity it adds (excess_qty minus the previous
-- line's excess_qty, floored at 0), so earlier over-billing is not re-flagged on later invoices.
-- Duplicate (-DUP) invoices are excluded from the cumulative totals and classified as DUPLICATE.
TRUNCATE TABLE dw.fact_supplier_invoice_line;
;WITH tol AS (
    SELECT qty_tolerance_units, price_tolerance_pct
    FROM etl.match_tolerance
    WHERE tolerance_id = 1
),
sil_base AS (
    SELECT
        sil.supplier_invoice_line_id,
        sil.supplier_invoice_id,
        sil.po_line_id,
        sil.invoiced_quantity,
        sil.unit_price,
        sil.line_amount,
        si.supplier_id,
        si.supplier_invoice_number,
        si.invoice_date,
        CASE WHEN si.supplier_invoice_number LIKE '%-DUP' THEN 1 ELSE 0 END AS is_dup
    FROM DF_ERP.fin.supplier_invoice_line sil
    INNER JOIN DF_ERP.fin.supplier_invoice si ON si.supplier_invoice_id = sil.supplier_invoice_id
),
sil_cum AS (
    SELECT
        b.*,
        SUM(CASE WHEN b.is_dup = 0 THEN b.invoiced_quantity ELSE 0 END) OVER (
            PARTITION BY b.po_line_id
            ORDER BY b.invoice_date, b.supplier_invoice_line_id
            ROWS UNBOUNDED PRECEDING
        ) AS cum_invoiced_qty,
        a.accepted_qty_asof
    FROM sil_base b
    CROSS APPLY (
        SELECT COALESCE(SUM(grl.accepted_quantity), 0) AS accepted_qty_asof
        FROM DF_ERP.[proc].goods_receipt_line grl
        INNER JOIN DF_ERP.[proc].goods_receipt gr ON gr.receipt_id = grl.receipt_id
        WHERE grl.po_line_id = b.po_line_id
          AND gr.receipt_date <= b.invoice_date
    ) a
),
sil_excess AS (
    SELECT
        c.*,
        CASE WHEN c.is_dup = 1 THEN NULL
             WHEN c.cum_invoiced_qty > c.accepted_qty_asof THEN c.cum_invoiced_qty - c.accepted_qty_asof
             ELSE 0
        END AS excess_qty
    FROM sil_cum c
),
sil_match AS (
    SELECT
        e.*,
        CASE WHEN e.is_dup = 1 THEN 0
             WHEN e.excess_qty - COALESCE(LAG(e.excess_qty) OVER (
                      PARTITION BY e.po_line_id, e.is_dup
                      ORDER BY e.invoice_date, e.supplier_invoice_line_id), 0) > 0
                 THEN e.excess_qty - COALESCE(LAG(e.excess_qty) OVER (
                      PARTITION BY e.po_line_id, e.is_dup
                      ORDER BY e.invoice_date, e.supplier_invoice_line_id), 0)
             ELSE 0
        END AS qty_over
    FROM sil_excess e
)
INSERT INTO dw.fact_supplier_invoice_line (
    supplier_invoice_line_id, supplier_invoice_id, supplier_invoice_number, po_line_id,
    invoice_date_key, supplier_key, item_key, location_key,
    invoiced_quantity, invoiced_unit_price, line_amount, po_unit_price,
    accepted_qty_total, price_variance_amount, quantity_variance_amount,
    is_duplicate_invoice, match_status
)
SELECT
    m.supplier_invoice_line_id,
    m.supplier_invoice_id,
    m.supplier_invoice_number,
    m.po_line_id,
    YEAR(m.invoice_date) * 10000 + MONTH(m.invoice_date) * 100 + DAY(m.invoice_date),
    COALESCE(ds.supplier_key, -1),
    COALESCE(di.item_key, -1),
    COALESCE(dl.location_key, -1),
    m.invoiced_quantity,
    m.unit_price,
    m.line_amount,
    pol.unit_price,
    m.accepted_qty_asof,
    CAST(ROUND((m.unit_price - pol.unit_price) * m.invoiced_quantity, 2) AS DECIMAL(18, 2)),
    CAST(ROUND(m.qty_over * pol.unit_price, 2) AS DECIMAL(18, 2)),
    m.is_dup,
    CASE
        WHEN m.is_dup = 1 THEN 'DUPLICATE'
        WHEN ABS(m.unit_price - pol.unit_price) > pol.unit_price * t.price_tolerance_pct
         AND m.qty_over > t.qty_tolerance_units
            THEN 'BOTH_VARIANCE'
        WHEN ABS(m.unit_price - pol.unit_price) > pol.unit_price * t.price_tolerance_pct
            THEN 'PRICE_VARIANCE'
        WHEN m.qty_over > t.qty_tolerance_units
            THEN 'QTY_VARIANCE'
        ELSE 'MATCHED'
    END
FROM sil_match m
INNER JOIN DF_ERP.[proc].purchase_order_line pol ON pol.po_line_id = m.po_line_id
INNER JOIN DF_ERP.[proc].purchase_order po ON po.po_id = pol.po_id
CROSS JOIN tol t
LEFT JOIN dw.dim_supplier ds ON ds.supplier_id = m.supplier_id AND m.invoice_date BETWEEN ds.effective_from AND ds.effective_to
LEFT JOIN dw.dim_item di ON di.item_id = pol.item_id AND m.invoice_date BETWEEN di.effective_from AND di.effective_to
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
LEFT JOIN dw.dim_supplier ds ON ds.supplier_id = si.supplier_id AND sp.payment_date BETWEEN ds.effective_from AND ds.effective_to;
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
