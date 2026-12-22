# DataForge OLTP Data Dictionary (`DF_ERP`)

**Purpose:**

a. Provide the complete, DDL-verified column-level data dictionary for the normalized operational database **`DF_ERP`** (SQL Server 2022, 6 schemas, 33 tables).

b. Document every **Primary Key (`PK`)**, **Unique Key (`UK`)**, **Foreign Key (`FK`)**, **domain `CHECK` constraint**, **index**, and **provenance rule** generated directly from [02_create_tables.sql](../../sql/erp/02_create_tables.sql), [03_create_foreign_keys_and_indexes.sql](../../sql/erp/03_create_foreign_keys_and_indexes.sql), and [04_check_constraints.sql](../../sql/erp/04_check_constraints.sql).

c. Provide a single team reference showing exact data types, nullability, and verified `full` profile row counts (`2010-2019`, seed `20100101`).

---

## 1. Database Summary & Global Rules

| # | Metric | Count / Rule |
|---|---|---|
| a | Schemas | **6** (`ref`, `[proc]`, `inv`, `mfg`, `sales`, `fin`) |
| b | Tables | **33** |
| c | Foreign Keys (`FK`) | **51** |
| d | Domain `CHECK` Constraints | **18** |
| e | Explicit Non-Clustered Indexes | **12** |
| f | Standard Provenance Columns | Every table carries `source_system`, `source_record_id`, `created_at`, `modified_at` (`NOT NULL`). |
| g | Privacy Rule | Customer names, emails, passwords, and street addresses are excluded from `DF_ERP`. |
| h | Inventory Costing Rule | Moving weighted average cost per item per location (`inv.inventory_transaction.average_cost_after`). |
| i | Revenue Recognition Rule | Revenue is recognised strictly at customer shipment (`sales.shipment`). |

### 1.1 Table Inventory

| # | Schema | Table | Grain | Rows (`full`, seed `20100101`) | FKs | CHECKs | Indexes |
|---|---|---|---|---|---|---|---|
| 1 | `ref` | `ref.state` | One US state or DC | 51 | 0 | 1 | 0 |
| 2 | `ref` | `ref.location` | One company facility | 5 | 1 | 1 | 0 |
| 3 | `ref` | `ref.product_department` | One product department | 5 | 0 | 0 | 0 |
| 4 | `ref` | `ref.item_category` | One item category | 16 | 1 | 0 | 0 |
| 5 | `ref` | `ref.item` | One SKU (finished good, merchandise, or raw material) | 104 | 1 | 3 | 0 |
| 6 | `ref` | `ref.department` | One organizational cost center | 6 | 0 | 0 | 0 |
| 7 | `ref` | `ref.reason_code` | One standardized exception code | 5 | 0 | 1 | 0 |
| 8 | `ref` | `ref.service_area` | One state-to-DC assignment | 51 | 2 | 0 | 0 |
| 9 | `ref` | `ref.freight_rate` | One ship mode x distance band rate | 16 | 0 | 0 | 0 |
| 10 | `proc` | `proc.supplier` | One external supplier | 35 | 0 | 2 | 0 |
| 11 | `proc` | `proc.supplier_item` | One supplier x item sourcing offer | 137 | 2 | 0 | 0 |
| 12 | `proc` | `proc.purchase_order` | One purchase order header | 8,853 | 2 | 1 | 1 |
| 13 | `proc` | `proc.purchase_order_line` | One purchase order line | 9,988 | 2 | 0 | 0 |
| 14 | `proc` | `proc.goods_receipt` | One goods receipt header | 10,394 | 2 | 0 | 1 |
| 15 | `proc` | `proc.goods_receipt_line` | One goods receipt line | 11,275 | 3 | 0 | 0 |
| 16 | `inv` | `inv.item_location_policy` | One item x location stocking policy | 402 | 2 | 0 | 0 |
| 17 | `inv` | `inv.stock_transfer` | One plant-to-DC stock transfer | 2,712 | 3 | 0 | 0 |
| 18 | `inv` | `inv.inventory_transaction` | One inventory ledger movement | 649,046 | 7 | 1 | 1 |
| 19 | `mfg` | `mfg.bom` | One finished item x component BOM line | 86 | 2 | 0 | 0 |
| 20 | `mfg` | `mfg.production_order` | One plant production run | 682 | 4 | 1 | 1 |
| 21 | `mfg` | `mfg.production_issue` | One raw-material issue to a production order | 2,587 | 2 | 0 | 0 |
| 22 | `sales` | `sales.customer` | One customer | 62,408 | 1 | 1 | 0 |
| 23 | `sales` | `sales.sales_order` | One customer sales order header | 248,812 | 1 | 2 | 2 |
| 24 | `sales` | `sales.sales_order_line` | One customer order line | 733,982 | 2 | 0 | 2 |
| 25 | `sales` | `sales.shipment` | One shipped customer order | 219,550 | 2 | 2 | 1 |
| 26 | `fin` | `fin.supplier_invoice` | One supplier AP invoice header | 10,426 | 1 | 0 | 1 |
| 27 | `fin` | `fin.supplier_invoice_line` | One supplier AP invoice line | 11,308 | 2 | 0 | 0 |
| 28 | `fin` | `fin.supplier_payment` | One supplier AP payment | 10,286 | 1 | 0 | 0 |
| 29 | `fin` | `fin.customer_invoice` | One customer AR invoice | 219,550 | 1 | 0 | 1 |
| 30 | `fin` | `fin.customer_receipt` | One customer AR payment receipt | 218,598 | 1 | 0 | 0 |
| 31 | `fin` | `fin.budget` | One department x month x budget type | 840 | 1 | 1 | 0 |
| 32 | `fin` | `fin.operating_expense` | One department x month x expense category | 2,880 | 1 | 1 | 1 |
| 33 | `ref` | `ref.item_price_history` | One list-price version of a sellable item | 1,184 | 1 | 0 | 0 |

---

## 2. Detailed Table Definitions

### 2.1 Reference & Master Schema (`ref`)

#### `ref.state`

- **Description:** Static 51 rows (50 states + DC) mapped to 4 US Census regions.
- **Grain:** One US state or DC  |  **Rows (`full`):** 51
- **Primary Key:** `pk_ref_state` (`state_code`)
- **CHECK Constraint(s):** `ck_ref_state_region`: `region IN ('NORTHEAST', 'MIDWEST', 'SOUTH', 'WEST')`

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `state_code` | `CHAR(2)` | NOT NULL | PK | - |
| 2 | `state_name` | `NVARCHAR(200)` | NOT NULL | - | - |
| 3 | `region` | `VARCHAR(40)` | NOT NULL | - | CHECK: `region IN ('NORTHEAST', 'MIDWEST', 'SOUTH', 'WEST')` |
| 4 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 5 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 6 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 7 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `ref.location`

- **Description:** 1 manufacturing plant (PLANT, Canton OH) and 4 regional distribution centers.
- **Grain:** One company facility  |  **Rows (`full`):** 5
- **Primary Key:** `pk_ref_location` (`location_id`)
- **Unique Key(s):** `uq_ref_location_location_code` (`location_code`)
- **Foreign Key(s):** `fk_ref_location_state_code`: `state_code` -> `ref.state(state_code)`
- **CHECK Constraint(s):** `ck_ref_location_location_type`: `location_type IN ('PLANT', 'DC')`

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `location_id` | `INT` | NOT NULL | PK | - |
| 2 | `location_code` | `VARCHAR(40)` | NOT NULL | UK | - |
| 3 | `location_name` | `NVARCHAR(200)` | NOT NULL | - | - |
| 4 | `location_type` | `VARCHAR(40)` | NOT NULL | - | CHECK: `location_type IN ('PLANT', 'DC')` |
| 5 | `state_code` | `CHAR(2)` | NOT NULL | FK | References `ref.state(state_code)` |
| 6 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 7 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 8 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 9 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `ref.product_department`

