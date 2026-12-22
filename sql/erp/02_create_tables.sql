-- Creates all 33 DF_ERP tables matching docs/data-model/erp_data_model.md v0.2.
USE DF_ERP;
GO

IF OBJECT_ID(N'ref.state', N'U') IS NULL
BEGIN
    CREATE TABLE ref.state (
        state_code                   CHAR(2)          NOT NULL,
        state_name                   NVARCHAR(200)    NOT NULL,
        region                       VARCHAR(40)      NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_ref_state PRIMARY KEY (state_code)
    );
END;
GO

IF OBJECT_ID(N'ref.location', N'U') IS NULL
BEGIN
    CREATE TABLE ref.location (
        location_id                  INT              NOT NULL,
        location_code                VARCHAR(40)      NOT NULL,
        location_name                NVARCHAR(200)    NOT NULL,
        location_type                VARCHAR(40)      NOT NULL,
        state_code                   CHAR(2)          NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_ref_location PRIMARY KEY (location_id),
        CONSTRAINT uq_ref_location_location_code UNIQUE (location_code)
    );
END;
GO

IF OBJECT_ID(N'ref.product_department', N'U') IS NULL
BEGIN
    CREATE TABLE ref.product_department (
        product_department_id        INT              NOT NULL,
        product_department_name      NVARCHAR(200)    NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_ref_product_department PRIMARY KEY (product_department_id),
        CONSTRAINT uq_ref_product_department_product_department_name UNIQUE (product_department_name)
    );
END;
GO

IF OBJECT_ID(N'ref.item_category', N'U') IS NULL
BEGIN
    CREATE TABLE ref.item_category (
        category_id                  INT              NOT NULL,
        category_name                NVARCHAR(200)    NOT NULL,
        product_department_id        INT              NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_ref_item_category PRIMARY KEY (category_id),
        CONSTRAINT uq_ref_item_category_category_name UNIQUE (category_name)
    );
END;
GO

IF OBJECT_ID(N'ref.item', N'U') IS NULL
BEGIN
    CREATE TABLE ref.item (
        item_id                      INT              NOT NULL,
        item_code                    VARCHAR(40)      NOT NULL,
        item_name                    NVARCHAR(200)    NOT NULL,
        category_id                  INT              NOT NULL,
        item_type                    VARCHAR(40)      NOT NULL,
        make_buy_flag                VARCHAR(40)      NOT NULL,
        unit_of_measure              VARCHAR(40)      NOT NULL,
        list_price                   DECIMAL(18, 2)   NULL,
        is_active                    BIT              NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_ref_item PRIMARY KEY (item_id),
        CONSTRAINT uq_ref_item_item_code UNIQUE (item_code)
    );
END;
GO

-- Dated list-price history of sellable items: one row per price version, contiguous per item;
-- the open version ends 9999-12-31. Source of the SCD2 versions of DF_DW dw.dim_item.
IF OBJECT_ID(N'ref.item_price_history', N'U') IS NULL
BEGIN
    CREATE TABLE ref.item_price_history (
        item_price_history_id        INT              NOT NULL,
        item_id                      INT              NOT NULL,
        effective_from               DATE             NOT NULL,
        effective_to                 DATE             NOT NULL,
        list_price                   DECIMAL(18, 2)   NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_ref_item_price_history PRIMARY KEY (item_price_history_id),
        CONSTRAINT uq_ref_item_price_history_item_from UNIQUE (item_id, effective_from)
    );
END;
GO

IF OBJECT_ID(N'ref.department', N'U') IS NULL
BEGIN
    CREATE TABLE ref.department (
        department_id                INT              NOT NULL,
        department_name              NVARCHAR(200)    NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_ref_department PRIMARY KEY (department_id),
        CONSTRAINT uq_ref_department_department_name UNIQUE (department_name)
    );
END;
GO

IF OBJECT_ID(N'ref.reason_code', N'U') IS NULL
BEGIN
    CREATE TABLE ref.reason_code (
        reason_code                  VARCHAR(40)      NOT NULL,
        description                  NVARCHAR(200)    NOT NULL,
        reason_category              VARCHAR(40)      NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_ref_reason_code PRIMARY KEY (reason_code)
    );
