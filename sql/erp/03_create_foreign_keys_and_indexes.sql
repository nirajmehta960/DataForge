-- Adds all 51 foreign keys and practical join/date indexes.
USE DF_ERP;
GO

IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_ref_location_state_code')
    ALTER TABLE ref.location ADD CONSTRAINT fk_ref_location_state_code FOREIGN KEY (state_code) REFERENCES ref.state (state_code);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_ref_item_category_product_department_id')
    ALTER TABLE ref.item_category ADD CONSTRAINT fk_ref_item_category_product_department_id FOREIGN KEY (product_department_id) REFERENCES ref.product_department (product_department_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_ref_item_category_id')
    ALTER TABLE ref.item ADD CONSTRAINT fk_ref_item_category_id FOREIGN KEY (category_id) REFERENCES ref.item_category (category_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_ref_item_price_history_item_id')
    ALTER TABLE ref.item_price_history ADD CONSTRAINT fk_ref_item_price_history_item_id FOREIGN KEY (item_id) REFERENCES ref.item (item_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_ref_service_area_state_code')
    ALTER TABLE ref.service_area ADD CONSTRAINT fk_ref_service_area_state_code FOREIGN KEY (state_code) REFERENCES ref.state (state_code);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_ref_service_area_location_id')
    ALTER TABLE ref.service_area ADD CONSTRAINT fk_ref_service_area_location_id FOREIGN KEY (location_id) REFERENCES ref.location (location_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_proc_supplier_item_supplier_id')
    ALTER TABLE [proc].supplier_item ADD CONSTRAINT fk_proc_supplier_item_supplier_id FOREIGN KEY (supplier_id) REFERENCES [proc].supplier (supplier_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_proc_supplier_item_item_id')
    ALTER TABLE [proc].supplier_item ADD CONSTRAINT fk_proc_supplier_item_item_id FOREIGN KEY (item_id) REFERENCES ref.item (item_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_proc_purchase_order_supplier_id')
    ALTER TABLE [proc].purchase_order ADD CONSTRAINT fk_proc_purchase_order_supplier_id FOREIGN KEY (supplier_id) REFERENCES [proc].supplier (supplier_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_proc_purchase_order_location_id')
    ALTER TABLE [proc].purchase_order ADD CONSTRAINT fk_proc_purchase_order_location_id FOREIGN KEY (location_id) REFERENCES ref.location (location_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_proc_purchase_order_line_po_id')
    ALTER TABLE [proc].purchase_order_line ADD CONSTRAINT fk_proc_purchase_order_line_po_id FOREIGN KEY (po_id) REFERENCES [proc].purchase_order (po_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_proc_purchase_order_line_item_id')
    ALTER TABLE [proc].purchase_order_line ADD CONSTRAINT fk_proc_purchase_order_line_item_id FOREIGN KEY (item_id) REFERENCES ref.item (item_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_proc_goods_receipt_po_id')
    ALTER TABLE [proc].goods_receipt ADD CONSTRAINT fk_proc_goods_receipt_po_id FOREIGN KEY (po_id) REFERENCES [proc].purchase_order (po_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_proc_goods_receipt_location_id')
    ALTER TABLE [proc].goods_receipt ADD CONSTRAINT fk_proc_goods_receipt_location_id FOREIGN KEY (location_id) REFERENCES ref.location (location_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_proc_goods_receipt_line_receipt_id')
    ALTER TABLE [proc].goods_receipt_line ADD CONSTRAINT fk_proc_goods_receipt_line_receipt_id FOREIGN KEY (receipt_id) REFERENCES [proc].goods_receipt (receipt_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_proc_goods_receipt_line_po_line_id')
    ALTER TABLE [proc].goods_receipt_line ADD CONSTRAINT fk_proc_goods_receipt_line_po_line_id FOREIGN KEY (po_line_id) REFERENCES [proc].purchase_order_line (po_line_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_proc_goods_receipt_line_rejection_reason_code')
    ALTER TABLE [proc].goods_receipt_line ADD CONSTRAINT fk_proc_goods_receipt_line_rejection_reason_code FOREIGN KEY (rejection_reason_code) REFERENCES ref.reason_code (reason_code);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_inv_item_location_policy_item_id')
    ALTER TABLE inv.item_location_policy ADD CONSTRAINT fk_inv_item_location_policy_item_id FOREIGN KEY (item_id) REFERENCES ref.item (item_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_inv_item_location_policy_location_id')
    ALTER TABLE inv.item_location_policy ADD CONSTRAINT fk_inv_item_location_policy_location_id FOREIGN KEY (location_id) REFERENCES ref.location (location_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_inv_stock_transfer_item_id')
    ALTER TABLE inv.stock_transfer ADD CONSTRAINT fk_inv_stock_transfer_item_id FOREIGN KEY (item_id) REFERENCES ref.item (item_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_inv_stock_transfer_from_location_id')
    ALTER TABLE inv.stock_transfer ADD CONSTRAINT fk_inv_stock_transfer_from_location_id FOREIGN KEY (from_location_id) REFERENCES ref.location (location_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_inv_stock_transfer_to_location_id')
    ALTER TABLE inv.stock_transfer ADD CONSTRAINT fk_inv_stock_transfer_to_location_id FOREIGN KEY (to_location_id) REFERENCES ref.location (location_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_inv_inventory_transaction_item_id')
    ALTER TABLE inv.inventory_transaction ADD CONSTRAINT fk_inv_inventory_transaction_item_id FOREIGN KEY (item_id) REFERENCES ref.item (item_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_inv_inventory_transaction_location_id')
    ALTER TABLE inv.inventory_transaction ADD CONSTRAINT fk_inv_inventory_transaction_location_id FOREIGN KEY (location_id) REFERENCES ref.location (location_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_inv_inventory_transaction_receipt_line_id')
    ALTER TABLE inv.inventory_transaction ADD CONSTRAINT fk_inv_inventory_transaction_receipt_line_id FOREIGN KEY (receipt_line_id) REFERENCES [proc].goods_receipt_line (receipt_line_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_inv_inventory_transaction_production_issue_id')
    ALTER TABLE inv.inventory_transaction ADD CONSTRAINT fk_inv_inventory_transaction_production_issue_id FOREIGN KEY (production_issue_id) REFERENCES mfg.production_issue (production_issue_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_inv_inventory_transaction_production_order_id')
    ALTER TABLE inv.inventory_transaction ADD CONSTRAINT fk_inv_inventory_transaction_production_order_id FOREIGN KEY (production_order_id) REFERENCES mfg.production_order (production_order_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_inv_inventory_transaction_transfer_id')
    ALTER TABLE inv.inventory_transaction ADD CONSTRAINT fk_inv_inventory_transaction_transfer_id FOREIGN KEY (transfer_id) REFERENCES inv.stock_transfer (transfer_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_inv_inventory_transaction_order_line_id')
    ALTER TABLE inv.inventory_transaction ADD CONSTRAINT fk_inv_inventory_transaction_order_line_id FOREIGN KEY (order_line_id) REFERENCES sales.sales_order_line (order_line_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_mfg_bom_finished_item_id')
    ALTER TABLE mfg.bom ADD CONSTRAINT fk_mfg_bom_finished_item_id FOREIGN KEY (finished_item_id) REFERENCES ref.item (item_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_mfg_bom_component_item_id')
    ALTER TABLE mfg.bom ADD CONSTRAINT fk_mfg_bom_component_item_id FOREIGN KEY (component_item_id) REFERENCES ref.item (item_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_mfg_production_order_item_id')
    ALTER TABLE mfg.production_order ADD CONSTRAINT fk_mfg_production_order_item_id FOREIGN KEY (item_id) REFERENCES ref.item (item_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_mfg_production_order_location_id')
    ALTER TABLE mfg.production_order ADD CONSTRAINT fk_mfg_production_order_location_id FOREIGN KEY (location_id) REFERENCES ref.location (location_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_mfg_production_order_delay_reason_code')
    ALTER TABLE mfg.production_order ADD CONSTRAINT fk_mfg_production_order_delay_reason_code FOREIGN KEY (delay_reason_code) REFERENCES ref.reason_code (reason_code);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_mfg_production_order_delayed_by_po_line_id')
    ALTER TABLE mfg.production_order ADD CONSTRAINT fk_mfg_production_order_delayed_by_po_line_id FOREIGN KEY (delayed_by_po_line_id) REFERENCES [proc].purchase_order_line (po_line_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_mfg_production_issue_production_order_id')
    ALTER TABLE mfg.production_issue ADD CONSTRAINT fk_mfg_production_issue_production_order_id FOREIGN KEY (production_order_id) REFERENCES mfg.production_order (production_order_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_mfg_production_issue_component_item_id')
    ALTER TABLE mfg.production_issue ADD CONSTRAINT fk_mfg_production_issue_component_item_id FOREIGN KEY (component_item_id) REFERENCES ref.item (item_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_sales_customer_state_code')
    ALTER TABLE sales.customer ADD CONSTRAINT fk_sales_customer_state_code FOREIGN KEY (state_code) REFERENCES ref.state (state_code);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_sales_sales_order_customer_id')
    ALTER TABLE sales.sales_order ADD CONSTRAINT fk_sales_sales_order_customer_id FOREIGN KEY (customer_id) REFERENCES sales.customer (customer_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_sales_sales_order_line_order_id')
    ALTER TABLE sales.sales_order_line ADD CONSTRAINT fk_sales_sales_order_line_order_id FOREIGN KEY (order_id) REFERENCES sales.sales_order (order_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_sales_sales_order_line_item_id')
    ALTER TABLE sales.sales_order_line ADD CONSTRAINT fk_sales_sales_order_line_item_id FOREIGN KEY (item_id) REFERENCES ref.item (item_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_sales_shipment_order_id')
    ALTER TABLE sales.shipment ADD CONSTRAINT fk_sales_shipment_order_id FOREIGN KEY (order_id) REFERENCES sales.sales_order (order_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_sales_shipment_ship_from_location_id')
    ALTER TABLE sales.shipment ADD CONSTRAINT fk_sales_shipment_ship_from_location_id FOREIGN KEY (ship_from_location_id) REFERENCES ref.location (location_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_fin_supplier_invoice_supplier_id')
    ALTER TABLE fin.supplier_invoice ADD CONSTRAINT fk_fin_supplier_invoice_supplier_id FOREIGN KEY (supplier_id) REFERENCES [proc].supplier (supplier_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_fin_supplier_invoice_line_supplier_invoice_id')
    ALTER TABLE fin.supplier_invoice_line ADD CONSTRAINT fk_fin_supplier_invoice_line_supplier_invoice_id FOREIGN KEY (supplier_invoice_id) REFERENCES fin.supplier_invoice (supplier_invoice_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_fin_supplier_invoice_line_po_line_id')
    ALTER TABLE fin.supplier_invoice_line ADD CONSTRAINT fk_fin_supplier_invoice_line_po_line_id FOREIGN KEY (po_line_id) REFERENCES [proc].purchase_order_line (po_line_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_fin_supplier_payment_supplier_invoice_id')
    ALTER TABLE fin.supplier_payment ADD CONSTRAINT fk_fin_supplier_payment_supplier_invoice_id FOREIGN KEY (supplier_invoice_id) REFERENCES fin.supplier_invoice (supplier_invoice_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_fin_customer_invoice_shipment_id')
    ALTER TABLE fin.customer_invoice ADD CONSTRAINT fk_fin_customer_invoice_shipment_id FOREIGN KEY (shipment_id) REFERENCES sales.shipment (shipment_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_fin_customer_receipt_customer_invoice_id')
    ALTER TABLE fin.customer_receipt ADD CONSTRAINT fk_fin_customer_receipt_customer_invoice_id FOREIGN KEY (customer_invoice_id) REFERENCES fin.customer_invoice (customer_invoice_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_fin_budget_department_id')
    ALTER TABLE fin.budget ADD CONSTRAINT fk_fin_budget_department_id FOREIGN KEY (department_id) REFERENCES ref.department (department_id);
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = N'fk_fin_operating_expense_department_id')
    ALTER TABLE fin.operating_expense ADD CONSTRAINT fk_fin_operating_expense_department_id FOREIGN KEY (department_id) REFERENCES ref.department (department_id);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_sales_order_datetime' AND object_id = OBJECT_ID(N'sales.sales_order'))
    CREATE INDEX ix_sales_order_datetime ON sales.sales_order (order_datetime);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_sales_order_customer' AND object_id = OBJECT_ID(N'sales.sales_order'))
    CREATE INDEX ix_sales_order_customer ON sales.sales_order (customer_id);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_sales_order_line_order' AND object_id = OBJECT_ID(N'sales.sales_order_line'))
    CREATE INDEX ix_sales_order_line_order ON sales.sales_order_line (order_id);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_sales_order_line_item' AND object_id = OBJECT_ID(N'sales.sales_order_line'))
    CREATE INDEX ix_sales_order_line_item ON sales.sales_order_line (item_id);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_shipment_datetime' AND object_id = OBJECT_ID(N'sales.shipment'))
    CREATE INDEX ix_shipment_datetime ON sales.shipment (ship_datetime);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_inv_tx_item_loc_date' AND object_id = OBJECT_ID(N'inv.inventory_transaction'))
    CREATE INDEX ix_inv_tx_item_loc_date ON inv.inventory_transaction (item_id, location_id, transaction_date);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_po_supplier_date' AND object_id = OBJECT_ID(N'[proc].purchase_order'))
    CREATE INDEX ix_po_supplier_date ON [proc].purchase_order (supplier_id, po_date);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_gr_po_date' AND object_id = OBJECT_ID(N'[proc].goods_receipt'))
    CREATE INDEX ix_gr_po_date ON [proc].goods_receipt (po_id, receipt_date);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_mo_item_start' AND object_id = OBJECT_ID(N'mfg.production_order'))
    CREATE INDEX ix_mo_item_start ON mfg.production_order (item_id, planned_start_date);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_cust_inv_date' AND object_id = OBJECT_ID(N'fin.customer_invoice'))
    CREATE INDEX ix_cust_inv_date ON fin.customer_invoice (invoice_date);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_sup_inv_sup_date' AND object_id = OBJECT_ID(N'fin.supplier_invoice'))
    CREATE INDEX ix_sup_inv_sup_date ON fin.supplier_invoice (supplier_id, invoice_date);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'ix_opex_dept_date' AND object_id = OBJECT_ID(N'fin.operating_expense'))
    CREATE INDEX ix_opex_dept_date ON fin.operating_expense (department_id, expense_date);
GO