- **Description:** Top-level product hierarchy grouping (5 departments).
- **Grain:** One product department  |  **Rows (`full`):** 5
- **Primary Key:** `pk_ref_product_department` (`product_department_id`)
- **Unique Key(s):** `uq_ref_product_department_product_department_name` (`product_department_name`)

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `product_department_id` | `INT` | NOT NULL | PK | - |
| 2 | `product_department_name` | `NVARCHAR(200)` | NOT NULL | UK | - |
| 3 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 4 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 5 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 6 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `ref.item_category`

- **Description:** Mid-level product category belonging to one product department (16 categories).
- **Grain:** One item category  |  **Rows (`full`):** 16
- **Primary Key:** `pk_ref_item_category` (`category_id`)
- **Unique Key(s):** `uq_ref_item_category_category_name` (`category_name`)
- **Foreign Key(s):** `fk_ref_item_category_product_department_id`: `product_department_id` -> `ref.product_department(product_department_id)`

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `category_id` | `INT` | NOT NULL | PK | - |
| 2 | `category_name` | `NVARCHAR(200)` | NOT NULL | UK | - |
| 3 | `product_department_id` | `INT` | NOT NULL | FK | References `ref.product_department(product_department_id)` |
| 4 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 5 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 6 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 7 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `ref.item`

- **Description:** Master item catalogue covering MAKE finished goods, BUY merchandise, and raw materials (104 items).
- **Grain:** One SKU (finished good, merchandise, or raw material)  |  **Rows (`full`):** 104
- **Primary Key:** `pk_ref_item` (`item_id`)
- **Unique Key(s):** `uq_ref_item_item_code` (`item_code`)
- **Foreign Key(s):** `fk_ref_item_category_id`: `category_id` -> `ref.item_category(category_id)`
- **CHECK Constraint(s):** `ck_ref_item_item_type`: `item_type IN ('FINISHED_GOOD', 'MERCHANDISE', 'RAW_MATERIAL')`; `ck_ref_item_make_buy_flag`: `make_buy_flag IN ('MAKE', 'BUY')`; `ck_ref_item_unit_of_measure`: `unit_of_measure IN ('EA', 'KG')`

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `item_id` | `INT` | NOT NULL | PK | - |
| 2 | `item_code` | `VARCHAR(40)` | NOT NULL | UK | - |
| 3 | `item_name` | `NVARCHAR(200)` | NOT NULL | - | - |
| 4 | `category_id` | `INT` | NOT NULL | FK | References `ref.item_category(category_id)` |
| 5 | `item_type` | `VARCHAR(40)` | NOT NULL | - | CHECK: `item_type IN ('FINISHED_GOOD', 'MERCHANDISE', 'RAW_MATERIAL')` |
| 6 | `make_buy_flag` | `VARCHAR(40)` | NOT NULL | - | CHECK: `make_buy_flag IN ('MAKE', 'BUY')` |
| 7 | `unit_of_measure` | `VARCHAR(40)` | NOT NULL | - | CHECK: `unit_of_measure IN ('EA', 'KG')` |
| 8 | `list_price` | `DECIMAL(18,2)` | NULL | - | - |
| 9 | `is_active` | `BIT` | NOT NULL | - | - |
| 10 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 11 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 12 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 13 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `ref.item_price_history`

- **Description:** Dated list-price history of the 92 sellable items (finished goods and merchandise; raw materials have no list price). One row per price version: versions of an item are contiguous (`effective_from` of the next = `effective_to` of the previous + 1 day), the first starts on the opening date `2009-12-31`, later ones on the first day of the month the price changed, and the version in force ends `9999-12-31` with the same price as `ref.item.list_price`. Source of the SCD2 versions of `DF_DW.dw.dim_item`.
- **Grain:** One list-price version of a sellable item  |  **Rows (`full`):** 1,184
- **Primary Key:** `pk_ref_item_price_history` (`item_price_history_id`)
- **Unique Key(s):** `uq_ref_item_price_history_item_from` (`item_id`, `effective_from`)
- **Foreign Key(s):** `fk_ref_item_price_history_item_id`: `item_id` -> `ref.item(item_id)`
- **CHECK Constraint(s):** None

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `item_price_history_id` | `INT` | NOT NULL | PK | - |
| 2 | `item_id` | `INT` | NOT NULL | FK, UK | References `ref.item(item_id)` |
| 3 | `effective_from` | `DATE` | NOT NULL | UK | First day the price applies. |
| 4 | `effective_to` | `DATE` | NOT NULL | - | Last day the price applies; `9999-12-31` for the current price. |
| 5 | `list_price` | `DECIMAL(18,2)` | NOT NULL | - | List price during the version. |
| 6 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`PWS`). |
| 7 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | `<item_code>-<effective_from>`. |
| 8 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created (`effective_from`). |
| 9 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `ref.department`

- **Description:** 6 internal company departments used for operating expenses and budgets.
- **Grain:** One organizational cost center  |  **Rows (`full`):** 6
- **Primary Key:** `pk_ref_department` (`department_id`)
- **Unique Key(s):** `uq_ref_department_department_name` (`department_name`)

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `department_id` | `INT` | NOT NULL | PK | - |
| 2 | `department_name` | `NVARCHAR(200)` | NOT NULL | UK | - |
| 3 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 4 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 5 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 6 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `ref.reason_code`

- **Description:** Fixed codes for production delays and goods receipt rejections (5 codes).
- **Grain:** One standardized exception code  |  **Rows (`full`):** 5
- **Primary Key:** `pk_ref_reason_code` (`reason_code`)
- **CHECK Constraint(s):** `ck_ref_reason_code_reason_category`: `reason_category IN ('PRODUCTION_DELAY', 'RECEIPT_REJECTION')`

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `reason_code` | `VARCHAR(40)` | NOT NULL | PK | - |
| 2 | `description` | `NVARCHAR(200)` | NOT NULL | - | - |
| 3 | `reason_category` | `VARCHAR(40)` | NOT NULL | - | CHECK: `reason_category IN ('PRODUCTION_DELAY', 'RECEIPT_REJECTION')` |
| 4 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 5 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 6 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 7 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `ref.service_area`

- **Description:** Maps each US state/DC to its primary serving distribution center and straight-line distance.
- **Grain:** One state-to-DC assignment  |  **Rows (`full`):** 51
- **Primary Key:** `pk_ref_service_area` (`state_code`)
- **Foreign Key(s):** `fk_ref_service_area_state_code`: `state_code` -> `ref.state(state_code)`; `fk_ref_service_area_location_id`: `location_id` -> `ref.location(location_id)`

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `state_code` | `CHAR(2)` | NOT NULL | PK, FK | References `ref.state(state_code)` |
| 2 | `location_id` | `INT` | NOT NULL | FK | References `ref.location(location_id)` |
| 3 | `distance_miles` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 4 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 5 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 6 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 7 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `ref.freight_rate`