END;
GO

IF OBJECT_ID(N'ref.service_area', N'U') IS NULL
BEGIN
    CREATE TABLE ref.service_area (
        state_code                   CHAR(2)          NOT NULL,
        location_id                  INT              NOT NULL,
        distance_miles               DECIMAL(18, 2)   NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_ref_service_area PRIMARY KEY (state_code)
    );
END;
GO

IF OBJECT_ID(N'ref.freight_rate', N'U') IS NULL
BEGIN
    CREATE TABLE ref.freight_rate (
        freight_rate_id              INT              NOT NULL,
        ship_mode                    VARCHAR(40)      NOT NULL,
        min_distance_miles           DECIMAL(18, 2)   NOT NULL,
        max_distance_miles           DECIMAL(18, 2)   NULL,
        cost_per_unit                DECIMAL(18, 2)   NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_ref_freight_rate PRIMARY KEY (freight_rate_id)
    );
END;
GO

IF OBJECT_ID(N'[proc].supplier', N'U') IS NULL
BEGIN
    CREATE TABLE [proc].supplier (
        supplier_id                  INT              NOT NULL,
        supplier_code                VARCHAR(40)      NOT NULL,
        supplier_name                NVARCHAR(200)    NOT NULL,
        classification               VARCHAR(40)      NOT NULL,
        country_code                 CHAR(2)          NOT NULL,
        payment_terms_days           INT              NOT NULL,
        status                       NVARCHAR(200)    NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_proc_supplier PRIMARY KEY (supplier_id),
        CONSTRAINT uq_proc_supplier_supplier_code UNIQUE (supplier_code)
    );
END;
GO

IF OBJECT_ID(N'[proc].supplier_item', N'U') IS NULL
BEGIN
    CREATE TABLE [proc].supplier_item (
        supplier_id                  INT              NOT NULL,
        item_id                      INT              NOT NULL,
        unit_price                   DECIMAL(18, 4)   NOT NULL,
        lead_time_days               INT              NOT NULL,
        is_preferred                 BIT              NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_proc_supplier_item PRIMARY KEY (supplier_id, item_id)
    );
END;
GO

IF OBJECT_ID(N'[proc].purchase_order', N'U') IS NULL
BEGIN
    CREATE TABLE [proc].purchase_order (
        po_id                        INT              NOT NULL,
        po_number                    NVARCHAR(200)    NOT NULL,
        supplier_id                  INT              NOT NULL,
        location_id                  INT              NOT NULL,
        po_date                      DATE             NOT NULL,
        expected_delivery_date       DATE             NOT NULL,
        status                       NVARCHAR(200)    NOT NULL,
        is_expedited                 BIT              NOT NULL,
        expedite_cost                DECIMAL(18, 2)   NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_proc_purchase_order PRIMARY KEY (po_id),
        CONSTRAINT uq_proc_purchase_order_po_number UNIQUE (po_number)
    );
END;
GO

IF OBJECT_ID(N'[proc].purchase_order_line', N'U') IS NULL
BEGIN
    CREATE TABLE [proc].purchase_order_line (
        po_line_id                   INT              NOT NULL,
        po_id                        INT              NOT NULL,
        line_number                  INT              NOT NULL,
        item_id                      INT              NOT NULL,
        ordered_quantity             DECIMAL(18, 3)   NOT NULL,
        unit_price                   DECIMAL(18, 4)   NOT NULL,
        canceled_quantity            DECIMAL(18, 3)   NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_proc_purchase_order_line PRIMARY KEY (po_line_id)
    );
END;
GO

IF OBJECT_ID(N'[proc].goods_receipt', N'U') IS NULL
BEGIN
    CREATE TABLE [proc].goods_receipt (
        receipt_id                   INT              NOT NULL,
        receipt_number               NVARCHAR(200)    NOT NULL,
        po_id                        INT              NOT NULL,
        location_id                  INT              NOT NULL,
        receipt_date                 DATE             NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_proc_goods_receipt PRIMARY KEY (receipt_id),
        CONSTRAINT uq_proc_goods_receipt_receipt_number UNIQUE (receipt_number)
    );
