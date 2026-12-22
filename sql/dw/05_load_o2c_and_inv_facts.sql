-- Loads order-to-cash and core inventory fact tables into DF_DW from DF_ERP.
USE DF_DW;
GO

TRUNCATE TABLE dw.fact_sales_order_line;
INSERT INTO dw.fact_sales_order_line (
    order_line_id, order_id, order_number, order_date_key, ship_date_key,
    item_key, customer_key, geography_key, ship_from_location_key,
    ship_mode_key, order_profile_key, quantity, unit_price, gross_amount,
    discount_amount, net_amount, cogs_amount, gross_profit,
    is_revenue_recognised, is_canceled, is_suspected_fraud
)
SELECT
    ol.order_line_id,
    o.order_id,
    o.order_number,
    YEAR(o.order_datetime) * 10000 + MONTH(o.order_datetime) * 100 + DAY(o.order_datetime),
    COALESCE(YEAR(sh.ship_datetime) * 10000 + MONTH(sh.ship_datetime) * 100 + DAY(sh.ship_datetime), -1),
    COALESCE(di.item_key, -1),
    COALESCE(dc.customer_key, -1),
    COALESCE(dg.geography_key, -1),
    COALESCE(dl.location_key, -1),
    COALESCE(dsm.ship_mode_key, -1),
    COALESCE(dop.order_profile_key, -1),
    ol.quantity,
    ol.unit_price,
    CAST(ROUND(ol.quantity * ol.unit_price, 2) AS DECIMAL(18, 2)),
    ol.discount_amount,
    ol.net_amount,
    COALESCE(ABS(tx.cogs_val), 0.00),
    CASE WHEN sh.shipment_id IS NOT NULL THEN ol.net_amount - COALESCE(ABS(tx.cogs_val), 0.00) ELSE 0.00 END,
    CASE WHEN sh.shipment_id IS NOT NULL THEN 1 ELSE 0 END,
    CASE WHEN o.order_status = 'CANCELED' THEN 1 ELSE 0 END,
    CASE WHEN o.order_status = 'SUSPECTED_FRAUD' THEN 1 ELSE 0 END
FROM DF_ERP.sales.sales_order_line ol
INNER JOIN DF_ERP.sales.sales_order o ON o.order_id = ol.order_id
LEFT JOIN DF_ERP.sales.shipment sh ON sh.order_id = o.order_id
LEFT JOIN (
    SELECT order_line_id, SUM(value) AS cogs_val
    FROM DF_ERP.inv.inventory_transaction
    WHERE transaction_type = 'SALES_SHIPMENT'
    GROUP BY order_line_id
) tx ON tx.order_line_id = ol.order_line_id
LEFT JOIN dw.dim_item di ON di.item_id = ol.item_id AND CAST(o.order_datetime AS DATE) BETWEEN di.effective_from AND di.effective_to
LEFT JOIN dw.dim_customer dc ON dc.customer_id = o.customer_id
LEFT JOIN dw.dim_geography dg ON dg.state_code = dc.state_code
LEFT JOIN dw.dim_location dl ON dl.location_id = sh.ship_from_location_id
LEFT JOIN dw.dim_ship_mode dsm ON dsm.ship_mode = sh.ship_mode
LEFT JOIN dw.dim_order_profile dop ON dop.order_status = o.order_status AND dop.payment_type = o.payment_type;
GO