- **Description:** Outbound freight rate card used to price customer shipments.
- **Grain:** One ship mode x distance band rate  |  **Rows (`full`):** 16
- **Primary Key:** `pk_ref_freight_rate` (`freight_rate_id`)

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `freight_rate_id` | `INT` | NOT NULL | PK | - |
| 2 | `ship_mode` | `VARCHAR(40)` | NOT NULL | - | - |
| 3 | `min_distance_miles` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 4 | `max_distance_miles` | `DECIMAL(18,2)` | NULL | - | - |
| 5 | `cost_per_unit` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 6 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 7 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 8 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 9 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

### 2.2 Procurement Schema (`[proc]`)

#### `proc.supplier`

- **Description:** 35 suppliers (manufacturers/distributors), active from 2009-01-01.
- **Grain:** One external supplier  |  **Rows (`full`):** 35
- **Primary Key:** `pk_proc_supplier` (`supplier_id`)
- **Unique Key(s):** `uq_proc_supplier_supplier_code` (`supplier_code`)
- **CHECK Constraint(s):** `ck_proc_supplier_classification`: `classification IN ('MANUFACTURER', 'DISTRIBUTOR', 'BOTH')`; `ck_proc_supplier_status`: `status IN ('ACTIVE', 'INACTIVE')`

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `supplier_id` | `INT` | NOT NULL | PK | - |
| 2 | `supplier_code` | `VARCHAR(40)` | NOT NULL | UK | - |
| 3 | `supplier_name` | `NVARCHAR(200)` | NOT NULL | - | - |
| 4 | `classification` | `VARCHAR(40)` | NOT NULL | - | CHECK: `classification IN ('MANUFACTURER', 'DISTRIBUTOR', 'BOTH')` |
| 5 | `country_code` | `CHAR(2)` | NOT NULL | - | - |
| 6 | `payment_terms_days` | `INT` | NOT NULL | - | - |
| 7 | `status` | `NVARCHAR(200)` | NOT NULL | - | CHECK: `status IN ('ACTIVE', 'INACTIVE')` |
| 8 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 9 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 10 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 11 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `proc.supplier_item`

- **Description:** Agreed unit price, lead time, and preferred-supplier indicator per item.
- **Grain:** One supplier x item sourcing offer  |  **Rows (`full`):** 137
- **Primary Key:** `pk_proc_supplier_item` (`supplier_id, item_id`)
- **Foreign Key(s):** `fk_proc_supplier_item_supplier_id`: `supplier_id` -> `proc.supplier(supplier_id)`; `fk_proc_supplier_item_item_id`: `item_id` -> `ref.item(item_id)`

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `supplier_id` | `INT` | NOT NULL | PK, FK | References `proc.supplier(supplier_id)` |
| 2 | `item_id` | `INT` | NOT NULL | PK, FK | References `ref.item(item_id)` |
| 3 | `unit_price` | `DECIMAL(18,4)` | NOT NULL | - | - |
| 4 | `lead_time_days` | `INT` | NOT NULL | - | - |
| 5 | `is_preferred` | `BIT` | NOT NULL | - | - |
| 6 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 7 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 8 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 9 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `proc.purchase_order`

- **Description:** Orders placed with suppliers, including expected delivery date and expedite cost.
- **Grain:** One purchase order header  |  **Rows (`full`):** 8,853
- **Primary Key:** `pk_proc_purchase_order` (`po_id`)
- **Unique Key(s):** `uq_proc_purchase_order_po_number` (`po_number`)
- **Foreign Key(s):** `fk_proc_purchase_order_supplier_id`: `supplier_id` -> `proc.supplier(supplier_id)`; `fk_proc_purchase_order_location_id`: `location_id` -> `ref.location(location_id)`
- **CHECK Constraint(s):** `ck_proc_purchase_order_status`: `status IN ('OPEN', 'PARTIALLY_RECEIVED', 'CLOSED', 'CANCELED')`
- **Index(es):** `ix_po_supplier_date` (`supplier_id, po_date`)

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `po_id` | `INT` | NOT NULL | PK | - |
| 2 | `po_number` | `NVARCHAR(200)` | NOT NULL | UK | - |
| 3 | `supplier_id` | `INT` | NOT NULL | FK | References `proc.supplier(supplier_id)` |
| 4 | `location_id` | `INT` | NOT NULL | FK | References `ref.location(location_id)` |
| 5 | `po_date` | `DATE` | NOT NULL | - | - |
| 6 | `expected_delivery_date` | `DATE` | NOT NULL | - | - |
| 7 | `status` | `NVARCHAR(200)` | NOT NULL | - | CHECK: `status IN ('OPEN', 'PARTIALLY_RECEIVED', 'CLOSED', 'CANCELED')` |
| 8 | `is_expedited` | `BIT` | NOT NULL | - | - |
| 9 | `expedite_cost` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 10 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 11 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 12 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 13 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `proc.purchase_order_line`

- **Description:** Ordered and canceled quantities plus agreed unit price per item on a PO.
- **Grain:** One purchase order line  |  **Rows (`full`):** 9,988
- **Primary Key:** `pk_proc_purchase_order_line` (`po_line_id`)
- **Foreign Key(s):** `fk_proc_purchase_order_line_po_id`: `po_id` -> `proc.purchase_order(po_id)`; `fk_proc_purchase_order_line_item_id`: `item_id` -> `ref.item(item_id)`

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `po_line_id` | `INT` | NOT NULL | PK | - |
| 2 | `po_id` | `INT` | NOT NULL | FK | References `proc.purchase_order(po_id)` |
| 3 | `line_number` | `INT` | NOT NULL | - | - |
| 4 | `item_id` | `INT` | NOT NULL | FK | References `ref.item(item_id)` |
| 5 | `ordered_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 6 | `unit_price` | `DECIMAL(18,4)` | NOT NULL | - | - |
| 7 | `canceled_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 8 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 9 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 10 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 11 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `proc.goods_receipt`

- **Description:** Physical delivery event against a purchase order at a receiving location.
- **Grain:** One goods receipt header  |  **Rows (`full`):** 10,394
- **Primary Key:** `pk_proc_goods_receipt` (`receipt_id`)
- **Unique Key(s):** `uq_proc_goods_receipt_receipt_number` (`receipt_number`)
- **Foreign Key(s):** `fk_proc_goods_receipt_po_id`: `po_id` -> `proc.purchase_order(po_id)`; `fk_proc_goods_receipt_location_id`: `location_id` -> `ref.location(location_id)`
- **Index(es):** `ix_gr_po_date` (`po_id, receipt_date`)

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `receipt_id` | `INT` | NOT NULL | PK | - |
| 2 | `receipt_number` | `NVARCHAR(200)` | NOT NULL | UK | - |
| 3 | `po_id` | `INT` | NOT NULL | FK | References `proc.purchase_order(po_id)` |
| 4 | `location_id` | `INT` | NOT NULL | FK | References `ref.location(location_id)` |
| 5 | `receipt_date` | `DATE` | NOT NULL | - | - |
| 6 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 7 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 8 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 9 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `proc.goods_receipt_line`

