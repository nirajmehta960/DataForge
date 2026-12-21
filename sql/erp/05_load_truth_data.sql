-- Loads all 32 clean CSV files from data\processed\truth\ into DF_ERP in FK-safe order.
-- Before running in SSMS:
--   1. Make sure scripts 01 through 04 in sql\erp\ have already succeeded.
--   2. Press Ctrl+H in SSMS and replace C:\PATH_TO_REPO with your local clone path
--      (for example C:\Users\you\EnterpriseFlow). Do not add a trailing backslash.
--   3. Press F5 to execute. Safe for a fresh DF_ERP database.
-- Note: data\raw\extracts\ holds the intentionally dirty CSVs (DQ01-DQ17) for Phase 5 ETL practice.

USE DF_ERP;
GO

-- 1. Reference tables (ref)
BULK INSERT ref.state FROM 'C:\PATH_TO_REPO\data\processed\truth\ref.state.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT ref.location FROM 'C:\PATH_TO_REPO\data\processed\truth\ref.location.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT ref.product_department FROM 'C:\PATH_TO_REPO\data\processed\truth\ref.product_department.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT ref.item_category FROM 'C:\PATH_TO_REPO\data\processed\truth\ref.item_category.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT ref.item FROM 'C:\PATH_TO_REPO\data\processed\truth\ref.item.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT ref.department FROM 'C:\PATH_TO_REPO\data\processed\truth\ref.department.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT ref.reason_code FROM 'C:\PATH_TO_REPO\data\processed\truth\ref.reason_code.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT ref.service_area FROM 'C:\PATH_TO_REPO\data\processed\truth\ref.service_area.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT ref.freight_rate FROM 'C:\PATH_TO_REPO\data\processed\truth\ref.freight_rate.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

-- 2. Procurement tables ([proc])
BULK INSERT [proc].supplier FROM 'C:\PATH_TO_REPO\data\processed\truth\proc.supplier.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT [proc].supplier_item FROM 'C:\PATH_TO_REPO\data\processed\truth\proc.supplier_item.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT [proc].purchase_order FROM 'C:\PATH_TO_REPO\data\processed\truth\proc.purchase_order.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT [proc].purchase_order_line FROM 'C:\PATH_TO_REPO\data\processed\truth\proc.purchase_order_line.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT [proc].goods_receipt FROM 'C:\PATH_TO_REPO\data\processed\truth\proc.goods_receipt.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT [proc].goods_receipt_line FROM 'C:\PATH_TO_REPO\data\processed\truth\proc.goods_receipt_line.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

-- 3. Manufacturing tables (mfg)
BULK INSERT mfg.bom FROM 'C:\PATH_TO_REPO\data\processed\truth\mfg.bom.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT mfg.production_order FROM 'C:\PATH_TO_REPO\data\processed\truth\mfg.production_order.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT mfg.production_issue FROM 'C:\PATH_TO_REPO\data\processed\truth\mfg.production_issue.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

-- 4. Inventory setup and transfers (inv)
BULK INSERT inv.item_location_policy FROM 'C:\PATH_TO_REPO\data\processed\truth\inv.item_location_policy.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT inv.stock_transfer FROM 'C:\PATH_TO_REPO\data\processed\truth\inv.stock_transfer.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

-- 5. Sales and logistics tables (sales)
BULK INSERT sales.customer FROM 'C:\PATH_TO_REPO\data\processed\truth\sales.customer.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT sales.sales_order FROM 'C:\PATH_TO_REPO\data\processed\truth\sales.sales_order.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT sales.sales_order_line FROM 'C:\PATH_TO_REPO\data\processed\truth\sales.sales_order_line.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT sales.shipment FROM 'C:\PATH_TO_REPO\data\processed\truth\sales.shipment.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

-- 6. Inventory movements (after all five referenced parent tables are loaded)
BULK INSERT inv.inventory_transaction FROM 'C:\PATH_TO_REPO\data\processed\truth\inv.inventory_transaction.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

