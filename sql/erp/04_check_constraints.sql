-- Adds domain CHECK constraints for code columns and standard source_system.
USE DF_ERP;
GO

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'ck_ref_state_region')
    ALTER TABLE ref.state ADD CONSTRAINT ck_ref_state_region CHECK (region IN ('NORTHEAST', 'MIDWEST', 'SOUTH', 'WEST'));
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'ck_ref_location_location_type')
    ALTER TABLE ref.location ADD CONSTRAINT ck_ref_location_location_type CHECK (location_type IN ('PLANT', 'DC'));
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'ck_ref_item_item_type')
    ALTER TABLE ref.item ADD CONSTRAINT ck_ref_item_item_type CHECK (item_type IN ('FINISHED_GOOD', 'MERCHANDISE', 'RAW_MATERIAL'));
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'ck_ref_item_make_buy_flag')
    ALTER TABLE ref.item ADD CONSTRAINT ck_ref_item_make_buy_flag CHECK (make_buy_flag IN ('MAKE', 'BUY'));
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'ck_ref_item_unit_of_measure')
    ALTER TABLE ref.item ADD CONSTRAINT ck_ref_item_unit_of_measure CHECK (unit_of_measure IN ('EA', 'KG'));
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'ck_ref_reason_code_reason_category')
    ALTER TABLE ref.reason_code ADD CONSTRAINT ck_ref_reason_code_reason_category CHECK (reason_category IN ('PRODUCTION_DELAY', 'RECEIPT_REJECTION'));
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'ck_proc_supplier_classification')
    ALTER TABLE [proc].supplier ADD CONSTRAINT ck_proc_supplier_classification CHECK (classification IN ('MANUFACTURER', 'DISTRIBUTOR', 'BOTH'));
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'ck_proc_supplier_status')
    ALTER TABLE [proc].supplier ADD CONSTRAINT ck_proc_supplier_status CHECK (status IN ('ACTIVE', 'INACTIVE'));
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'ck_proc_purchase_order_status')
    ALTER TABLE [proc].purchase_order ADD CONSTRAINT ck_proc_purchase_order_status CHECK (status IN ('OPEN', 'PARTIALLY_RECEIVED', 'CLOSED', 'CANCELED'));
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'ck_inv_inventory_transaction_transaction_type')
    ALTER TABLE inv.inventory_transaction ADD CONSTRAINT ck_inv_inventory_transaction_transaction_type CHECK (transaction_type IN ('OPENING_BALANCE', 'PURCHASE_RECEIPT', 'PRODUCTION_ISSUE', 'PRODUCTION_RECEIPT', 'TRANSFER_OUT', 'TRANSFER_IN', 'SALES_SHIPMENT'));
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'ck_mfg_production_order_status')
    ALTER TABLE mfg.production_order ADD CONSTRAINT ck_mfg_production_order_status CHECK (status IN ('PLANNED', 'IN_PROGRESS', 'COMPLETED'));
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'ck_sales_customer_segment')
    ALTER TABLE sales.customer ADD CONSTRAINT ck_sales_customer_segment CHECK (segment IN ('CONSUMER', 'BUSINESS', 'INSTITUTION'));
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'ck_sales_sales_order_order_status')
    ALTER TABLE sales.sales_order ADD CONSTRAINT ck_sales_sales_order_order_status CHECK (order_status IN ('COMPLETE', 'CLOSED', 'PENDING', 'PENDING_PAYMENT', 'PROCESSING', 'ON_HOLD', 'PAYMENT_REVIEW', 'CANCELED', 'SUSPECTED_FRAUD'));
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'ck_sales_sales_order_payment_type')
    ALTER TABLE sales.sales_order ADD CONSTRAINT ck_sales_sales_order_payment_type CHECK (payment_type IN ('DEBIT', 'TRANSFER', 'PAYMENT', 'CASH'));
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'ck_sales_shipment_ship_mode')
    ALTER TABLE sales.shipment ADD CONSTRAINT ck_sales_shipment_ship_mode CHECK (ship_mode IN ('STANDARD_CLASS', 'SECOND_CLASS', 'FIRST_CLASS', 'SAME_DAY'));
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'ck_sales_shipment_delivery_status')
    ALTER TABLE sales.shipment ADD CONSTRAINT ck_sales_shipment_delivery_status CHECK (delivery_status IN ('LATE', 'ON_TIME', 'ADVANCE'));
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'ck_fin_budget_budget_type')
    ALTER TABLE fin.budget ADD CONSTRAINT ck_fin_budget_budget_type CHECK (budget_type IN ('OPERATING', 'PURCHASING'));
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'ck_fin_operating_expense_expense_category')
    ALTER TABLE fin.operating_expense ADD CONSTRAINT ck_fin_operating_expense_expense_category CHECK (expense_category IN ('SALARIES', 'RENT', 'UTILITIES', 'OTHER'));
GO