- **Description:** Received, accepted, and rejected quantities with optional rejection reason code.
- **Grain:** One goods receipt line  |  **Rows (`full`):** 11,275
- **Primary Key:** `pk_proc_goods_receipt_line` (`receipt_line_id`)
- **Foreign Key(s):** `fk_proc_goods_receipt_line_receipt_id`: `receipt_id` -> `proc.goods_receipt(receipt_id)`; `fk_proc_goods_receipt_line_po_line_id`: `po_line_id` -> `proc.purchase_order_line(po_line_id)`; `fk_proc_goods_receipt_line_rejection_reason_code`: `rejection_reason_code` -> `ref.reason_code(reason_code)`

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `receipt_line_id` | `INT` | NOT NULL | PK | - |
| 2 | `receipt_id` | `INT` | NOT NULL | FK | References `proc.goods_receipt(receipt_id)` |
| 3 | `po_line_id` | `INT` | NOT NULL | FK | References `proc.purchase_order_line(po_line_id)` |
| 4 | `received_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 5 | `accepted_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 6 | `rejected_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 7 | `rejection_reason_code` | `VARCHAR(40)` | NULL | FK | References `ref.reason_code(reason_code)` |
| 8 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 9 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 10 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 11 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

### 2.3 Inventory Schema (`inv`)

#### `inv.item_location_policy`

- **Description:** Defines reorder point, target stock, and replenishment policy per stocked location.
- **Grain:** One item x location stocking policy  |  **Rows (`full`):** 402
- **Primary Key:** `pk_inv_item_location_policy` (`item_id, location_id`)
- **Foreign Key(s):** `fk_inv_item_location_policy_item_id`: `item_id` -> `ref.item(item_id)`; `fk_inv_item_location_policy_location_id`: `location_id` -> `ref.location(location_id)`

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `item_id` | `INT` | NOT NULL | PK, FK | References `ref.item(item_id)` |
| 2 | `location_id` | `INT` | NOT NULL | PK, FK | References `ref.location(location_id)` |
| 3 | `reorder_point` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 4 | `reorder_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 5 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 6 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 7 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 8 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `inv.stock_transfer`

- **Description:** Replenishment movement between locations with ship/receipt dates and expedite cost.
- **Grain:** One plant-to-DC stock transfer  |  **Rows (`full`):** 2,712
- **Primary Key:** `pk_inv_stock_transfer` (`transfer_id`)
- **Unique Key(s):** `uq_inv_stock_transfer_transfer_number` (`transfer_number`)
- **Foreign Key(s):** `fk_inv_stock_transfer_item_id`: `item_id` -> `ref.item(item_id)`; `fk_inv_stock_transfer_from_location_id`: `from_location_id` -> `ref.location(location_id)`; `fk_inv_stock_transfer_to_location_id`: `to_location_id` -> `ref.location(location_id)`

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `transfer_id` | `INT` | NOT NULL | PK | - |
| 2 | `transfer_number` | `NVARCHAR(200)` | NOT NULL | UK | - |
| 3 | `item_id` | `INT` | NOT NULL | FK | References `ref.item(item_id)` |
| 4 | `from_location_id` | `INT` | NOT NULL | FK | References `ref.location(location_id)` |
| 5 | `to_location_id` | `INT` | NOT NULL | FK | References `ref.location(location_id)` |
| 6 | `ship_date` | `DATE` | NOT NULL | - | - |
| 7 | `receipt_date` | `DATE` | NULL | - | - |
| 8 | `quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 9 | `is_expedited` | `BIT` | NOT NULL | - | - |
| 10 | `expedite_cost` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 11 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 12 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 13 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 14 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `inv.inventory_transaction`

- **Description:** Immutable stock movement log carrying moving weighted average cost after each event.
- **Grain:** One inventory ledger movement  |  **Rows (`full`):** 649,046
- **Primary Key:** `pk_inv_inventory_transaction` (`transaction_id`)
- **Foreign Key(s):** `fk_inv_inventory_transaction_item_id`: `item_id` -> `ref.item(item_id)`; `fk_inv_inventory_transaction_location_id`: `location_id` -> `ref.location(location_id)`; `fk_inv_inventory_transaction_receipt_line_id`: `receipt_line_id` -> `proc.goods_receipt_line(receipt_line_id)`; `fk_inv_inventory_transaction_production_issue_id`: `production_issue_id` -> `mfg.production_issue(production_issue_id)`; `fk_inv_inventory_transaction_production_order_id`: `production_order_id` -> `mfg.production_order(production_order_id)`; `fk_inv_inventory_transaction_transfer_id`: `transfer_id` -> `inv.stock_transfer(transfer_id)`; `fk_inv_inventory_transaction_order_line_id`: `order_line_id` -> `sales.sales_order_line(order_line_id)`
- **CHECK Constraint(s):** `ck_inv_inventory_transaction_transaction_type`: `transaction_type IN ('OPENING_BALANCE', 'PURCHASE_RECEIPT', 'PRODUCTION_ISSUE', 'PRODUCTION_RECEIPT', 'TRANSFER_OUT', 'TRANSFER_IN', 'SALES_SHIPMENT')`
- **Index(es):** `ix_inv_tx_item_loc_date` (`item_id, location_id, transaction_date`)

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `transaction_id` | `INT` | NOT NULL | PK | - |
| 2 | `item_id` | `INT` | NOT NULL | FK | References `ref.item(item_id)` |
| 3 | `location_id` | `INT` | NOT NULL | FK | References `ref.location(location_id)` |
| 4 | `transaction_date` | `DATE` | NOT NULL | - | - |
| 5 | `transaction_type` | `VARCHAR(40)` | NOT NULL | - | CHECK: `transaction_type IN ('OPENING_BALANCE', 'PURCHASE_RECEIPT', 'PRODUCTION_ISSUE', 'PRODUCTION_RECEIPT', 'TRANSFER_OUT', 'TRANSFER_IN', 'SALES_SHIPMENT')` |
| 6 | `quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 7 | `unit_cost` | `DECIMAL(18,4)` | NOT NULL | - | - |
| 8 | `value` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 9 | `average_cost_after` | `DECIMAL(18,4)` | NOT NULL | - | - |
| 10 | `receipt_line_id` | `INT` | NULL | FK | References `proc.goods_receipt_line(receipt_line_id)` |
| 11 | `production_issue_id` | `INT` | NULL | FK | References `mfg.production_issue(production_issue_id)` |
| 12 | `production_order_id` | `INT` | NULL | FK | References `mfg.production_order(production_order_id)` |
| 13 | `transfer_id` | `INT` | NULL | FK | References `inv.stock_transfer(transfer_id)` |
| 14 | `order_line_id` | `INT` | NULL | FK | References `sales.sales_order_line(order_line_id)` |
| 15 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 16 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 17 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 18 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

### 2.4 Manufacturing Schema (`mfg`)

#### `mfg.bom`

- **Description:** Standard Bill of Materials specifying raw material quantity required per finished unit.
- **Grain:** One finished item x component BOM line  |  **Rows (`full`):** 86
- **Primary Key:** `pk_mfg_bom` (`finished_item_id, component_item_id`)
- **Foreign Key(s):** `fk_mfg_bom_finished_item_id`: `finished_item_id` -> `ref.item(item_id)`; `fk_mfg_bom_component_item_id`: `component_item_id` -> `ref.item(item_id)`

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `finished_item_id` | `INT` | NOT NULL | PK, FK | References `ref.item(item_id)` |
| 2 | `component_item_id` | `INT` | NOT NULL | PK, FK | References `ref.item(item_id)` |
| 3 | `quantity_per_unit` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 4 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 5 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 6 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 7 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `mfg.production_order`