-- 7. Finance tables (fin)
BULK INSERT fin.supplier_invoice FROM 'C:\PATH_TO_REPO\data\processed\truth\fin.supplier_invoice.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT fin.supplier_invoice_line FROM 'C:\PATH_TO_REPO\data\processed\truth\fin.supplier_invoice_line.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT fin.supplier_payment FROM 'C:\PATH_TO_REPO\data\processed\truth\fin.supplier_payment.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT fin.customer_invoice FROM 'C:\PATH_TO_REPO\data\processed\truth\fin.customer_invoice.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT fin.customer_receipt FROM 'C:\PATH_TO_REPO\data\processed\truth\fin.customer_receipt.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT fin.budget FROM 'C:\PATH_TO_REPO\data\processed\truth\fin.budget.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);

BULK INSERT fin.operating_expense FROM 'C:\PATH_TO_REPO\data\processed\truth\fin.operating_expense.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', KEEPNULLS, TABLOCK);
GO

-- 8. Row-count verification query (compare against docs/phases_0_to_4_plan.md section 5)
SELECT 'ref.state' AS table_name, COUNT(*) AS row_count FROM ref.state
UNION ALL SELECT 'ref.location', COUNT(*) FROM ref.location
UNION ALL SELECT 'ref.product_department', COUNT(*) FROM ref.product_department
UNION ALL SELECT 'ref.item_category', COUNT(*) FROM ref.item_category
UNION ALL SELECT 'ref.item', COUNT(*) FROM ref.item
UNION ALL SELECT 'ref.department', COUNT(*) FROM ref.department
UNION ALL SELECT 'ref.reason_code', COUNT(*) FROM ref.reason_code
UNION ALL SELECT 'ref.service_area', COUNT(*) FROM ref.service_area
UNION ALL SELECT 'ref.freight_rate', COUNT(*) FROM ref.freight_rate
UNION ALL SELECT 'proc.supplier', COUNT(*) FROM [proc].supplier
UNION ALL SELECT 'proc.supplier_item', COUNT(*) FROM [proc].supplier_item
UNION ALL SELECT 'proc.purchase_order', COUNT(*) FROM [proc].purchase_order
UNION ALL SELECT 'proc.purchase_order_line', COUNT(*) FROM [proc].purchase_order_line
UNION ALL SELECT 'proc.goods_receipt', COUNT(*) FROM [proc].goods_receipt
UNION ALL SELECT 'proc.goods_receipt_line', COUNT(*) FROM [proc].goods_receipt_line
UNION ALL SELECT 'mfg.bom', COUNT(*) FROM mfg.bom
UNION ALL SELECT 'mfg.production_order', COUNT(*) FROM mfg.production_order
UNION ALL SELECT 'mfg.production_issue', COUNT(*) FROM mfg.production_issue
UNION ALL SELECT 'inv.item_location_policy', COUNT(*) FROM inv.item_location_policy
UNION ALL SELECT 'inv.stock_transfer', COUNT(*) FROM inv.stock_transfer
UNION ALL SELECT 'inv.inventory_transaction', COUNT(*) FROM inv.inventory_transaction
UNION ALL SELECT 'sales.customer', COUNT(*) FROM sales.customer
UNION ALL SELECT 'sales.sales_order', COUNT(*) FROM sales.sales_order
UNION ALL SELECT 'sales.sales_order_line', COUNT(*) FROM sales.sales_order_line
UNION ALL SELECT 'sales.shipment', COUNT(*) FROM sales.shipment
UNION ALL SELECT 'fin.supplier_invoice', COUNT(*) FROM fin.supplier_invoice
UNION ALL SELECT 'fin.supplier_invoice_line', COUNT(*) FROM fin.supplier_invoice_line
UNION ALL SELECT 'fin.supplier_payment', COUNT(*) FROM fin.supplier_payment
UNION ALL SELECT 'fin.customer_invoice', COUNT(*) FROM fin.customer_invoice
UNION ALL SELECT 'fin.customer_receipt', COUNT(*) FROM fin.customer_receipt
UNION ALL SELECT 'fin.budget', COUNT(*) FROM fin.budget
UNION ALL SELECT 'fin.operating_expense', COUNT(*) FROM fin.operating_expense;
GO