END;
GO

IF OBJECT_ID(N'[proc].goods_receipt_line', N'U') IS NULL
BEGIN
    CREATE TABLE [proc].goods_receipt_line (
        receipt_line_id              INT              NOT NULL,
        receipt_id                   INT              NOT NULL,
        po_line_id                   INT              NOT NULL,
        received_quantity            DECIMAL(18, 3)   NOT NULL,
        accepted_quantity            DECIMAL(18, 3)   NOT NULL,
        rejected_quantity            DECIMAL(18, 3)   NOT NULL,
        rejection_reason_code        VARCHAR(40)      NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_proc_goods_receipt_line PRIMARY KEY (receipt_line_id)
    );
END;
GO

IF OBJECT_ID(N'inv.item_location_policy', N'U') IS NULL
BEGIN
    CREATE TABLE inv.item_location_policy (
        item_id                      INT              NOT NULL,
        location_id                  INT              NOT NULL,
        reorder_point                DECIMAL(18, 3)   NOT NULL,
        reorder_quantity             DECIMAL(18, 3)   NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_inv_item_location_policy PRIMARY KEY (item_id, location_id)
    );
END;
GO

IF OBJECT_ID(N'inv.stock_transfer', N'U') IS NULL
BEGIN
    CREATE TABLE inv.stock_transfer (
        transfer_id                  INT              NOT NULL,
        transfer_number              NVARCHAR(200)    NOT NULL,
        item_id                      INT              NOT NULL,
        from_location_id             INT              NOT NULL,
        to_location_id               INT              NOT NULL,
        ship_date                    DATE             NOT NULL,
        receipt_date                 DATE             NULL,
        quantity                     DECIMAL(18, 3)   NOT NULL,
        is_expedited                 BIT              NOT NULL,
        expedite_cost                DECIMAL(18, 2)   NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_inv_stock_transfer PRIMARY KEY (transfer_id),
        CONSTRAINT uq_inv_stock_transfer_transfer_number UNIQUE (transfer_number)
    );
END;
GO

IF OBJECT_ID(N'inv.inventory_transaction', N'U') IS NULL
BEGIN
    CREATE TABLE inv.inventory_transaction (
        transaction_id               INT              NOT NULL,
        item_id                      INT              NOT NULL,
        location_id                  INT              NOT NULL,
        transaction_date             DATE             NOT NULL,
        transaction_type             VARCHAR(40)      NOT NULL,
        quantity                     DECIMAL(18, 3)   NOT NULL,
        unit_cost                    DECIMAL(18, 4)   NOT NULL,
        value                        DECIMAL(18, 2)   NOT NULL,
        average_cost_after           DECIMAL(18, 4)   NOT NULL,
        receipt_line_id              INT              NULL,
        production_issue_id          INT              NULL,
        production_order_id          INT              NULL,
        transfer_id                  INT              NULL,
        order_line_id                INT              NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_inv_inventory_transaction PRIMARY KEY (transaction_id)
    );
END;
GO

IF OBJECT_ID(N'mfg.bom', N'U') IS NULL
BEGIN
    CREATE TABLE mfg.bom (
        finished_item_id             INT              NOT NULL,
        component_item_id            INT              NOT NULL,
        quantity_per_unit            DECIMAL(18, 3)   NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_mfg_bom PRIMARY KEY (finished_item_id, component_item_id)
    );
END;
GO