- **Description:** Work order at Canton Plant with planned/good/scrap quantities and optional delay cause.
- **Grain:** One plant production run  |  **Rows (`full`):** 682
- **Primary Key:** `pk_mfg_production_order` (`production_order_id`)
- **Unique Key(s):** `uq_mfg_production_order_production_order_number` (`production_order_number`)
- **Foreign Key(s):** `fk_mfg_production_order_item_id`: `item_id` -> `ref.item(item_id)`; `fk_mfg_production_order_location_id`: `location_id` -> `ref.location(location_id)`; `fk_mfg_production_order_delay_reason_code`: `delay_reason_code` -> `ref.reason_code(reason_code)`; `fk_mfg_production_order_delayed_by_po_line_id`: `delayed_by_po_line_id` -> `proc.purchase_order_line(po_line_id)`
- **CHECK Constraint(s):** `ck_mfg_production_order_status`: `status IN ('PLANNED', 'IN_PROGRESS', 'COMPLETED')`
- **Index(es):** `ix_mo_item_start` (`item_id, planned_start_date`)

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `production_order_id` | `INT` | NOT NULL | PK | - |
| 2 | `production_order_number` | `NVARCHAR(200)` | NOT NULL | UK | - |
| 3 | `item_id` | `INT` | NOT NULL | FK | References `ref.item(item_id)` |
| 4 | `location_id` | `INT` | NOT NULL | FK | References `ref.location(location_id)` |
| 5 | `planned_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 6 | `planned_start_date` | `DATE` | NOT NULL | - | - |
| 7 | `actual_start_date` | `DATE` | NULL | - | - |
| 8 | `completion_date` | `DATE` | NULL | - | - |
| 9 | `good_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 10 | `scrap_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 11 | `status` | `NVARCHAR(200)` | NOT NULL | - | CHECK: `status IN ('PLANNED', 'IN_PROGRESS', 'COMPLETED')` |
| 12 | `delay_days` | `INT` | NOT NULL | - | - |
| 13 | `delay_reason_code` | `VARCHAR(40)` | NULL | FK | References `ref.reason_code(reason_code)` |
| 14 | `delayed_by_po_line_id` | `INT` | NULL | FK | References `proc.purchase_order_line(po_line_id)` |
| 15 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 16 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 17 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 18 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `mfg.production_issue`

- **Description:** Actual raw material consumed against a manufacturing order.
- **Grain:** One raw-material issue to a production order  |  **Rows (`full`):** 2,587
- **Primary Key:** `pk_mfg_production_issue` (`production_issue_id`)
- **Foreign Key(s):** `fk_mfg_production_issue_production_order_id`: `production_order_id` -> `mfg.production_order(production_order_id)`; `fk_mfg_production_issue_component_item_id`: `component_item_id` -> `ref.item(item_id)`

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `production_issue_id` | `INT` | NOT NULL | PK | - |
| 2 | `production_order_id` | `INT` | NOT NULL | FK | References `mfg.production_order(production_order_id)` |
| 3 | `component_item_id` | `INT` | NOT NULL | FK | References `ref.item(item_id)` |
| 4 | `issue_date` | `DATE` | NOT NULL | - | - |
| 5 | `issued_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 6 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 7 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 8 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 9 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

### 2.5 Sales & Distribution Schema (`sales`)

#### `sales.customer`

- **Description:** De-identified customer profile (no PII: no names, emails, passwords, or streets).
- **Grain:** One customer  |  **Rows (`full`):** 62,408
- **Primary Key:** `pk_sales_customer` (`customer_id`)
- **Unique Key(s):** `uq_sales_customer_customer_code` (`customer_code`)
- **Foreign Key(s):** `fk_sales_customer_state_code`: `state_code` -> `ref.state(state_code)`
- **CHECK Constraint(s):** `ck_sales_customer_segment`: `segment IN ('CONSUMER', 'BUSINESS', 'INSTITUTION')`

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `customer_id` | `INT` | NOT NULL | PK | - |
| 2 | `customer_code` | `VARCHAR(40)` | NOT NULL | UK | - |
| 3 | `segment` | `NVARCHAR(200)` | NOT NULL | - | CHECK: `segment IN ('CONSUMER', 'BUSINESS', 'INSTITUTION')` |
| 4 | `city` | `NVARCHAR(200)` | NOT NULL | - | - |
| 5 | `state_code` | `CHAR(2)` | NOT NULL | FK | References `ref.state(state_code)` |
| 6 | `postal_code` | `CHAR(5)` | NOT NULL | - | - |
| 7 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 8 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 9 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 10 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `sales.sales_order`

- **Description:** Customer order date, status, payment type, and credit-term segment context.
- **Grain:** One customer sales order header  |  **Rows (`full`):** 248,812
- **Primary Key:** `pk_sales_sales_order` (`order_id`)
- **Unique Key(s):** `uq_sales_sales_order_order_number` (`order_number`)
- **Foreign Key(s):** `fk_sales_sales_order_customer_id`: `customer_id` -> `sales.customer(customer_id)`
- **CHECK Constraint(s):** `ck_sales_sales_order_order_status`: `order_status IN ('COMPLETE', 'CLOSED', 'PENDING', 'PENDING_PAYMENT', 'PROCESSING', 'ON_HOLD', 'PAYMENT_REVIEW', 'CANCELED', 'SUSPECTED_FRAUD')`; `ck_sales_sales_order_payment_type`: `payment_type IN ('DEBIT', 'TRANSFER', 'PAYMENT', 'CASH')`
- **Index(es):** `ix_sales_order_datetime` (`order_datetime`); `ix_sales_order_customer` (`customer_id`)

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `order_id` | `INT` | NOT NULL | PK | - |
| 2 | `order_number` | `NVARCHAR(200)` | NOT NULL | UK | - |
| 3 | `customer_id` | `INT` | NOT NULL | FK | References `sales.customer(customer_id)` |
| 4 | `order_datetime` | `DATETIME2(0)` | NOT NULL | - | - |
| 5 | `order_status` | `VARCHAR(40)` | NOT NULL | - | CHECK: `order_status IN ('COMPLETE', 'CLOSED', 'PENDING', 'PENDING_PAYMENT', 'PROCESSING', 'ON_HOLD', 'PAYMENT_REVIEW', 'CANCELED', 'SUSPECTED_FRAUD')` |
| 6 | `payment_type` | `VARCHAR(40)` | NOT NULL | - | CHECK: `payment_type IN ('DEBIT', 'TRANSFER', 'PAYMENT', 'CASH')` |
| 7 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 8 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 9 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 10 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `sales.sales_order_line`