TRUNCATE TABLE dw.fact_shipment;
INSERT INTO dw.fact_shipment (
    shipment_id, order_id, order_number, order_date_key, ship_date_key,
    customer_key, geography_key, ship_from_location_key, ship_mode_key,
    order_profile_key, shipped_quantity, scheduled_ship_days, actual_ship_days,
    ship_days_variance, delivery_status, freight_cost,
    is_fulfilled, is_late, is_on_time, is_advance
)
SELECT
    sh.shipment_id,
    sh.order_id,
    o.order_number,
    YEAR(o.order_datetime) * 10000 + MONTH(o.order_datetime) * 100 + DAY(o.order_datetime),
    YEAR(sh.ship_datetime) * 10000 + MONTH(sh.ship_datetime) * 100 + DAY(sh.ship_datetime),
    COALESCE(dc.customer_key, -1),
    COALESCE(dg.geography_key, -1),
    COALESCE(dl.location_key, -1),
    COALESCE(dsm.ship_mode_key, -1),
    COALESCE(dop.order_profile_key, -1),
    COALESCE(ol.total_qty, 0),
    sh.scheduled_ship_days,
    sh.actual_ship_days,
    sh.actual_ship_days - sh.scheduled_ship_days,
    sh.delivery_status,
    sh.freight_cost,
    -- Shipped and not canceled / suspected fraud (sales.shipment allows one complete shipment per order).
    CASE WHEN o.order_status IN ('CANCELED', 'SUSPECTED_FRAUD') THEN 0 ELSE 1 END,
    CASE WHEN sh.delivery_status = 'LATE' THEN 1 ELSE 0 END,
    CASE WHEN sh.delivery_status = 'ON_TIME' THEN 1 ELSE 0 END,
    CASE WHEN sh.delivery_status = 'ADVANCE' THEN 1 ELSE 0 END
FROM DF_ERP.sales.shipment sh
INNER JOIN DF_ERP.sales.sales_order o ON o.order_id = sh.order_id
LEFT JOIN (
    SELECT order_id, SUM(quantity) AS total_qty
    FROM DF_ERP.sales.sales_order_line
    GROUP BY order_id
) ol ON ol.order_id = sh.order_id
LEFT JOIN dw.dim_customer dc ON dc.customer_id = o.customer_id
LEFT JOIN dw.dim_geography dg ON dg.state_code = dc.state_code
LEFT JOIN dw.dim_location dl ON dl.location_id = sh.ship_from_location_id
LEFT JOIN dw.dim_ship_mode dsm ON dsm.ship_mode = sh.ship_mode
LEFT JOIN dw.dim_order_profile dop ON dop.order_status = o.order_status AND dop.payment_type = o.payment_type;
GO

TRUNCATE TABLE dw.fact_customer_invoice;
INSERT INTO dw.fact_customer_invoice (
    customer_invoice_id, invoice_number, shipment_id, invoice_date_key,
    due_date_key, customer_key, geography_key, invoice_amount, terms_days, is_paid
)
SELECT
    ci.customer_invoice_id,
    ci.invoice_number,
    ci.shipment_id,
    YEAR(ci.invoice_date) * 10000 + MONTH(ci.invoice_date) * 100 + DAY(ci.invoice_date),
    YEAR(ci.due_date) * 10000 + MONTH(ci.due_date) * 100 + DAY(ci.due_date),
    COALESCE(dc.customer_key, -1),
    COALESCE(dg.geography_key, -1),
    ci.amount,
    DATEDIFF(DAY, ci.invoice_date, ci.due_date),
    CASE WHEN cr.customer_receipt_id IS NOT NULL THEN 1 ELSE 0 END
FROM DF_ERP.fin.customer_invoice ci
INNER JOIN DF_ERP.sales.shipment sh ON sh.shipment_id = ci.shipment_id
INNER JOIN DF_ERP.sales.sales_order o ON o.order_id = sh.order_id
LEFT JOIN DF_ERP.fin.customer_receipt cr ON cr.customer_invoice_id = ci.customer_invoice_id
LEFT JOIN dw.dim_customer dc ON dc.customer_id = o.customer_id
LEFT JOIN dw.dim_geography dg ON dg.state_code = dc.state_code;
GO