IF OBJECT_ID(N'mfg.production_order', N'U') IS NULL
BEGIN
    CREATE TABLE mfg.production_order (
        production_order_id          INT              NOT NULL,
        production_order_number      NVARCHAR(200)    NOT NULL,
        item_id                      INT              NOT NULL,
        location_id                  INT              NOT NULL,
        planned_quantity             DECIMAL(18, 3)   NOT NULL,
        planned_start_date           DATE             NOT NULL,
        actual_start_date            DATE             NULL,
        completion_date              DATE             NULL,
        good_quantity                DECIMAL(18, 3)   NOT NULL,
        scrap_quantity               DECIMAL(18, 3)   NOT NULL,
        status                       NVARCHAR(200)    NOT NULL,
        delay_days                   INT              NOT NULL,
        delay_reason_code            VARCHAR(40)      NULL,
        delayed_by_po_line_id        INT              NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_mfg_production_order PRIMARY KEY (production_order_id),
        CONSTRAINT uq_mfg_production_order_production_order_number UNIQUE (production_order_number)
    );
END;
GO

IF OBJECT_ID(N'mfg.production_issue', N'U') IS NULL
BEGIN
    CREATE TABLE mfg.production_issue (
        production_issue_id          INT              NOT NULL,
        production_order_id          INT              NOT NULL,
        component_item_id            INT              NOT NULL,
        issue_date                   DATE             NOT NULL,
        issued_quantity              DECIMAL(18, 3)   NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_mfg_production_issue PRIMARY KEY (production_issue_id)
    );
END;
GO

IF OBJECT_ID(N'sales.customer', N'U') IS NULL
BEGIN
    CREATE TABLE sales.customer (
        customer_id                  INT              NOT NULL,
        customer_code                VARCHAR(40)      NOT NULL,
        segment                      NVARCHAR(200)    NOT NULL,
        city                         NVARCHAR(200)    NOT NULL,
        state_code                   CHAR(2)          NOT NULL,
        postal_code                  CHAR(5)          NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_sales_customer PRIMARY KEY (customer_id),
        CONSTRAINT uq_sales_customer_customer_code UNIQUE (customer_code)
    );
END;
GO

IF OBJECT_ID(N'sales.sales_order', N'U') IS NULL
BEGIN
    CREATE TABLE sales.sales_order (
        order_id                     INT              NOT NULL,
        order_number                 NVARCHAR(200)    NOT NULL,
        customer_id                  INT              NOT NULL,
        order_datetime               DATETIME2(0)     NOT NULL,
        order_status                 VARCHAR(40)      NOT NULL,
        payment_type                 VARCHAR(40)      NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_sales_sales_order PRIMARY KEY (order_id),
        CONSTRAINT uq_sales_sales_order_order_number UNIQUE (order_number)
    );
END;
GO

IF OBJECT_ID(N'sales.sales_order_line', N'U') IS NULL
BEGIN
    CREATE TABLE sales.sales_order_line (
        order_line_id                INT              NOT NULL,
        order_id                     INT              NOT NULL,
        item_id                      INT              NOT NULL,
        quantity                     DECIMAL(18, 3)   NOT NULL,
        unit_price                   DECIMAL(18, 2)   NOT NULL,
        discount_amount              DECIMAL(18, 2)   NOT NULL,
        net_amount                   DECIMAL(18, 2)   NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_sales_sales_order_line PRIMARY KEY (order_line_id)
    );
END;
GO

IF OBJECT_ID(N'sales.shipment', N'U') IS NULL
BEGIN
    CREATE TABLE sales.shipment (
        shipment_id                  INT              NOT NULL,
        order_id                     INT              NOT NULL,
        ship_from_location_id        INT              NOT NULL,
        ship_datetime                DATETIME2(0)     NOT NULL,
        ship_mode                    VARCHAR(40)      NOT NULL,
        scheduled_ship_days          INT              NOT NULL,
        actual_ship_days             INT              NOT NULL,
        delivery_status              VARCHAR(40)      NOT NULL,
        freight_cost                 DECIMAL(18, 2)   NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_sales_shipment PRIMARY KEY (shipment_id),
        CONSTRAINT uq_sales_shipment_order_id UNIQUE (order_id)
    );
END;
GO