- **Description:** SKU quantity, unit price, discount, and net amount on an order.
- **Grain:** One customer order line  |  **Rows (`full`):** 733,982
- **Primary Key:** `pk_sales_sales_order_line` (`order_line_id`)
- **Foreign Key(s):** `fk_sales_sales_order_line_order_id`: `order_id` -> `sales.sales_order(order_id)`; `fk_sales_sales_order_line_item_id`: `item_id` -> `ref.item(item_id)`
- **Index(es):** `ix_sales_order_line_order` (`order_id`); `ix_sales_order_line_item` (`item_id`)

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `order_line_id` | `INT` | NOT NULL | PK | - |
| 2 | `order_id` | `INT` | NOT NULL | FK | References `sales.sales_order(order_id)` |
| 3 | `item_id` | `INT` | NOT NULL | FK | References `ref.item(item_id)` |
| 4 | `quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 5 | `unit_price` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 6 | `discount_amount` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 7 | `net_amount` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 8 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 9 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 10 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 11 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `sales.shipment`

- **Description:** One-to-one with shipped orders; revenue is recognised at shipment date.
- **Grain:** One shipped customer order  |  **Rows (`full`):** 219,550
- **Primary Key:** `pk_sales_shipment` (`shipment_id`)
- **Unique Key(s):** `uq_sales_shipment_order_id` (`order_id`)
- **Foreign Key(s):** `fk_sales_shipment_order_id`: `order_id` -> `sales.sales_order(order_id)`; `fk_sales_shipment_ship_from_location_id`: `ship_from_location_id` -> `ref.location(location_id)`
- **CHECK Constraint(s):** `ck_sales_shipment_ship_mode`: `ship_mode IN ('STANDARD_CLASS', 'SECOND_CLASS', 'FIRST_CLASS', 'SAME_DAY')`; `ck_sales_shipment_delivery_status`: `delivery_status IN ('LATE', 'ON_TIME', 'ADVANCE')`
- **Index(es):** `ix_shipment_datetime` (`ship_datetime`)

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `shipment_id` | `INT` | NOT NULL | PK | - |
| 2 | `order_id` | `INT` | NOT NULL | UK, FK | References `sales.sales_order(order_id)` |
| 3 | `ship_from_location_id` | `INT` | NOT NULL | FK | References `ref.location(location_id)` |
| 4 | `ship_datetime` | `DATETIME2(0)` | NOT NULL | - | - |
| 5 | `ship_mode` | `VARCHAR(40)` | NOT NULL | - | CHECK: `ship_mode IN ('STANDARD_CLASS', 'SECOND_CLASS', 'FIRST_CLASS', 'SAME_DAY')` |
| 6 | `scheduled_ship_days` | `INT` | NOT NULL | - | - |
| 7 | `actual_ship_days` | `INT` | NOT NULL | - | - |
| 8 | `delivery_status` | `VARCHAR(40)` | NOT NULL | - | CHECK: `delivery_status IN ('LATE', 'ON_TIME', 'ADVANCE')` |
| 9 | `freight_cost` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 10 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 11 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 12 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 13 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

### 2.6 Finance Schema (`fin`)

#### `fin.supplier_invoice`

- **Description:** Billed supplier invoice (includes flagged duplicate invoices for KPI-PRO-11).
- **Grain:** One supplier AP invoice header  |  **Rows (`full`):** 10,426
- **Primary Key:** `pk_fin_supplier_invoice` (`supplier_invoice_id`)
- **Unique Key(s):** `uq_fin_supplier_invoice_sup_no` (`supplier_id, supplier_invoice_number`)
- **Foreign Key(s):** `fk_fin_supplier_invoice_supplier_id`: `supplier_id` -> `proc.supplier(supplier_id)`
- **Index(es):** `ix_sup_inv_sup_date` (`supplier_id, invoice_date`)

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `supplier_invoice_id` | `INT` | NOT NULL | PK | - |
| 2 | `supplier_id` | `INT` | NOT NULL | UK, FK | References `proc.supplier(supplier_id)` |
| 3 | `supplier_invoice_number` | `NVARCHAR(200)` | NOT NULL | UK | - |
| 4 | `invoice_date` | `DATE` | NOT NULL | - | - |
| 5 | `due_date` | `DATE` | NOT NULL | - | - |
| 6 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 7 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 8 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 9 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `fin.supplier_invoice_line`

- **Description:** Billed quantity, unit price, and line amount tied to a PO line.
- **Grain:** One supplier AP invoice line  |  **Rows (`full`):** 11,308
- **Primary Key:** `pk_fin_supplier_invoice_line` (`supplier_invoice_line_id`)
- **Foreign Key(s):** `fk_fin_supplier_invoice_line_supplier_invoice_id`: `supplier_invoice_id` -> `fin.supplier_invoice(supplier_invoice_id)`; `fk_fin_supplier_invoice_line_po_line_id`: `po_line_id` -> `proc.purchase_order_line(po_line_id)`

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `supplier_invoice_line_id` | `INT` | NOT NULL | PK | - |
| 2 | `supplier_invoice_id` | `INT` | NOT NULL | FK | References `fin.supplier_invoice(supplier_invoice_id)` |
| 3 | `po_line_id` | `INT` | NOT NULL | FK | References `proc.purchase_order_line(po_line_id)` |
| 4 | `invoiced_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 5 | `unit_price` | `DECIMAL(18,4)` | NOT NULL | - | - |
| 6 | `line_amount` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 7 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 8 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 9 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 10 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `fin.supplier_payment`

- **Description:** Settles one supplier invoice in full.
- **Grain:** One supplier AP payment  |  **Rows (`full`):** 10,286
- **Primary Key:** `pk_fin_supplier_payment` (`supplier_payment_id`)
- **Unique Key(s):** `uq_fin_supplier_payment_supplier_invoice_id` (`supplier_invoice_id`)
- **Foreign Key(s):** `fk_fin_supplier_payment_supplier_invoice_id`: `supplier_invoice_id` -> `fin.supplier_invoice(supplier_invoice_id)`

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `supplier_payment_id` | `INT` | NOT NULL | PK | - |
| 2 | `supplier_invoice_id` | `INT` | NOT NULL | UK, FK | References `fin.supplier_invoice(supplier_invoice_id)` |
| 3 | `payment_date` | `DATE` | NOT NULL | - | - |
| 4 | `amount` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 5 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 6 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 7 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 8 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `fin.customer_invoice`

- **Description:** Issued upon shipment; CONSUMER pays immediately, BUSINESS/INSTITUTION on 30-day terms.
- **Grain:** One customer AR invoice  |  **Rows (`full`):** 219,550
- **Primary Key:** `pk_fin_customer_invoice` (`customer_invoice_id`)
- **Unique Key(s):** `uq_fin_customer_invoice_invoice_number` (`invoice_number`); `uq_fin_customer_invoice_shipment_id` (`shipment_id`)
- **Foreign Key(s):** `fk_fin_customer_invoice_shipment_id`: `shipment_id` -> `sales.shipment(shipment_id)`
- **Index(es):** `ix_cust_inv_date` (`invoice_date`)

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `customer_invoice_id` | `INT` | NOT NULL | PK | - |
| 2 | `invoice_number` | `NVARCHAR(200)` | NOT NULL | UK | - |
| 3 | `shipment_id` | `INT` | NOT NULL | UK, FK | References `sales.shipment(shipment_id)` |
| 4 | `invoice_date` | `DATE` | NOT NULL | - | - |
| 5 | `due_date` | `DATE` | NOT NULL | - | - |
| 6 | `amount` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 7 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 8 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 9 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 10 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `fin.customer_receipt`

- **Description:** Settles one customer invoice in full.
- **Grain:** One customer AR payment receipt  |  **Rows (`full`):** 218,598
- **Primary Key:** `pk_fin_customer_receipt` (`customer_receipt_id`)
- **Foreign Key(s):** `fk_fin_customer_receipt_customer_invoice_id`: `customer_invoice_id` -> `fin.customer_invoice(customer_invoice_id)`

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `customer_receipt_id` | `INT` | NOT NULL | PK | - |
| 2 | `customer_invoice_id` | `INT` | NOT NULL | FK | References `fin.customer_invoice(customer_invoice_id)` |
| 3 | `receipt_date` | `DATE` | NOT NULL | - | - |
| 4 | `amount` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 5 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 6 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 7 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 8 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `fin.budget`

- **Description:** Monthly OPERATING budgets (all 6 departments) and PURCHASING budget (Procurement).
- **Grain:** One department x month x budget type  |  **Rows (`full`):** 840
- **Primary Key:** `pk_fin_budget` (`budget_id`)
- **Foreign Key(s):** `fk_fin_budget_department_id`: `department_id` -> `ref.department(department_id)`
- **CHECK Constraint(s):** `ck_fin_budget_budget_type`: `budget_type IN ('OPERATING', 'PURCHASING')`

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `budget_id` | `INT` | NOT NULL | PK | - |
| 2 | `department_id` | `INT` | NOT NULL | FK | References `ref.department(department_id)` |
| 3 | `budget_month` | `DATE` | NOT NULL | - | - |
| 4 | `budget_type` | `VARCHAR(40)` | NOT NULL | - | CHECK: `budget_type IN ('OPERATING', 'PURCHASING')` |
| 5 | `budget_amount` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 6 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 7 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 8 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 9 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