TRUNCATE TABLE dw.fact_customer_receipt;
INSERT INTO dw.fact_customer_receipt (
    customer_receipt_id, customer_invoice_id, receipt_date_key,
    customer_key, geography_key, receipt_amount,
    days_to_pay, days_past_due, is_late_payment
)
SELECT
    cr.customer_receipt_id,
    cr.customer_invoice_id,
    YEAR(cr.receipt_date) * 10000 + MONTH(cr.receipt_date) * 100 + DAY(cr.receipt_date),
    COALESCE(dc.customer_key, -1),
    COALESCE(dg.geography_key, -1),
    cr.amount,
    -- Days from invoice to cash. Rule (m): CONSUMER customers pay at order, before the invoice is
    -- issued at shipment, so their collection time is 0 (prepaid), not a negative number of days.
    CASE WHEN cr.receipt_date > ci.invoice_date THEN DATEDIFF(DAY, ci.invoice_date, cr.receipt_date) ELSE 0 END,
    CASE WHEN cr.receipt_date > ci.due_date THEN DATEDIFF(DAY, ci.due_date, cr.receipt_date) ELSE 0 END,
    CASE WHEN cr.receipt_date > ci.due_date THEN 1 ELSE 0 END
FROM DF_ERP.fin.customer_receipt cr
INNER JOIN DF_ERP.fin.customer_invoice ci ON ci.customer_invoice_id = cr.customer_invoice_id
INNER JOIN DF_ERP.sales.shipment sh ON sh.shipment_id = ci.shipment_id
INNER JOIN DF_ERP.sales.sales_order o ON o.order_id = sh.order_id
LEFT JOIN dw.dim_customer dc ON dc.customer_id = o.customer_id
LEFT JOIN dw.dim_geography dg ON dg.state_code = dc.state_code;
GO

TRUNCATE TABLE dw.fact_inventory_movement;
INSERT INTO dw.fact_inventory_movement (
    transaction_id, movement_date_key, item_key, location_key,
    movement_type_key, movement_type_code, quantity, unit_cost,
    movement_value, average_cost_after
)
SELECT
    tx.transaction_id,
    YEAR(tx.transaction_date) * 10000 + MONTH(tx.transaction_date) * 100 + DAY(tx.transaction_date),
    COALESCE(di.item_key, -1),
    COALESCE(dl.location_key, -1),
    COALESCE(dmt.movement_type_key, -1),
    tx.transaction_type,
    tx.quantity,
    tx.unit_cost,
    tx.value,
    tx.average_cost_after
FROM DF_ERP.inv.inventory_transaction tx
LEFT JOIN dw.dim_item di ON di.item_id = tx.item_id AND tx.transaction_date BETWEEN di.effective_from AND di.effective_to
LEFT JOIN dw.dim_location dl ON dl.location_id = tx.location_id
LEFT JOIN dw.dim_movement_type dmt ON dmt.movement_type_code = tx.transaction_type;
GO

TRUNCATE TABLE dw.fact_stock_transfer;
INSERT INTO dw.fact_stock_transfer (
    transfer_id, transfer_number, ship_date_key, receipt_date_key,
    item_key, from_location_key, to_location_key,
    quantity, transit_days, expedite_cost, is_expedited
)
SELECT
    tr.transfer_id,
    tr.transfer_number,
    YEAR(tr.ship_date) * 10000 + MONTH(tr.ship_date) * 100 + DAY(tr.ship_date),
    COALESCE(YEAR(tr.receipt_date) * 10000 + MONTH(tr.receipt_date) * 100 + DAY(tr.receipt_date), -1),
    COALESCE(di.item_key, -1),
    COALESCE(fl.location_key, -1),
    COALESCE(tl.location_key, -1),
    tr.quantity,
    CASE WHEN tr.receipt_date IS NOT NULL THEN DATEDIFF(DAY, tr.ship_date, tr.receipt_date) ELSE NULL END,
    tr.expedite_cost,
    tr.is_expedited
FROM DF_ERP.inv.stock_transfer tr
LEFT JOIN dw.dim_item di ON di.item_id = tr.item_id AND tr.ship_date BETWEEN di.effective_from AND di.effective_to
LEFT JOIN dw.dim_location fl ON fl.location_id = tr.from_location_id
LEFT JOIN dw.dim_location tl ON tl.location_id = tr.to_location_id;
GO

INSERT INTO etl.load_run (step_name, rows_loaded)
VALUES ('05_load_o2c_and_inv_facts', (SELECT COUNT(*) FROM dw.fact_sales_order_line));
GO