IF OBJECT_ID(N'fin.supplier_invoice', N'U') IS NULL
BEGIN
    CREATE TABLE fin.supplier_invoice (
        supplier_invoice_id          INT              NOT NULL,
        supplier_id                  INT              NOT NULL,
        supplier_invoice_number      NVARCHAR(200)    NOT NULL,
        invoice_date                 DATE             NOT NULL,
        due_date                     DATE             NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_fin_supplier_invoice PRIMARY KEY (supplier_invoice_id),
        CONSTRAINT uq_fin_supplier_invoice_sup_no UNIQUE (supplier_id, supplier_invoice_number)
    );
END;
GO

IF OBJECT_ID(N'fin.supplier_invoice_line', N'U') IS NULL
BEGIN
    CREATE TABLE fin.supplier_invoice_line (
        supplier_invoice_line_id     INT              NOT NULL,
        supplier_invoice_id          INT              NOT NULL,
        po_line_id                   INT              NOT NULL,
        invoiced_quantity            DECIMAL(18, 3)   NOT NULL,
        unit_price                   DECIMAL(18, 4)   NOT NULL,
        line_amount                  DECIMAL(18, 2)   NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_fin_supplier_invoice_line PRIMARY KEY (supplier_invoice_line_id)
    );
END;
GO

IF OBJECT_ID(N'fin.supplier_payment', N'U') IS NULL
BEGIN
    CREATE TABLE fin.supplier_payment (
        supplier_payment_id          INT              NOT NULL,
        supplier_invoice_id          INT              NOT NULL,
        payment_date                 DATE             NOT NULL,
        amount                       DECIMAL(18, 2)   NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_fin_supplier_payment PRIMARY KEY (supplier_payment_id),
        CONSTRAINT uq_fin_supplier_payment_supplier_invoice_id UNIQUE (supplier_invoice_id)
    );
END;
GO

IF OBJECT_ID(N'fin.customer_invoice', N'U') IS NULL
BEGIN
    CREATE TABLE fin.customer_invoice (
        customer_invoice_id          INT              NOT NULL,
        invoice_number               NVARCHAR(200)    NOT NULL,
        shipment_id                  INT              NOT NULL,
        invoice_date                 DATE             NOT NULL,
        due_date                     DATE             NOT NULL,
        amount                       DECIMAL(18, 2)   NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_fin_customer_invoice PRIMARY KEY (customer_invoice_id),
        CONSTRAINT uq_fin_customer_invoice_invoice_number UNIQUE (invoice_number),
        CONSTRAINT uq_fin_customer_invoice_shipment_id UNIQUE (shipment_id)
    );
END;
GO

IF OBJECT_ID(N'fin.customer_receipt', N'U') IS NULL
BEGIN
    CREATE TABLE fin.customer_receipt (
        customer_receipt_id          INT              NOT NULL,
        customer_invoice_id          INT              NOT NULL,
        receipt_date                 DATE             NOT NULL,
        amount                       DECIMAL(18, 2)   NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_fin_customer_receipt PRIMARY KEY (customer_receipt_id)
    );
END;
GO

IF OBJECT_ID(N'fin.budget', N'U') IS NULL
BEGIN
    CREATE TABLE fin.budget (
        budget_id                    INT              NOT NULL,
        department_id                INT              NOT NULL,
        budget_month                 DATE             NOT NULL,
        budget_type                  VARCHAR(40)      NOT NULL,
        budget_amount                DECIMAL(18, 2)   NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_fin_budget PRIMARY KEY (budget_id)
    );
END;
GO

IF OBJECT_ID(N'fin.operating_expense', N'U') IS NULL
BEGIN
    CREATE TABLE fin.operating_expense (
        expense_id                   INT              NOT NULL,
        department_id                INT              NOT NULL,
        expense_date                 DATE             NOT NULL,
        expense_category             VARCHAR(40)      NOT NULL,
        amount                       DECIMAL(18, 2)   NOT NULL,
        source_system                VARCHAR(40)      NOT NULL,
        source_record_id             NVARCHAR(200)    NOT NULL,
        created_at                   DATETIME2(0)     NOT NULL,
        modified_at                  DATETIME2(0)     NOT NULL,
        CONSTRAINT pk_fin_operating_expense PRIMARY KEY (expense_id)
    );
END;
GO