#### `fin.operating_expense`

- **Description:** Monthly operating expenses (SALARIES, RENT, UTILITIES, OTHER); paid on incurrence date.
- **Grain:** One department x month x expense category  |  **Rows (`full`):** 2,880
- **Primary Key:** `pk_fin_operating_expense` (`expense_id`)
- **Foreign Key(s):** `fk_fin_operating_expense_department_id`: `department_id` -> `ref.department(department_id)`
- **CHECK Constraint(s):** `ck_fin_operating_expense_expense_category`: `expense_category IN ('SALARIES', 'RENT', 'UTILITIES', 'OTHER')`
- **Index(es):** `ix_opex_dept_date` (`department_id, expense_date`)

| # | Column | Data Type | Nullable | Keys | Constraint / Notes |
|---|---|---|---|---|---|
| 1 | `expense_id` | `INT` | NOT NULL | PK | - |
| 2 | `department_id` | `INT` | NOT NULL | FK | References `ref.department(department_id)` |
| 3 | `expense_date` | `DATE` | NOT NULL | - | - |
| 4 | `expense_category` | `VARCHAR(40)` | NOT NULL | - | CHECK: `expense_category IN ('SALARIES', 'RENT', 'UTILITIES', 'OTHER')` |
| 5 | `amount` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 6 | `source_system` | `VARCHAR(40)` | NOT NULL | - | Originating source code (`OMS`, `PWS`, `ACCT`, or `REF`). |
| 7 | `source_record_id` | `NVARCHAR(200)` | NOT NULL | - | Natural/source record identifier for provenance traceability. |
| 8 | `created_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was created. |
| 9 | `modified_at` | `DATETIME2(0)` | NOT NULL | - | Timestamp when the record was last modified. |

---

## 3. Consolidated Foreign Key Reference (All 51 FKs)

| # | Constraint Name | Child Table | Child Column | Parent Table | Parent Column |
|---|---|---|---|---|---|
| 1 | `fk_ref_location_state_code` | `ref.location` | `state_code` | `ref.state` | `state_code` |
| 2 | `fk_ref_item_category_product_department_id` | `ref.item_category` | `product_department_id` | `ref.product_department` | `product_department_id` |
| 3 | `fk_ref_item_category_id` | `ref.item` | `category_id` | `ref.item_category` | `category_id` |
| 4 | `fk_ref_service_area_state_code` | `ref.service_area` | `state_code` | `ref.state` | `state_code` |
| 5 | `fk_ref_service_area_location_id` | `ref.service_area` | `location_id` | `ref.location` | `location_id` |
| 6 | `fk_proc_supplier_item_supplier_id` | `proc.supplier_item` | `supplier_id` | `proc.supplier` | `supplier_id` |
| 7 | `fk_proc_supplier_item_item_id` | `proc.supplier_item` | `item_id` | `ref.item` | `item_id` |
| 8 | `fk_proc_purchase_order_supplier_id` | `proc.purchase_order` | `supplier_id` | `proc.supplier` | `supplier_id` |
| 9 | `fk_proc_purchase_order_location_id` | `proc.purchase_order` | `location_id` | `ref.location` | `location_id` |
| 10 | `fk_proc_purchase_order_line_po_id` | `proc.purchase_order_line` | `po_id` | `proc.purchase_order` | `po_id` |
| 11 | `fk_proc_purchase_order_line_item_id` | `proc.purchase_order_line` | `item_id` | `ref.item` | `item_id` |
| 12 | `fk_proc_goods_receipt_po_id` | `proc.goods_receipt` | `po_id` | `proc.purchase_order` | `po_id` |
| 13 | `fk_proc_goods_receipt_location_id` | `proc.goods_receipt` | `location_id` | `ref.location` | `location_id` |
| 14 | `fk_proc_goods_receipt_line_receipt_id` | `proc.goods_receipt_line` | `receipt_id` | `proc.goods_receipt` | `receipt_id` |
| 15 | `fk_proc_goods_receipt_line_po_line_id` | `proc.goods_receipt_line` | `po_line_id` | `proc.purchase_order_line` | `po_line_id` |
| 16 | `fk_proc_goods_receipt_line_rejection_reason_code` | `proc.goods_receipt_line` | `rejection_reason_code` | `ref.reason_code` | `reason_code` |
| 17 | `fk_inv_item_location_policy_item_id` | `inv.item_location_policy` | `item_id` | `ref.item` | `item_id` |
| 18 | `fk_inv_item_location_policy_location_id` | `inv.item_location_policy` | `location_id` | `ref.location` | `location_id` |
| 19 | `fk_inv_stock_transfer_item_id` | `inv.stock_transfer` | `item_id` | `ref.item` | `item_id` |
| 20 | `fk_inv_stock_transfer_from_location_id` | `inv.stock_transfer` | `from_location_id` | `ref.location` | `location_id` |
| 21 | `fk_inv_stock_transfer_to_location_id` | `inv.stock_transfer` | `to_location_id` | `ref.location` | `location_id` |
| 22 | `fk_inv_inventory_transaction_item_id` | `inv.inventory_transaction` | `item_id` | `ref.item` | `item_id` |
| 23 | `fk_inv_inventory_transaction_location_id` | `inv.inventory_transaction` | `location_id` | `ref.location` | `location_id` |
| 24 | `fk_inv_inventory_transaction_receipt_line_id` | `inv.inventory_transaction` | `receipt_line_id` | `proc.goods_receipt_line` | `receipt_line_id` |
| 25 | `fk_inv_inventory_transaction_production_issue_id` | `inv.inventory_transaction` | `production_issue_id` | `mfg.production_issue` | `production_issue_id` |
| 26 | `fk_inv_inventory_transaction_production_order_id` | `inv.inventory_transaction` | `production_order_id` | `mfg.production_order` | `production_order_id` |
| 27 | `fk_inv_inventory_transaction_transfer_id` | `inv.inventory_transaction` | `transfer_id` | `inv.stock_transfer` | `transfer_id` |
| 28 | `fk_inv_inventory_transaction_order_line_id` | `inv.inventory_transaction` | `order_line_id` | `sales.sales_order_line` | `order_line_id` |
| 29 | `fk_mfg_bom_finished_item_id` | `mfg.bom` | `finished_item_id` | `ref.item` | `item_id` |
| 30 | `fk_mfg_bom_component_item_id` | `mfg.bom` | `component_item_id` | `ref.item` | `item_id` |
| 31 | `fk_mfg_production_order_item_id` | `mfg.production_order` | `item_id` | `ref.item` | `item_id` |
| 32 | `fk_mfg_production_order_location_id` | `mfg.production_order` | `location_id` | `ref.location` | `location_id` |
| 33 | `fk_mfg_production_order_delay_reason_code` | `mfg.production_order` | `delay_reason_code` | `ref.reason_code` | `reason_code` |
| 34 | `fk_mfg_production_order_delayed_by_po_line_id` | `mfg.production_order` | `delayed_by_po_line_id` | `proc.purchase_order_line` | `po_line_id` |
| 35 | `fk_mfg_production_issue_production_order_id` | `mfg.production_issue` | `production_order_id` | `mfg.production_order` | `production_order_id` |
| 36 | `fk_mfg_production_issue_component_item_id` | `mfg.production_issue` | `component_item_id` | `ref.item` | `item_id` |
| 37 | `fk_sales_customer_state_code` | `sales.customer` | `state_code` | `ref.state` | `state_code` |
| 38 | `fk_sales_sales_order_customer_id` | `sales.sales_order` | `customer_id` | `sales.customer` | `customer_id` |
| 39 | `fk_sales_sales_order_line_order_id` | `sales.sales_order_line` | `order_id` | `sales.sales_order` | `order_id` |
| 40 | `fk_sales_sales_order_line_item_id` | `sales.sales_order_line` | `item_id` | `ref.item` | `item_id` |
| 41 | `fk_sales_shipment_order_id` | `sales.shipment` | `order_id` | `sales.sales_order` | `order_id` |
| 42 | `fk_sales_shipment_ship_from_location_id` | `sales.shipment` | `ship_from_location_id` | `ref.location` | `location_id` |
| 43 | `fk_fin_supplier_invoice_supplier_id` | `fin.supplier_invoice` | `supplier_id` | `proc.supplier` | `supplier_id` |
| 44 | `fk_fin_supplier_invoice_line_supplier_invoice_id` | `fin.supplier_invoice_line` | `supplier_invoice_id` | `fin.supplier_invoice` | `supplier_invoice_id` |
| 45 | `fk_fin_supplier_invoice_line_po_line_id` | `fin.supplier_invoice_line` | `po_line_id` | `proc.purchase_order_line` | `po_line_id` |
| 46 | `fk_fin_supplier_payment_supplier_invoice_id` | `fin.supplier_payment` | `supplier_invoice_id` | `fin.supplier_invoice` | `supplier_invoice_id` |
| 47 | `fk_fin_customer_invoice_shipment_id` | `fin.customer_invoice` | `shipment_id` | `sales.shipment` | `shipment_id` |
| 48 | `fk_fin_customer_receipt_customer_invoice_id` | `fin.customer_receipt` | `customer_invoice_id` | `fin.customer_invoice` | `customer_invoice_id` |
| 49 | `fk_fin_budget_department_id` | `fin.budget` | `department_id` | `ref.department` | `department_id` |
| 50 | `fk_fin_operating_expense_department_id` | `fin.operating_expense` | `department_id` | `ref.department` | `department_id` |
| 51 | `fk_ref_item_price_history_item_id` | `ref.item_price_history` | `item_id` | `ref.item` | `item_id` |

## 4. Consolidated `CHECK` Constraints Reference (All 18 Constraints)

| # | Constraint Name | Table | Expression |
|---|---|---|---|
| 1 | `ck_ref_state_region` | `ref.state` | `region IN ('NORTHEAST', 'MIDWEST', 'SOUTH', 'WEST')` |
| 2 | `ck_ref_location_location_type` | `ref.location` | `location_type IN ('PLANT', 'DC')` |
| 3 | `ck_ref_item_item_type` | `ref.item` | `item_type IN ('FINISHED_GOOD', 'MERCHANDISE', 'RAW_MATERIAL')` |
| 4 | `ck_ref_item_make_buy_flag` | `ref.item` | `make_buy_flag IN ('MAKE', 'BUY')` |
| 5 | `ck_ref_item_unit_of_measure` | `ref.item` | `unit_of_measure IN ('EA', 'KG')` |
| 6 | `ck_ref_reason_code_reason_category` | `ref.reason_code` | `reason_category IN ('PRODUCTION_DELAY', 'RECEIPT_REJECTION')` |
| 7 | `ck_proc_supplier_classification` | `proc.supplier` | `classification IN ('MANUFACTURER', 'DISTRIBUTOR', 'BOTH')` |
| 8 | `ck_proc_supplier_status` | `proc.supplier` | `status IN ('ACTIVE', 'INACTIVE')` |
| 9 | `ck_proc_purchase_order_status` | `proc.purchase_order` | `status IN ('OPEN', 'PARTIALLY_RECEIVED', 'CLOSED', 'CANCELED')` |
| 10 | `ck_inv_inventory_transaction_transaction_type` | `inv.inventory_transaction` | `transaction_type IN ('OPENING_BALANCE', 'PURCHASE_RECEIPT', 'PRODUCTION_ISSUE', 'PRODUCTION_RECEIPT', 'TRANSFER_OUT', 'TRANSFER_IN', 'SALES_SHIPMENT')` |
| 11 | `ck_mfg_production_order_status` | `mfg.production_order` | `status IN ('PLANNED', 'IN_PROGRESS', 'COMPLETED')` |
| 12 | `ck_sales_customer_segment` | `sales.customer` | `segment IN ('CONSUMER', 'BUSINESS', 'INSTITUTION')` |
| 13 | `ck_sales_sales_order_order_status` | `sales.sales_order` | `order_status IN ('COMPLETE', 'CLOSED', 'PENDING', 'PENDING_PAYMENT', 'PROCESSING', 'ON_HOLD', 'PAYMENT_REVIEW', 'CANCELED', 'SUSPECTED_FRAUD')` |
| 14 | `ck_sales_sales_order_payment_type` | `sales.sales_order` | `payment_type IN ('DEBIT', 'TRANSFER', 'PAYMENT', 'CASH')` |
| 15 | `ck_sales_shipment_ship_mode` | `sales.shipment` | `ship_mode IN ('STANDARD_CLASS', 'SECOND_CLASS', 'FIRST_CLASS', 'SAME_DAY')` |
| 16 | `ck_sales_shipment_delivery_status` | `sales.shipment` | `delivery_status IN ('LATE', 'ON_TIME', 'ADVANCE')` |
| 17 | `ck_fin_budget_budget_type` | `fin.budget` | `budget_type IN ('OPERATING', 'PURCHASING')` |
| 18 | `ck_fin_operating_expense_expense_category` | `fin.operating_expense` | `expense_category IN ('SALARIES', 'RENT', 'UTILITIES', 'OTHER')` |

## 5. Consolidated Indexes Reference (All 12 Indexes)

| # | Index Name | Table | Unique | Columns |
|---|---|---|---|---|
| 1 | `ix_sales_order_datetime` | `sales.sales_order` | No | `order_datetime` |
| 2 | `ix_sales_order_customer` | `sales.sales_order` | No | `customer_id` |
| 3 | `ix_sales_order_line_order` | `sales.sales_order_line` | No | `order_id` |
| 4 | `ix_sales_order_line_item` | `sales.sales_order_line` | No | `item_id` |
| 5 | `ix_shipment_datetime` | `sales.shipment` | No | `ship_datetime` |
| 6 | `ix_inv_tx_item_loc_date` | `inv.inventory_transaction` | No | `item_id, location_id, transaction_date` |
| 7 | `ix_po_supplier_date` | `proc.purchase_order` | No | `supplier_id, po_date` |
| 8 | `ix_gr_po_date` | `proc.goods_receipt` | No | `po_id, receipt_date` |
| 9 | `ix_mo_item_start` | `mfg.production_order` | No | `item_id, planned_start_date` |
| 10 | `ix_cust_inv_date` | `fin.customer_invoice` | No | `invoice_date` |
| 11 | `ix_sup_inv_sup_date` | `fin.supplier_invoice` | No | `supplier_id, invoice_date` |
| 12 | `ix_opex_dept_date` | `fin.operating_expense` | No | `department_id, expense_date` |
