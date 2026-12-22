# DataForge OLAP Data Dictionary (`DF_DW`)

**Purpose:**

a. Provide the complete, DDL-verified column-level data dictionary for the star-schema analytical warehouse **`DF_DW`** (SQL Server 2022, schemas `etl`, `dw`, `rpt`).

b. Document every **Primary Key (`PK`)**, **Unique Key (`UK`)**, **Foreign Key (`FK`)**, **Default**, **`IDENTITY` surrogate key**, **SCD type**, **unknown member (`-1`)**, **index**, and **lineage mapping** back to `DF_ERP`, generated directly from [01_create_dw_database_and_schemas.sql](../../sql/dw/01_create_dw_database_and_schemas.sql), [02_create_dimensions.sql](../../sql/dw/02_create_dimensions.sql), and [03_create_facts.sql](../../sql/dw/03_create_facts.sql).

c. Catalog all **43 Power BI reporting views** across [08_create_rpt_views.sql](../../sql/dw/08_create_rpt_views.sql) and [10_create_pbi_star_views.sql](../../sql/dw/10_create_pbi_star_views.sql).

---

## 1. Warehouse Summary & Modeling Conventions

| # | Metric | Count / Rule |
|---|---|---|
| a | Schemas | **3** active (`etl`, `dw`, `rpt`) — `stg` and `dq` reserved for optional dirty-extract ETL practice |
| b | ETL Control Tables (`etl.*`) | **2** |
| c | Conformed Dimensions (`dw.dim_*`) | **15** (all seeded with `-1` unknown member row) |
| d | Fact Tables (`dw.fact_*`) | **18** |
| e | Inline Foreign Keys (`FK`) | **81** |
| f | Explicit Fact Indexes | **3** |
| g | Reporting Views (`rpt.*`) | **43** (8 flat + 35 Power BI star-schema/reference) |
| h | Unknown Member Convention | Every `dw.dim_*` table contains surrogate key `-1` so missing references never drop fact rows. |
| i | Slowly Changing Dimensions | `dim_item` and `dim_supplier` use **SCD Type 2** (`effective_from`, `effective_to`, `is_current`). Other dims are `SCD1` or `Static`. |
| j | Semi-Additive Snapshot Rule | `fact_inventory_daily` (`closing_quantity`, `closing_value`) and `fact_open_item_monthly` (`open_amount`) must never be summed across multiple dates. |
| k | Check Constraints | None declared in `DF_DW` (domain validation is enforced upstream in `DF_ERP` by `sql/erp/04_check_constraints.sql`). |

### 1.1 Table Inventory

| # | Group | Table | Type / SCD | Grain | Source Lineage (`DF_ERP` / Config) |
|---|---|---|---|---|---|
| 1 | ETL Control | `etl.match_tolerance` | Static | One tolerance rule set | Seeded config (0 units qty, 1% price) |
| 2 | ETL Control | `etl.load_run` | Append | One script execution log | ETL scripts 05-07 |
| 3 | Dimension | `dw.dim_date` | Static | One calendar day (2009-01-01 to 2020-12-31) | Generated calendar (4,383 days + -1 row) |
| 4 | Dimension | `dw.dim_item` | SCD2 | One item version | DF_ERP.ref.item, ref.item_category, ref.product_department |
| 5 | Dimension | `dw.dim_supplier` | SCD2 | One supplier version | DF_ERP.[proc].supplier |
| 6 | Dimension | `dw.dim_location` | SCD1 | One facility (PLANT or DC) | DF_ERP.ref.location, ref.state |
| 7 | Dimension | `dw.dim_geography` | SCD1 | One US state or DC | DF_ERP.ref.state, ref.service_area, ref.location |
| 8 | Dimension | `dw.dim_customer` | SCD1 | One customer | DF_ERP.sales.customer, ref.state |
| 9 | Dimension | `dw.dim_department` | SCD1 | One internal department | DF_ERP.ref.department |
| 10 | Dimension | `dw.dim_reason_code` | SCD1 | One exception reason code | DF_ERP.ref.reason_code |
| 11 | Dimension | `dw.dim_ship_mode` | SCD1 | One ship mode | DF_ERP.ref.freight_rate |
| 12 | Dimension | `dw.dim_order_profile` | SCD1 | One (order_status, payment_type) pair | DF_ERP.sales.sales_order |
| 13 | Dimension | `dw.dim_purchase_profile` | Static | One PO status | Static values |
| 14 | Dimension | `dw.dim_movement_type` | Static | One inventory movement type | Static values |
| 15 | Dimension | `dw.dim_expense_category` | Static | One expense category | Static values |
| 16 | Dimension | `dw.dim_budget_type` | Static | One budget type | Static values |
| 17 | Dimension | `dw.dim_ageing_bucket` | Static | One AP/AR ageing bucket | Static values |
| 18 | Order-to-Cash Fact | `dw.fact_sales_order_line` | Fact | One customer order line | DF_ERP.sales.sales_order_line, sales.sales_order, sales.shipment, inv.inventory_transaction |
| 19 | Order-to-Cash Fact | `dw.fact_shipment` | Fact | One shipped customer order | DF_ERP.sales.shipment, sales.sales_order, sales.sales_order_line |
| 20 | Order-to-Cash Fact | `dw.fact_customer_invoice` | Fact | One customer AR invoice | DF_ERP.fin.customer_invoice, sales.shipment, sales.sales_order, fin.customer_receipt |
| 21 | Order-to-Cash Fact | `dw.fact_customer_receipt` | Fact | One customer AR payment receipt | DF_ERP.fin.customer_receipt, fin.customer_invoice |
| 22 | Procure-to-Pay Fact | `dw.fact_purchase_order` | Fact | One purchase order header | DF_ERP.[proc].purchase_order, [proc].purchase_order_line |
| 23 | Procure-to-Pay Fact | `dw.fact_purchase_order_line` | Fact | One purchase order line | DF_ERP.[proc].purchase_order_line, [proc].purchase_order |
| 24 | Procure-to-Pay Fact | `dw.fact_procure_to_pay` | Fact | One PO line lifecycle | DF_ERP.[proc].purchase_order_line, [proc].goods_receipt_line, fin.supplier_invoice_line |
| 25 | Procure-to-Pay Fact | `dw.fact_goods_receipt_line` | Fact | One goods receipt line | DF_ERP.[proc].goods_receipt_line, [proc].goods_receipt, [proc].purchase_order |
| 26 | Procure-to-Pay Fact | `dw.fact_supplier_invoice_line` | Fact | One supplier invoice line | DF_ERP.fin.supplier_invoice_line, fin.supplier_invoice, [proc].purchase_order_line, [proc].goods_receipt_line, etl.match_tolerance |
| 27 | Procure-to-Pay Fact | `dw.fact_supplier_payment` | Fact | One supplier AP payment | DF_ERP.fin.supplier_payment, fin.supplier_invoice |
| 28 | Inventory Fact | `dw.fact_inventory_movement` | Fact | One inventory transaction | DF_ERP.inv.inventory_transaction |
| 29 | Inventory Snapshot Fact | `dw.fact_inventory_daily` | Periodic Snapshot | One item x location x day (~1.47M rows) | DF_ERP.inv.inventory_transaction, inv.item_location_policy, dw.dim_date |
| 30 | Inventory Fact | `dw.fact_stock_transfer` | Fact | One plant-to-DC stock transfer | DF_ERP.inv.stock_transfer |
| 31 | Manufacturing Fact | `dw.fact_production_order` | Fact | One production order run | DF_ERP.mfg.production_order, inv.inventory_transaction, [proc].purchase_order_line |
| 32 | Manufacturing Fact | `dw.fact_production_issue` | Fact | One raw-material issue | DF_ERP.mfg.production_issue, mfg.production_order, inv.inventory_transaction |
| 33 | Finance Snapshot Fact | `dw.fact_open_item_monthly` | Periodic Snapshot | One open AP or AR invoice x month end | DF_ERP.fin.supplier_invoice*, fin.supplier_payment, fin.customer_invoice, fin.customer_receipt |
| 34 | Finance Planning Fact | `dw.fact_budget` | Fact | One department x month x budget type | DF_ERP.fin.budget |
| 35 | Finance Fact | `dw.fact_operating_expense` | Fact | One department x month x expense category | DF_ERP.fin.operating_expense |

---

## 2. ETL Control Tables (`etl.*`)

### `etl.match_tolerance`

- **Description:** Configurable quantity and price variance tolerances for three-way matching (KPI-PRO-11).
- **Group / SCD:** ETL Control (`Static`)  |  **Grain:** One tolerance rule set
- **Source Lineage:** Seeded config (0 units qty, 1% price)
- **Primary Key:** `tolerance_id`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `tolerance_id` | `INT` | NOT NULL | PK | - |
| 2 | `qty_tolerance_units` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 3 | `price_tolerance_pct` | `DECIMAL(10,4)` | NOT NULL | - | - |
| 4 | `effective_note` | `NVARCHAR(200)` | NOT NULL | - | - |
| 5 | `updated_at` | `DATETIME2(0)` | NOT NULL | - | Default `SYSDATETIME()` |

### `etl.load_run`

- **Description:** Lightweight audit log recording step name, rows loaded, and execution timestamp.
- **Group / SCD:** ETL Control (`Append`)  |  **Grain:** One script execution log
- **Source Lineage:** ETL scripts 05-07
- **Primary Key:** `run_id`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `run_id` | `INT` | NOT NULL | PK | `IDENTITY(1,1)` |
| 2 | `step_name` | `VARCHAR(100)` | NOT NULL | - | - |
| 3 | `rows_loaded` | `INT` | NOT NULL | - | - |
| 4 | `ran_at` | `DATETIME2(0)` | NOT NULL | - | Default `SYSDATETIME()` |


---

## 3. Conformed Dimension Tables (`dw.dim_*`)

### `dw.dim_date`

- **Description:** Conformed calendar covering opening stock (2009-12-31), 2010-2019 operating years, and boundary dates through 2020-12-31 (the calendar runs 2009-01-01 to 2020-12-31). Unknown key = -1.
- **Group / SCD:** Dimension (`Static`)  |  **Grain:** One calendar day (2009-01-01 to 2020-12-31)
- **Source Lineage:** Generated calendar (4,383 days + -1 row)
- **Primary Key:** `date_key`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `date_key` | `INT` | NOT NULL | PK | YYYYMMDD or -1 |
| 2 | `full_date` | `DATE` | NULL | - | - |
| 3 | `year` | `INT` | NULL | - | - |
| 4 | `quarter` | `INT` | NULL | - | - |
| 5 | `quarter_name` | `VARCHAR(10)` | NULL | - | - |
| 6 | `month` | `INT` | NULL | - | - |
| 7 | `month_name` | `VARCHAR(15)` | NULL | - | - |
| 8 | `year_month` | `CHAR(7)` | NULL | - | - |
| 9 | `day_of_month` | `INT` | NULL | - | - |
| 10 | `day_of_week` | `INT` | NULL | - | - |
| 11 | `day_name` | `VARCHAR(15)` | NULL | - | - |
| 12 | `week_of_year` | `INT` | NULL | - | - |
| 13 | `is_weekend` | `BIT` | NOT NULL | - | Default `0` |
| 14 | `is_month_end` | `BIT` | NOT NULL | - | Default `0` |

### `dw.dim_item`

- **Description:** Conformed product and raw-material dimension with effective_from/effective_to/is_current history. One version per list-price period of each sellable item (from `ref.item_price_history`, ~1,200 rows); raw materials keep one version. `list_price` is SCD2-tracked; the other attributes are overwritten on every version (Type 1). Facts reference the version whose date range contains the fact date. Unknown key = -1.
- **Group / SCD:** Dimension (`SCD2`)  |  **Grain:** One item version
- **Source Lineage:** DF_ERP.ref.item, ref.item_price_history, ref.item_category, ref.product_department
- **Primary Key:** `item_key`  |  **Unique index:** `ux_dim_item_item_id_effective_from` (`item_id`, `effective_from`)

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `item_key` | `INT` | NOT NULL | PK | `IDENTITY(1,1)` |
| 2 | `item_id` | `INT` | NOT NULL | - | - |
| 3 | `item_code` | `VARCHAR(40)` | NOT NULL | - | - |
| 4 | `item_name` | `NVARCHAR(200)` | NOT NULL | - | - |
| 5 | `category_name` | `NVARCHAR(200)` | NOT NULL | - | - |
| 6 | `product_department_name` | `NVARCHAR(200)` | NOT NULL | - | - |
| 7 | `item_type` | `VARCHAR(40)` | NOT NULL | - | - |
| 8 | `make_buy_flag` | `VARCHAR(40)` | NOT NULL | - | - |
| 9 | `unit_of_measure` | `VARCHAR(40)` | NOT NULL | - | - |
| 10 | `list_price` | `DECIMAL(18,2)` | NULL | - | - |
| 11 | `is_active` | `BIT` | NOT NULL | - | - |
| 12 | `effective_from` | `DATE` | NOT NULL | - | - |
| 13 | `effective_to` | `DATE` | NOT NULL | - | - |
| 14 | `is_current` | `BIT` | NOT NULL | - | - |

### `dw.dim_supplier`

- **Description:** Conformed supplier dimension with effective_from/effective_to/is_current history. A new version starts (on the supplier's `modified_at` date) when classification, country_code, payment_terms_days or status changes; supplier_name is overwritten. One version per supplier in the current data. Unknown key = -1.
- **Group / SCD:** Dimension (`SCD2`)  |  **Grain:** One supplier version
- **Source Lineage:** DF_ERP.[proc].supplier
- **Primary Key:** `supplier_key`  |  **Unique index:** `ux_dim_supplier_supplier_id_effective_from` (`supplier_id`, `effective_from`)

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `supplier_key` | `INT` | NOT NULL | PK | `IDENTITY(1,1)` |
| 2 | `supplier_id` | `INT` | NOT NULL | - | - |
| 3 | `supplier_code` | `VARCHAR(40)` | NOT NULL | - | - |
| 4 | `supplier_name` | `NVARCHAR(200)` | NOT NULL | - | - |
| 5 | `classification` | `VARCHAR(40)` | NOT NULL | - | - |
| 6 | `country_code` | `CHAR(2)` | NOT NULL | - | - |
| 7 | `payment_terms_days` | `INT` | NOT NULL | - | - |
| 8 | `status` | `VARCHAR(40)` | NOT NULL | - | - |
| 9 | `effective_from` | `DATE` | NOT NULL | - | - |
| 10 | `effective_to` | `DATE` | NOT NULL | - | - |
| 11 | `is_current` | `BIT` | NOT NULL | - | - |

### `dw.dim_location`

- **Description:** Canton Plant and 4 regional distribution centers. Unknown key = -1.
- **Group / SCD:** Dimension (`SCD1`)  |  **Grain:** One facility (PLANT or DC)
- **Source Lineage:** DF_ERP.ref.location, ref.state
- **Primary Key:** `location_key`
- **Unique Key(s):** `location_id`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `location_key` | `INT` | NOT NULL | PK | `IDENTITY(1,1)` |
| 2 | `location_id` | `INT` | NOT NULL | UK | - |
| 3 | `location_code` | `VARCHAR(40)` | NOT NULL | - | - |
| 4 | `location_name` | `NVARCHAR(200)` | NOT NULL | - | - |
| 5 | `location_type` | `VARCHAR(40)` | NOT NULL | - | - |
| 6 | `state_code` | `CHAR(2)` | NOT NULL | - | - |
| 7 | `region` | `VARCHAR(40)` | NOT NULL | - | - |

### `dw.dim_geography`

- **Description:** State, Census region, serving DC code, and distance miles. Unknown key = -1.
- **Group / SCD:** Dimension (`SCD1`)  |  **Grain:** One US state or DC
- **Source Lineage:** DF_ERP.ref.state, ref.service_area, ref.location
- **Primary Key:** `geography_key`
- **Unique Key(s):** `state_code`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `geography_key` | `INT` | NOT NULL | PK | `IDENTITY(1,1)` |
| 2 | `state_code` | `CHAR(2)` | NOT NULL | UK | - |
| 3 | `state_name` | `NVARCHAR(200)` | NOT NULL | - | - |
| 4 | `region` | `VARCHAR(40)` | NOT NULL | - | - |
| 5 | `serving_dc_code` | `VARCHAR(40)` | NOT NULL | - | - |
| 6 | `distance_miles` | `DECIMAL(18,2)` | NOT NULL | - | - |

### `dw.dim_customer`

- **Description:** De-identified customer attributes (segment, city, state, postal code, region). Unknown key = -1.
- **Group / SCD:** Dimension (`SCD1`)  |  **Grain:** One customer
- **Source Lineage:** DF_ERP.sales.customer, ref.state
- **Primary Key:** `customer_key`
- **Unique Key(s):** `customer_id`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `customer_key` | `INT` | NOT NULL | PK | `IDENTITY(1,1)` |
| 2 | `customer_id` | `INT` | NOT NULL | UK | - |
| 3 | `customer_code` | `VARCHAR(40)` | NOT NULL | - | - |
| 4 | `segment` | `VARCHAR(40)` | NOT NULL | - | - |
| 5 | `city` | `NVARCHAR(200)` | NOT NULL | - | - |
| 6 | `state_code` | `CHAR(2)` | NOT NULL | - | - |
| 7 | `postal_code` | `CHAR(5)` | NOT NULL | - | - |
| 8 | `region` | `VARCHAR(40)` | NOT NULL | - | - |

### `dw.dim_department`

- **Description:** 6 organizational departments for budgets and OpEx. Unknown key = -1.
- **Group / SCD:** Dimension (`SCD1`)  |  **Grain:** One internal department
- **Source Lineage:** DF_ERP.ref.department
- **Primary Key:** `department_key`
- **Unique Key(s):** `department_id`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `department_key` | `INT` | NOT NULL | PK | `IDENTITY(1,1)` |
| 2 | `department_id` | `INT` | NOT NULL | UK | - |
| 3 | `department_name` | `NVARCHAR(200)` | NOT NULL | - | - |

### `dw.dim_reason_code`

- **Description:** PRODUCTION_DELAY and RECEIPT_REJECTION codes. Unknown key = -1 ('NONE').
- **Group / SCD:** Dimension (`SCD1`)  |  **Grain:** One exception reason code
- **Source Lineage:** DF_ERP.ref.reason_code
- **Primary Key:** `reason_code_key`
- **Unique Key(s):** `reason_code`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `reason_code_key` | `INT` | NOT NULL | PK | `IDENTITY(1,1)` |
| 2 | `reason_code` | `VARCHAR(40)` | NOT NULL | UK | - |
| 3 | `description` | `NVARCHAR(200)` | NOT NULL | - | - |
| 4 | `reason_category` | `VARCHAR(40)` | NOT NULL | - | - |

### `dw.dim_ship_mode`

- **Description:** STANDARD_CLASS, SECOND_CLASS, FIRST_CLASS, SAME_DAY with promised days. Unknown key = -1.
- **Group / SCD:** Dimension (`SCD1`)  |  **Grain:** One ship mode
- **Source Lineage:** DF_ERP.ref.freight_rate
- **Primary Key:** `ship_mode_key`
- **Unique Key(s):** `ship_mode`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `ship_mode_key` | `INT` | NOT NULL | PK | `IDENTITY(1,1)` |
| 2 | `ship_mode` | `VARCHAR(40)` | NOT NULL | UK | - |
| 3 | `promised_days` | `INT` | NOT NULL | - | - |

### `dw.dim_order_profile`

- **Description:** Junk dimension consolidating order status and payment type. Unknown key = -1.
- **Group / SCD:** Dimension (`SCD1`)  |  **Grain:** One (order_status, payment_type) pair
- **Source Lineage:** DF_ERP.sales.sales_order
- **Primary Key:** `order_profile_key`
- **Unique Key(s):** `uq_dim_order_profile` (`order_status, payment_type`)

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `order_profile_key` | `INT` | NOT NULL | PK | `IDENTITY(1,1)` |
| 2 | `order_status` | `VARCHAR(40)` | NOT NULL | UK | - |
| 3 | `payment_type` | `VARCHAR(40)` | NOT NULL | UK | - |
| 4 | `is_closed_or_done` | `BIT` | NOT NULL | - | - |

### `dw.dim_purchase_profile`

- **Description:** OPEN, PARTIALLY_RECEIVED, CLOSED, CANCELED with is_open flag. Unknown key = -1.
- **Group / SCD:** Dimension (`Static`)  |  **Grain:** One PO status
- **Source Lineage:** Static values
- **Primary Key:** `purchase_profile_key`
- **Unique Key(s):** `po_status`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `purchase_profile_key` | `INT` | NOT NULL | PK | - |
| 2 | `po_status` | `VARCHAR(40)` | NOT NULL | UK | - |
| 3 | `is_open` | `BIT` | NOT NULL | - | - |

### `dw.dim_movement_type`

- **Description:** 7 stock movement types with IN/OUT direction. Unknown key = -1.
- **Group / SCD:** Dimension (`Static`)  |  **Grain:** One inventory movement type
- **Source Lineage:** Static values
- **Primary Key:** `movement_type_key`
- **Unique Key(s):** `movement_type_code`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `movement_type_key` | `INT` | NOT NULL | PK | - |
| 2 | `movement_type_code` | `VARCHAR(40)` | NOT NULL | UK | - |
| 3 | `direction` | `VARCHAR(10)` | NOT NULL | - | - |

### `dw.dim_expense_category`

- **Description:** SALARIES, RENT, UTILITIES, OTHER. Unknown key = -1.
- **Group / SCD:** Dimension (`Static`)  |  **Grain:** One expense category
- **Source Lineage:** Static values
- **Primary Key:** `expense_category_key`
- **Unique Key(s):** `expense_category`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `expense_category_key` | `INT` | NOT NULL | PK | - |
| 2 | `expense_category` | `VARCHAR(40)` | NOT NULL | UK | - |

### `dw.dim_budget_type`

- **Description:** OPERATING, PURCHASING. Unknown key = -1.
- **Group / SCD:** Dimension (`Static`)  |  **Grain:** One budget type
- **Source Lineage:** Static values
- **Primary Key:** `budget_type_key`
- **Unique Key(s):** `budget_type`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `budget_type_key` | `INT` | NOT NULL | PK | - |
| 2 | `budget_type` | `VARCHAR(40)` | NOT NULL | UK | - |

### `dw.dim_ageing_bucket`

- **Description:** Current, 1-30, 31-60, 61-90, 90+ Days with sort_order. Unknown key = -1.
- **Group / SCD:** Dimension (`Static`)  |  **Grain:** One AP/AR ageing bucket
- **Source Lineage:** Static values
- **Primary Key:** `ageing_bucket_key`
- **Unique Key(s):** `bucket_name`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `ageing_bucket_key` | `INT` | NOT NULL | PK | - |
| 2 | `bucket_name` | `VARCHAR(30)` | NOT NULL | UK | - |
| 3 | `min_days_past_due` | `INT` | NOT NULL | - | - |
| 4 | `max_days_past_due` | `INT` | NULL | - | - |
| 5 | `sort_order` | `INT` | NOT NULL | - | - |


---

## 4. Fact Tables (`dw.fact_*`)

### `dw.fact_sales_order_line`

- **Description:** Revenue (recognised at shipment), line COGS, gross profit, and cancellation/fraud flags.
- **Group / SCD:** Order-to-Cash Fact (`Fact`)  |  **Grain:** One customer order line
- **Source Lineage:** DF_ERP.sales.sales_order_line, sales.sales_order, sales.shipment, inv.inventory_transaction
- **Primary Key:** `order_line_id`
- **Foreign Key(s):** `order_date_key` -> `dw.dim_date(date_key)`; `ship_date_key` -> `dw.dim_date(date_key)`; `item_key` -> `dw.dim_item(item_key)`; `customer_key` -> `dw.dim_customer(customer_key)`; `geography_key` -> `dw.dim_geography(geography_key)`; `ship_from_location_key` -> `dw.dim_location(location_key)`; `ship_mode_key` -> `dw.dim_ship_mode(ship_mode_key)`; `order_profile_key` -> `dw.dim_order_profile(order_profile_key)`
- **Index(es):** `ix_fact_sol_ship_date` (`ship_date_key, item_key`)

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `order_line_id` | `INT` | NOT NULL | PK | - |
| 2 | `order_id` | `INT` | NOT NULL | - | - |
| 3 | `order_number` | `VARCHAR(40)` | NOT NULL | - | - |
| 4 | `order_date_key` | `INT` | NOT NULL | FK | References `dw.dim_date(date_key)` |
| 5 | `ship_date_key` | `INT` | NOT NULL | FK | References `dw.dim_date(date_key)` |
| 6 | `item_key` | `INT` | NOT NULL | FK | References `dw.dim_item(item_key)` |
| 7 | `customer_key` | `INT` | NOT NULL | FK | References `dw.dim_customer(customer_key)` |
| 8 | `geography_key` | `INT` | NOT NULL | FK | References `dw.dim_geography(geography_key)` |
| 9 | `ship_from_location_key` | `INT` | NOT NULL | FK | References `dw.dim_location(location_key)` |
| 10 | `ship_mode_key` | `INT` | NOT NULL | FK | References `dw.dim_ship_mode(ship_mode_key)` |
| 11 | `order_profile_key` | `INT` | NOT NULL | FK | References `dw.dim_order_profile(order_profile_key)` |
| 12 | `quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 13 | `unit_price` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 14 | `gross_amount` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 15 | `discount_amount` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 16 | `net_amount` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 17 | `cogs_amount` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 18 | `gross_profit` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 19 | `is_revenue_recognised` | `BIT` | NOT NULL | - | - |
| 20 | `is_canceled` | `BIT` | NOT NULL | - | - |
| 21 | `is_suspected_fraud` | `BIT` | NOT NULL | - | - |

### `dw.fact_shipment`

- **Description:** OTIF metrics, scheduled vs actual delivery days, variance, and outbound freight cost.
- **Group / SCD:** Order-to-Cash Fact (`Fact`)  |  **Grain:** One shipped customer order
- **Source Lineage:** DF_ERP.sales.shipment, sales.sales_order, sales.sales_order_line
- **Primary Key:** `shipment_id`
- **Unique Key(s):** `order_id`
- **Foreign Key(s):** `order_date_key` -> `dw.dim_date(date_key)`; `ship_date_key` -> `dw.dim_date(date_key)`; `customer_key` -> `dw.dim_customer(customer_key)`; `geography_key` -> `dw.dim_geography(geography_key)`; `ship_from_location_key` -> `dw.dim_location(location_key)`; `ship_mode_key` -> `dw.dim_ship_mode(ship_mode_key)`; `order_profile_key` -> `dw.dim_order_profile(order_profile_key)`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `shipment_id` | `INT` | NOT NULL | PK | - |
| 2 | `order_id` | `INT` | NOT NULL | UK | - |
| 3 | `order_number` | `VARCHAR(40)` | NOT NULL | - | - |
| 4 | `order_date_key` | `INT` | NOT NULL | FK | References `dw.dim_date(date_key)` |
| 5 | `ship_date_key` | `INT` | NOT NULL | FK | References `dw.dim_date(date_key)` |
| 6 | `customer_key` | `INT` | NOT NULL | FK | References `dw.dim_customer(customer_key)` |
| 7 | `geography_key` | `INT` | NOT NULL | FK | References `dw.dim_geography(geography_key)` |
| 8 | `ship_from_location_key` | `INT` | NOT NULL | FK | References `dw.dim_location(location_key)` |
| 9 | `ship_mode_key` | `INT` | NOT NULL | FK | References `dw.dim_ship_mode(ship_mode_key)` |
| 10 | `order_profile_key` | `INT` | NOT NULL | FK | References `dw.dim_order_profile(order_profile_key)` |
| 11 | `shipped_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 12 | `scheduled_ship_days` | `INT` | NOT NULL | - | - |
| 13 | `actual_ship_days` | `INT` | NOT NULL | - | - |
| 14 | `ship_days_variance` | `INT` | NOT NULL | - | - |
| 15 | `delivery_status` | `VARCHAR(40)` | NOT NULL | - | - |
| 16 | `freight_cost` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 17 | `is_fulfilled` | `BIT` | NOT NULL | - | 1 when the order is not `CANCELED` or `SUSPECTED_FRAUD` (every row here shipped). |
| 18 | `is_late` | `BIT` | NOT NULL | - | `delivery_status = 'LATE'`. |
| 19 | `is_on_time` | `BIT` | NOT NULL | - | `delivery_status = 'ON_TIME'` only. Customer OTD (KPI-SCO-02) is `is_on_time + is_advance`. |
| 20 | `is_advance` | `BIT` | NOT NULL | - | `delivery_status = 'ADVANCE'` (delivered early). |

### `dw.fact_customer_invoice`

- **Description:** Invoice amount, due date, payment terms days, and paid status.
- **Group / SCD:** Order-to-Cash Fact (`Fact`)  |  **Grain:** One customer AR invoice
- **Source Lineage:** DF_ERP.fin.customer_invoice, sales.shipment, sales.sales_order, fin.customer_receipt
- **Primary Key:** `customer_invoice_id`
- **Foreign Key(s):** `invoice_date_key` -> `dw.dim_date(date_key)`; `due_date_key` -> `dw.dim_date(date_key)`; `customer_key` -> `dw.dim_customer(customer_key)`; `geography_key` -> `dw.dim_geography(geography_key)`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `customer_invoice_id` | `INT` | NOT NULL | PK | - |
| 2 | `invoice_number` | `VARCHAR(40)` | NOT NULL | - | - |
| 3 | `shipment_id` | `INT` | NOT NULL | - | - |
| 4 | `invoice_date_key` | `INT` | NOT NULL | FK | References `dw.dim_date(date_key)` |
| 5 | `due_date_key` | `INT` | NOT NULL | FK | References `dw.dim_date(date_key)` |
| 6 | `customer_key` | `INT` | NOT NULL | FK | References `dw.dim_customer(customer_key)` |
| 7 | `geography_key` | `INT` | NOT NULL | FK | References `dw.dim_geography(geography_key)` |
| 8 | `invoice_amount` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 9 | `terms_days` | `INT` | NOT NULL | - | - |
| 10 | `is_paid` | `BIT` | NOT NULL | - | - |

### `dw.fact_customer_receipt`

- **Description:** Cash received, days to pay, days past due, and late payment indicator.
- **Group / SCD:** Order-to-Cash Fact (`Fact`)  |  **Grain:** One customer AR payment receipt
- **Source Lineage:** DF_ERP.fin.customer_receipt, fin.customer_invoice
- **Primary Key:** `customer_receipt_id`
- **Foreign Key(s):** `receipt_date_key` -> `dw.dim_date(date_key)`; `customer_key` -> `dw.dim_customer(customer_key)`; `geography_key` -> `dw.dim_geography(geography_key)`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `customer_receipt_id` | `INT` | NOT NULL | PK | - |
| 2 | `customer_invoice_id` | `INT` | NOT NULL | - | - |
| 3 | `receipt_date_key` | `INT` | NOT NULL | FK | References `dw.dim_date(date_key)` |
| 4 | `customer_key` | `INT` | NOT NULL | FK | References `dw.dim_customer(customer_key)` |
| 5 | `geography_key` | `INT` | NOT NULL | FK | References `dw.dim_geography(geography_key)` |
| 6 | `receipt_amount` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 7 | `days_to_pay` | `INT` | NOT NULL | - | - |
| 8 | `days_past_due` | `INT` | NOT NULL | - | - |
| 9 | `is_late_payment` | `BIT` | NOT NULL | - | - |

### `dw.fact_purchase_order`

- **Description:** Ordered value, expedite cost, PO date, expected date, and PO status.
- **Group / SCD:** Procure-to-Pay Fact (`Fact`)  |  **Grain:** One purchase order header
- **Source Lineage:** DF_ERP.[proc].purchase_order, [proc].purchase_order_line
- **Primary Key:** `po_key`
- **Foreign Key(s):** `po_date_key` -> `dw.dim_date(date_key)`; `expected_date_key` -> `dw.dim_date(date_key)`; `supplier_key` -> `dw.dim_supplier(supplier_key)`; `location_key` -> `dw.dim_location(location_key)`; `purchase_profile_key` -> `dw.dim_purchase_profile(purchase_profile_key)`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `po_key` | `INT` | NOT NULL | PK | = po_id |
| 2 | `po_number` | `VARCHAR(40)` | NOT NULL | - | - |
| 3 | `po_date` | `DATE` | NOT NULL | - | - |
| 4 | `po_date_key` | `INT` | NOT NULL | FK | References `dw.dim_date(date_key)` |
| 5 | `expected_date_key` | `INT` | NOT NULL | FK | References `dw.dim_date(date_key)` |
| 6 | `supplier_key` | `INT` | NOT NULL | FK | References `dw.dim_supplier(supplier_key)` |
| 7 | `location_key` | `INT` | NOT NULL | FK | References `dw.dim_location(location_key)` |
| 8 | `purchase_profile_key` | `INT` | NOT NULL | FK | References `dw.dim_purchase_profile(purchase_profile_key)` |
| 9 | `ordered_value` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 10 | `expedite_cost` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 11 | `is_expedited` | `BIT` | NOT NULL | - | - |

### `dw.fact_purchase_order_line`

- **Description:** Ordered/canceled quantities, agreed unit price (for price trends), and ordered amount.
- **Group / SCD:** Procure-to-Pay Fact (`Fact`)  |  **Grain:** One purchase order line
- **Source Lineage:** DF_ERP.[proc].purchase_order_line, [proc].purchase_order
- **Primary Key:** `po_line_id`
- **Foreign Key(s):** `po_date_key` -> `dw.dim_date(date_key)`; `supplier_key` -> `dw.dim_supplier(supplier_key)`; `item_key` -> `dw.dim_item(item_key)`; `location_key` -> `dw.dim_location(location_key)`; `purchase_profile_key` -> `dw.dim_purchase_profile(purchase_profile_key)`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `po_line_id` | `INT` | NOT NULL | PK | - |
| 2 | `po_id` | `INT` | NOT NULL | - | - |
| 3 | `po_number` | `VARCHAR(40)` | NOT NULL | - | - |
| 4 | `po_date_key` | `INT` | NOT NULL | FK | References `dw.dim_date(date_key)` |
| 5 | `supplier_key` | `INT` | NOT NULL | FK | References `dw.dim_supplier(supplier_key)` |
| 6 | `item_key` | `INT` | NOT NULL | FK | References `dw.dim_item(item_key)` |
| 7 | `location_key` | `INT` | NOT NULL | FK | References `dw.dim_location(location_key)` |
| 8 | `purchase_profile_key` | `INT` | NOT NULL | FK | References `dw.dim_purchase_profile(purchase_profile_key)` |
| 9 | `ordered_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 10 | `canceled_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 11 | `unit_price` | `DECIMAL(18,4)` | NOT NULL | - | - |
| 12 | `ordered_amount` | `DECIMAL(18,2)` | NOT NULL | - | - |

### `dw.fact_procure_to_pay`

- **Description:** Tracks ordered, accepted, invoiced, and open committed value (KPI-FIN-11).
- **Group / SCD:** Procure-to-Pay Fact (`Fact`)  |  **Grain:** One PO line lifecycle
- **Source Lineage:** DF_ERP.[proc].purchase_order_line, [proc].goods_receipt_line, fin.supplier_invoice_line
- **Primary Key:** `po_line_id`
- **Foreign Key(s):** `po_date_key` -> `dw.dim_date(date_key)`; `supplier_key` -> `dw.dim_supplier(supplier_key)`; `item_key` -> `dw.dim_item(item_key)`; `location_key` -> `dw.dim_location(location_key)`; `purchase_profile_key` -> `dw.dim_purchase_profile(purchase_profile_key)`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `po_line_id` | `INT` | NOT NULL | PK | - |
| 2 | `po_date_key` | `INT` | NOT NULL | FK | References `dw.dim_date(date_key)` |
| 3 | `supplier_key` | `INT` | NOT NULL | FK | References `dw.dim_supplier(supplier_key)` |
| 4 | `item_key` | `INT` | NOT NULL | FK | References `dw.dim_item(item_key)` |
| 5 | `location_key` | `INT` | NOT NULL | FK | References `dw.dim_location(location_key)` |
| 6 | `purchase_profile_key` | `INT` | NOT NULL | FK | References `dw.dim_purchase_profile(purchase_profile_key)` |
| 7 | `ordered_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 8 | `canceled_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 9 | `accepted_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 10 | `invoiced_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 11 | `ordered_value` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 12 | `invoiced_value` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 13 | `committed_value` | `DECIMAL(18,2)` | NOT NULL | - | - |

### `dw.fact_goods_receipt_line`

- **Description:** Received/accepted/rejected quantities, supplier lead time, days late, and OTD flag.
- **Group / SCD:** Procure-to-Pay Fact (`Fact`)  |  **Grain:** One goods receipt line
- **Source Lineage:** DF_ERP.[proc].goods_receipt_line, [proc].goods_receipt, [proc].purchase_order
- **Primary Key:** `receipt_line_id`
- **Foreign Key(s):** `receipt_date_key` -> `dw.dim_date(date_key)`; `supplier_key` -> `dw.dim_supplier(supplier_key)`; `item_key` -> `dw.dim_item(item_key)`; `location_key` -> `dw.dim_location(location_key)`; `reason_code_key` -> `dw.dim_reason_code(reason_code_key)`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `receipt_line_id` | `INT` | NOT NULL | PK | - |
| 2 | `receipt_id` | `INT` | NOT NULL | - | - |
| 3 | `po_line_id` | `INT` | NOT NULL | - | - |
| 4 | `receipt_date_key` | `INT` | NOT NULL | FK | References `dw.dim_date(date_key)` |
| 5 | `supplier_key` | `INT` | NOT NULL | FK | References `dw.dim_supplier(supplier_key)` |
| 6 | `item_key` | `INT` | NOT NULL | FK | References `dw.dim_item(item_key)` |
| 7 | `location_key` | `INT` | NOT NULL | FK | References `dw.dim_location(location_key)` |
| 8 | `reason_code_key` | `INT` | NOT NULL | FK | References `dw.dim_reason_code(reason_code_key)` |
| 9 | `received_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 10 | `accepted_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 11 | `rejected_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 12 | `lead_time_days` | `INT` | NOT NULL | - | - |
| 13 | `days_late_vs_expected` | `INT` | NOT NULL | - | - |
| 14 | `is_on_time` | `BIT` | NOT NULL | - | - |

### `dw.fact_supplier_invoice_line`

- **Description:** Billed spend, PO unit price, accepted qty total, price/qty variances, duplicate flag, and three-way match status.
- **Group / SCD:** Procure-to-Pay Fact (`Fact`)  |  **Grain:** One supplier invoice line
- **Source Lineage:** DF_ERP.fin.supplier_invoice_line, fin.supplier_invoice, [proc].purchase_order_line, [proc].goods_receipt_line, etl.match_tolerance
- **Primary Key:** `supplier_invoice_line_id`
- **Foreign Key(s):** `invoice_date_key` -> `dw.dim_date(date_key)`; `supplier_key` -> `dw.dim_supplier(supplier_key)`; `item_key` -> `dw.dim_item(item_key)`; `location_key` -> `dw.dim_location(location_key)`
- **Index(es):** `ix_fact_sil_inv_date` (`invoice_date_key, supplier_key, match_status`)

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `supplier_invoice_line_id` | `INT` | NOT NULL | PK | - |
| 2 | `supplier_invoice_id` | `INT` | NOT NULL | - | - |
| 3 | `supplier_invoice_number` | `VARCHAR(40)` | NOT NULL | - | - |
| 4 | `po_line_id` | `INT` | NOT NULL | - | - |
| 5 | `invoice_date_key` | `INT` | NOT NULL | FK | References `dw.dim_date(date_key)` |
| 6 | `supplier_key` | `INT` | NOT NULL | FK | References `dw.dim_supplier(supplier_key)` |
| 7 | `item_key` | `INT` | NOT NULL | FK | References `dw.dim_item(item_key)` |
| 8 | `location_key` | `INT` | NOT NULL | FK | References `dw.dim_location(location_key)` |
| 9 | `invoiced_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 10 | `invoiced_unit_price` | `DECIMAL(18,4)` | NOT NULL | - | - |
| 11 | `line_amount` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 12 | `po_unit_price` | `DECIMAL(18,4)` | NOT NULL | - | - |
| 13 | `accepted_qty_total` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 14 | `price_variance_amount` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 15 | `quantity_variance_amount` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 16 | `is_duplicate_invoice` | `BIT` | NOT NULL | - | - |
| 17 | `match_status` | `VARCHAR(30)` | NOT NULL | - | - |

### `dw.fact_supplier_payment`

- **Description:** Cash paid to suppliers, days to pay, days past due, and late payment flag.
- **Group / SCD:** Procure-to-Pay Fact (`Fact`)  |  **Grain:** One supplier AP payment
- **Source Lineage:** DF_ERP.fin.supplier_payment, fin.supplier_invoice
- **Primary Key:** `supplier_payment_id`
- **Foreign Key(s):** `payment_date_key` -> `dw.dim_date(date_key)`; `supplier_key` -> `dw.dim_supplier(supplier_key)`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `supplier_payment_id` | `INT` | NOT NULL | PK | - |
| 2 | `supplier_invoice_id` | `INT` | NOT NULL | - | - |
| 3 | `payment_date_key` | `INT` | NOT NULL | FK | References `dw.dim_date(date_key)` |
| 4 | `supplier_key` | `INT` | NOT NULL | FK | References `dw.dim_supplier(supplier_key)` |
| 5 | `payment_amount` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 6 | `days_to_pay` | `INT` | NOT NULL | - | - |
| 7 | `days_past_due` | `INT` | NOT NULL | - | - |
| 8 | `is_late_payment` | `BIT` | NOT NULL | - | - |

### `dw.fact_inventory_movement`

- **Description:** Atomic stock movements carrying unit cost, value, and moving weighted average cost after.
- **Group / SCD:** Inventory Fact (`Fact`)  |  **Grain:** One inventory transaction
- **Source Lineage:** DF_ERP.inv.inventory_transaction
- **Primary Key:** `transaction_id`
- **Foreign Key(s):** `movement_date_key` -> `dw.dim_date(date_key)`; `item_key` -> `dw.dim_item(item_key)`; `location_key` -> `dw.dim_location(location_key)`; `movement_type_key` -> `dw.dim_movement_type(movement_type_key)`
- **Index(es):** `ix_fact_inv_mov_date` (`movement_date_key, movement_type_code`)

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `transaction_id` | `INT` | NOT NULL | PK | - |
| 2 | `movement_date_key` | `INT` | NOT NULL | FK | References `dw.dim_date(date_key)` |
| 3 | `item_key` | `INT` | NOT NULL | FK | References `dw.dim_item(item_key)` |
| 4 | `location_key` | `INT` | NOT NULL | FK | References `dw.dim_location(location_key)` |
| 5 | `movement_type_key` | `INT` | NOT NULL | FK | References `dw.dim_movement_type(movement_type_key)` |
| 6 | `movement_type_code` | `VARCHAR(40)` | NOT NULL | - | - |
| 7 | `quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 8 | `unit_cost` | `DECIMAL(18,4)` | NOT NULL | - | - |
| 9 | `movement_value` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 10 | `average_cost_after` | `DECIMAL(18,4)` | NOT NULL | - | - |

### `dw.fact_inventory_daily`

- **Description:** Semi-additive closing quantity/value, reorder point, days since last movement, stockout and below-ROP flags.
- **Group / SCD:** Inventory Snapshot Fact (`Periodic Snapshot`)  |  **Grain:** One item x location x day (~1.47M rows)
- **Source Lineage:** DF_ERP.inv.inventory_transaction, inv.item_location_policy, dw.dim_date
- **Primary Key:** `pk_fact_inventory_daily` (`date_key, item_key, location_key`)
- **Foreign Key(s):** `date_key` -> `dw.dim_date(date_key)`; `item_key` -> `dw.dim_item(item_key)`; `location_key` -> `dw.dim_location(location_key)`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `date_key` | `INT` | NOT NULL | PK, FK | References `dw.dim_date(date_key)` |
| 2 | `item_key` | `INT` | NOT NULL | PK, FK | References `dw.dim_item(item_key)` |
| 3 | `location_key` | `INT` | NOT NULL | PK, FK | References `dw.dim_location(location_key)` |
| 4 | `closing_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 5 | `closing_value` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 6 | `reorder_point` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 7 | `days_since_last_movement` | `INT` | NOT NULL | - | - |
| 8 | `is_stockout` | `BIT` | NOT NULL | - | - |
| 9 | `is_below_reorder_point` | `BIT` | NOT NULL | - | - |

### `dw.fact_stock_transfer`

- **Description:** Transfer quantity, transit days, expedite flag, and expedite cost (role-playing from/to locations).
- **Group / SCD:** Inventory Fact (`Fact`)  |  **Grain:** One plant-to-DC stock transfer
- **Source Lineage:** DF_ERP.inv.stock_transfer
- **Primary Key:** `transfer_id`
- **Foreign Key(s):** `ship_date_key` -> `dw.dim_date(date_key)`; `receipt_date_key` -> `dw.dim_date(date_key)`; `item_key` -> `dw.dim_item(item_key)`; `from_location_key` -> `dw.dim_location(location_key)`; `to_location_key` -> `dw.dim_location(location_key)`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `transfer_id` | `INT` | NOT NULL | PK | - |
| 2 | `transfer_number` | `VARCHAR(40)` | NOT NULL | - | - |
| 3 | `ship_date_key` | `INT` | NOT NULL | FK | References `dw.dim_date(date_key)` |
| 4 | `receipt_date_key` | `INT` | NOT NULL | FK | References `dw.dim_date(date_key)` |
| 5 | `item_key` | `INT` | NOT NULL | FK | References `dw.dim_item(item_key)` |
| 6 | `from_location_key` | `INT` | NOT NULL | FK | References `dw.dim_location(location_key)` |
| 7 | `to_location_key` | `INT` | NOT NULL | FK | References `dw.dim_location(location_key)` |
| 8 | `quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 9 | `transit_days` | `INT` | NULL | - | - |
| 10 | `expedite_cost` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 11 | `is_expedited` | `BIT` | NOT NULL | - | - |

### `dw.fact_production_order`

- **Description:** Planned/good/scrap quantity, scrap value, delay days, delay reason, and linked late supplier/PO line.
- **Group / SCD:** Manufacturing Fact (`Fact`)  |  **Grain:** One production order run
- **Source Lineage:** DF_ERP.mfg.production_order, inv.inventory_transaction, [proc].purchase_order_line
- **Primary Key:** `production_order_id`
- **Foreign Key(s):** `planned_start_date_key` -> `dw.dim_date(date_key)`; `completion_date_key` -> `dw.dim_date(date_key)`; `item_key` -> `dw.dim_item(item_key)`; `location_key` -> `dw.dim_location(location_key)`; `reason_code_key` -> `dw.dim_reason_code(reason_code_key)`; `delay_supplier_key` -> `dw.dim_supplier(supplier_key)`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `production_order_id` | `INT` | NOT NULL | PK | - |
| 2 | `production_order_number` | `VARCHAR(40)` | NOT NULL | - | - |
| 3 | `planned_start_date_key` | `INT` | NOT NULL | FK | References `dw.dim_date(date_key)` |
| 4 | `completion_date_key` | `INT` | NOT NULL | FK | References `dw.dim_date(date_key)` |
| 5 | `item_key` | `INT` | NOT NULL | FK | References `dw.dim_item(item_key)` |
| 6 | `location_key` | `INT` | NOT NULL | FK | References `dw.dim_location(location_key)` |
| 7 | `reason_code_key` | `INT` | NOT NULL | FK | References `dw.dim_reason_code(reason_code_key)` |
| 8 | `delay_supplier_key` | `INT` | NOT NULL | FK | References `dw.dim_supplier(supplier_key)` |
| 9 | `delayed_by_po_line_id` | `INT` | NULL | - | - |
| 10 | `status` | `VARCHAR(40)` | NOT NULL | - | - |
| 11 | `delay_reason_code` | `VARCHAR(40)` | NULL | - | - |
| 12 | `planned_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 13 | `good_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 14 | `scrap_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 15 | `scrap_value` | `DECIMAL(18,2)` | NOT NULL | - | - |
| 16 | `delay_days` | `INT` | NOT NULL | - | - |

### `dw.fact_production_issue`

- **Description:** Issued quantity and value linking finished product to consumed raw-material component.
- **Group / SCD:** Manufacturing Fact (`Fact`)  |  **Grain:** One raw-material issue
- **Source Lineage:** DF_ERP.mfg.production_issue, mfg.production_order, inv.inventory_transaction
- **Primary Key:** `production_issue_id`
- **Foreign Key(s):** `issue_date_key` -> `dw.dim_date(date_key)`; `product_item_key` -> `dw.dim_item(item_key)`; `component_item_key` -> `dw.dim_item(item_key)`; `location_key` -> `dw.dim_location(location_key)`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `production_issue_id` | `INT` | NOT NULL | PK | - |
| 2 | `production_order_id` | `INT` | NOT NULL | - | - |
| 3 | `issue_date_key` | `INT` | NOT NULL | FK | References `dw.dim_date(date_key)` |
| 4 | `product_item_key` | `INT` | NOT NULL | FK | References `dw.dim_item(item_key)` |
| 5 | `component_item_key` | `INT` | NOT NULL | FK | References `dw.dim_item(item_key)` |
| 6 | `location_key` | `INT` | NOT NULL | FK | References `dw.dim_location(location_key)` |
| 7 | `issued_quantity` | `DECIMAL(18,3)` | NOT NULL | - | - |
| 8 | `issue_value` | `DECIMAL(18,2)` | NOT NULL | - | - |

### `dw.fact_open_item_monthly`

- **Description:** Semi-additive open balance placed into ageing buckets by days past due.
- **Group / SCD:** Finance Snapshot Fact (`Periodic Snapshot`)  |  **Grain:** One open AP or AR invoice x month end
- **Source Lineage:** DF_ERP.fin.supplier_invoice*, fin.supplier_payment, fin.customer_invoice, fin.customer_receipt
- **Primary Key:** `pk_fact_open_item_monthly` (`month_end_date_key, item_class, invoice_id`)
- **Foreign Key(s):** `month_end_date_key` -> `dw.dim_date(date_key)`; `supplier_key` -> `dw.dim_supplier(supplier_key)`; `customer_key` -> `dw.dim_customer(customer_key)`; `geography_key` -> `dw.dim_geography(geography_key)`; `ageing_bucket_key` -> `dw.dim_ageing_bucket(ageing_bucket_key)`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `month_end_date_key` | `INT` | NOT NULL | PK, FK | References `dw.dim_date(date_key)` |
| 2 | `item_class` | `CHAR(2)` | NOT NULL | PK | 'AP' or 'AR' |
| 3 | `invoice_id` | `INT` | NOT NULL | PK | - |
| 4 | `supplier_key` | `INT` | NOT NULL | FK | References `dw.dim_supplier(supplier_key)` |
| 5 | `customer_key` | `INT` | NOT NULL | FK | References `dw.dim_customer(customer_key)` |
| 6 | `geography_key` | `INT` | NOT NULL | FK | References `dw.dim_geography(geography_key)` |
| 7 | `ageing_bucket_key` | `INT` | NOT NULL | FK | References `dw.dim_ageing_bucket(ageing_bucket_key)` |
| 8 | `days_past_due` | `INT` | NOT NULL | - | - |
| 9 | `open_amount` | `DECIMAL(18,2)` | NOT NULL | - | - |

### `dw.fact_budget`

- **Description:** Monthly OPERATING and PURCHASING budget allocations.
- **Group / SCD:** Finance Planning Fact (`Fact`)  |  **Grain:** One department x month x budget type
- **Source Lineage:** DF_ERP.fin.budget
- **Primary Key:** `budget_id`
- **Foreign Key(s):** `budget_date_key` -> `dw.dim_date(date_key)`; `department_key` -> `dw.dim_department(department_key)`; `budget_type_key` -> `dw.dim_budget_type(budget_type_key)`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `budget_id` | `INT` | NOT NULL | PK | - |
| 2 | `budget_date_key` | `INT` | NOT NULL | FK | References `dw.dim_date(date_key)` |
| 3 | `department_key` | `INT` | NOT NULL | FK | References `dw.dim_department(department_key)` |
| 4 | `budget_type_key` | `INT` | NOT NULL | FK | References `dw.dim_budget_type(budget_type_key)` |
| 5 | `budget_type` | `VARCHAR(40)` | NOT NULL | - | - |
| 6 | `budget_amount` | `DECIMAL(18,2)` | NOT NULL | - | - |

### `dw.fact_operating_expense`

- **Description:** Monthly operating expenses by category (incurred and paid same day).
- **Group / SCD:** Finance Fact (`Fact`)  |  **Grain:** One department x month x expense category
- **Source Lineage:** DF_ERP.fin.operating_expense
- **Primary Key:** `expense_id`
- **Foreign Key(s):** `expense_date_key` -> `dw.dim_date(date_key)`; `department_key` -> `dw.dim_department(department_key)`; `expense_category_key` -> `dw.dim_expense_category(expense_category_key)`

| # | Column | Data Type | Nullable | Keys | Default / Constraints / Notes |
|---|---|---|---|---|---|
| 1 | `expense_id` | `INT` | NOT NULL | PK | - |
| 2 | `expense_date_key` | `INT` | NOT NULL | FK | References `dw.dim_date(date_key)` |
| 3 | `department_key` | `INT` | NOT NULL | FK | References `dw.dim_department(department_key)` |
| 4 | `expense_category_key` | `INT` | NOT NULL | FK | References `dw.dim_expense_category(expense_category_key)` |
| 5 | `expense_category` | `VARCHAR(40)` | NOT NULL | - | - |
| 6 | `expense_amount` | `DECIMAL(18,2)` | NOT NULL | - | - |

---

## 5. Consolidated Foreign Key Reference (All DW FKs)

| # | Fact Table | FK Column | Parent Dimension | Parent Key |
|---|---|---|---|---|
| 1 | `dw.fact_sales_order_line` | `order_date_key` | `dw.dim_date` | `date_key` |
| 2 | `dw.fact_sales_order_line` | `ship_date_key` | `dw.dim_date` | `date_key` |
| 3 | `dw.fact_sales_order_line` | `item_key` | `dw.dim_item` | `item_key` |
| 4 | `dw.fact_sales_order_line` | `customer_key` | `dw.dim_customer` | `customer_key` |
| 5 | `dw.fact_sales_order_line` | `geography_key` | `dw.dim_geography` | `geography_key` |
| 6 | `dw.fact_sales_order_line` | `ship_from_location_key` | `dw.dim_location` | `location_key` |
| 7 | `dw.fact_sales_order_line` | `ship_mode_key` | `dw.dim_ship_mode` | `ship_mode_key` |
| 8 | `dw.fact_sales_order_line` | `order_profile_key` | `dw.dim_order_profile` | `order_profile_key` |
| 9 | `dw.fact_shipment` | `order_date_key` | `dw.dim_date` | `date_key` |
| 10 | `dw.fact_shipment` | `ship_date_key` | `dw.dim_date` | `date_key` |
| 11 | `dw.fact_shipment` | `customer_key` | `dw.dim_customer` | `customer_key` |
| 12 | `dw.fact_shipment` | `geography_key` | `dw.dim_geography` | `geography_key` |
| 13 | `dw.fact_shipment` | `ship_from_location_key` | `dw.dim_location` | `location_key` |
| 14 | `dw.fact_shipment` | `ship_mode_key` | `dw.dim_ship_mode` | `ship_mode_key` |
| 15 | `dw.fact_shipment` | `order_profile_key` | `dw.dim_order_profile` | `order_profile_key` |
| 16 | `dw.fact_customer_invoice` | `invoice_date_key` | `dw.dim_date` | `date_key` |
| 17 | `dw.fact_customer_invoice` | `due_date_key` | `dw.dim_date` | `date_key` |
| 18 | `dw.fact_customer_invoice` | `customer_key` | `dw.dim_customer` | `customer_key` |
| 19 | `dw.fact_customer_invoice` | `geography_key` | `dw.dim_geography` | `geography_key` |
| 20 | `dw.fact_customer_receipt` | `receipt_date_key` | `dw.dim_date` | `date_key` |
| 21 | `dw.fact_customer_receipt` | `customer_key` | `dw.dim_customer` | `customer_key` |
| 22 | `dw.fact_customer_receipt` | `geography_key` | `dw.dim_geography` | `geography_key` |
| 23 | `dw.fact_purchase_order` | `po_date_key` | `dw.dim_date` | `date_key` |
| 24 | `dw.fact_purchase_order` | `expected_date_key` | `dw.dim_date` | `date_key` |
| 25 | `dw.fact_purchase_order` | `supplier_key` | `dw.dim_supplier` | `supplier_key` |
| 26 | `dw.fact_purchase_order` | `location_key` | `dw.dim_location` | `location_key` |
| 27 | `dw.fact_purchase_order` | `purchase_profile_key` | `dw.dim_purchase_profile` | `purchase_profile_key` |
| 28 | `dw.fact_purchase_order_line` | `po_date_key` | `dw.dim_date` | `date_key` |
| 29 | `dw.fact_purchase_order_line` | `supplier_key` | `dw.dim_supplier` | `supplier_key` |
| 30 | `dw.fact_purchase_order_line` | `item_key` | `dw.dim_item` | `item_key` |
| 31 | `dw.fact_purchase_order_line` | `location_key` | `dw.dim_location` | `location_key` |
| 32 | `dw.fact_purchase_order_line` | `purchase_profile_key` | `dw.dim_purchase_profile` | `purchase_profile_key` |
| 33 | `dw.fact_procure_to_pay` | `po_date_key` | `dw.dim_date` | `date_key` |
| 34 | `dw.fact_procure_to_pay` | `supplier_key` | `dw.dim_supplier` | `supplier_key` |
| 35 | `dw.fact_procure_to_pay` | `item_key` | `dw.dim_item` | `item_key` |
| 36 | `dw.fact_procure_to_pay` | `location_key` | `dw.dim_location` | `location_key` |
| 37 | `dw.fact_procure_to_pay` | `purchase_profile_key` | `dw.dim_purchase_profile` | `purchase_profile_key` |
| 38 | `dw.fact_goods_receipt_line` | `receipt_date_key` | `dw.dim_date` | `date_key` |
| 39 | `dw.fact_goods_receipt_line` | `supplier_key` | `dw.dim_supplier` | `supplier_key` |
| 40 | `dw.fact_goods_receipt_line` | `item_key` | `dw.dim_item` | `item_key` |
| 41 | `dw.fact_goods_receipt_line` | `location_key` | `dw.dim_location` | `location_key` |
| 42 | `dw.fact_goods_receipt_line` | `reason_code_key` | `dw.dim_reason_code` | `reason_code_key` |
| 43 | `dw.fact_supplier_invoice_line` | `invoice_date_key` | `dw.dim_date` | `date_key` |
| 44 | `dw.fact_supplier_invoice_line` | `supplier_key` | `dw.dim_supplier` | `supplier_key` |
| 45 | `dw.fact_supplier_invoice_line` | `item_key` | `dw.dim_item` | `item_key` |
| 46 | `dw.fact_supplier_invoice_line` | `location_key` | `dw.dim_location` | `location_key` |
| 47 | `dw.fact_supplier_payment` | `payment_date_key` | `dw.dim_date` | `date_key` |
| 48 | `dw.fact_supplier_payment` | `supplier_key` | `dw.dim_supplier` | `supplier_key` |
| 49 | `dw.fact_inventory_movement` | `movement_date_key` | `dw.dim_date` | `date_key` |
| 50 | `dw.fact_inventory_movement` | `item_key` | `dw.dim_item` | `item_key` |
| 51 | `dw.fact_inventory_movement` | `location_key` | `dw.dim_location` | `location_key` |
| 52 | `dw.fact_inventory_movement` | `movement_type_key` | `dw.dim_movement_type` | `movement_type_key` |
| 53 | `dw.fact_inventory_daily` | `date_key` | `dw.dim_date` | `date_key` |
| 54 | `dw.fact_inventory_daily` | `item_key` | `dw.dim_item` | `item_key` |
| 55 | `dw.fact_inventory_daily` | `location_key` | `dw.dim_location` | `location_key` |
| 56 | `dw.fact_stock_transfer` | `ship_date_key` | `dw.dim_date` | `date_key` |
| 57 | `dw.fact_stock_transfer` | `receipt_date_key` | `dw.dim_date` | `date_key` |
| 58 | `dw.fact_stock_transfer` | `item_key` | `dw.dim_item` | `item_key` |
| 59 | `dw.fact_stock_transfer` | `from_location_key` | `dw.dim_location` | `location_key` |
| 60 | `dw.fact_stock_transfer` | `to_location_key` | `dw.dim_location` | `location_key` |
| 61 | `dw.fact_production_order` | `planned_start_date_key` | `dw.dim_date` | `date_key` |
| 62 | `dw.fact_production_order` | `completion_date_key` | `dw.dim_date` | `date_key` |
| 63 | `dw.fact_production_order` | `item_key` | `dw.dim_item` | `item_key` |
| 64 | `dw.fact_production_order` | `location_key` | `dw.dim_location` | `location_key` |
| 65 | `dw.fact_production_order` | `reason_code_key` | `dw.dim_reason_code` | `reason_code_key` |
| 66 | `dw.fact_production_order` | `delay_supplier_key` | `dw.dim_supplier` | `supplier_key` |
| 67 | `dw.fact_production_issue` | `issue_date_key` | `dw.dim_date` | `date_key` |
| 68 | `dw.fact_production_issue` | `product_item_key` | `dw.dim_item` | `item_key` |
| 69 | `dw.fact_production_issue` | `component_item_key` | `dw.dim_item` | `item_key` |
| 70 | `dw.fact_production_issue` | `location_key` | `dw.dim_location` | `location_key` |
| 71 | `dw.fact_open_item_monthly` | `month_end_date_key` | `dw.dim_date` | `date_key` |
| 72 | `dw.fact_open_item_monthly` | `supplier_key` | `dw.dim_supplier` | `supplier_key` |
| 73 | `dw.fact_open_item_monthly` | `customer_key` | `dw.dim_customer` | `customer_key` |
| 74 | `dw.fact_open_item_monthly` | `geography_key` | `dw.dim_geography` | `geography_key` |
| 75 | `dw.fact_open_item_monthly` | `ageing_bucket_key` | `dw.dim_ageing_bucket` | `ageing_bucket_key` |
| 76 | `dw.fact_budget` | `budget_date_key` | `dw.dim_date` | `date_key` |
| 77 | `dw.fact_budget` | `department_key` | `dw.dim_department` | `department_key` |
| 78 | `dw.fact_budget` | `budget_type_key` | `dw.dim_budget_type` | `budget_type_key` |
| 79 | `dw.fact_operating_expense` | `expense_date_key` | `dw.dim_date` | `date_key` |
| 80 | `dw.fact_operating_expense` | `department_key` | `dw.dim_department` | `department_key` |
| 81 | `dw.fact_operating_expense` | `expense_category_key` | `dw.dim_expense_category` | `expense_category_key` |

## 6. Consolidated Fact Indexes

| # | Index Name | Table | Columns |
|---|---|---|---|
| 1 | `ix_fact_sol_ship_date` | `dw.fact_sales_order_line` | `ship_date_key, item_key` |
| 2 | `ix_fact_inv_mov_date` | `dw.fact_inventory_movement` | `movement_date_key, movement_type_code` |
| 3 | `ix_fact_sil_inv_date` | `dw.fact_supplier_invoice_line` | `invoice_date_key, supplier_key, match_status` |

## 7. Reporting Layer Views (`rpt.*`)

### 7.1 Original Flat Reporting Views (`sql/dw/08_create_rpt_views.sql`)

| # | View Name | Purpose |
|---|---|---|
| 1 | `rpt.vw_sales_performance` | Pre-joined flat reporting view |
| 2 | `rpt.vw_shipments_and_otif` | Pre-joined flat reporting view |
| 3 | `rpt.vw_procurement_p2p` | Pre-joined flat reporting view |
| 4 | `rpt.vw_three_way_match` | Pre-joined flat reporting view |
| 5 | `rpt.vw_inventory_daily` | Pre-joined flat reporting view |
| 6 | `rpt.vw_manufacturing` | Pre-joined flat reporting view |
| 7 | `rpt.vw_finance_ar_ap_cash` | Pre-joined flat reporting view |
| 8 | `rpt.vw_budget_vs_actual` | Pre-joined flat reporting view |

### 7.2 Power BI Star-Schema & Reference Views (`sql/dw/10_create_pbi_star_views.sql`)

| # | View Name | Layer |
|---|---|---|
| 1 | `rpt.vw_dim_date` | Dimension |
| 2 | `rpt.vw_dim_item` | Dimension |
| 3 | `rpt.vw_dim_component` | Dimension (`RAW_MATERIAL` role-playing) |
| 4 | `rpt.vw_dim_supplier` | Dimension |
| 5 | `rpt.vw_dim_location` | Dimension |
| 6 | `rpt.vw_dim_geography` | Dimension |
| 7 | `rpt.vw_dim_customer` | Dimension |
| 8 | `rpt.vw_dim_department` | Dimension |
| 9 | `rpt.vw_dim_reason_code` | Dimension |
| 10 | `rpt.vw_dim_ship_mode` | Dimension |
| 11 | `rpt.vw_dim_order_profile` | Dimension |
| 12 | `rpt.vw_dim_purchase_profile` | Dimension |
| 13 | `rpt.vw_dim_movement_type` | Dimension |
| 14 | `rpt.vw_dim_expense_category` | Dimension |
| 15 | `rpt.vw_dim_budget_type` | Dimension |
| 16 | `rpt.vw_dim_ageing_bucket` | Dimension |
| 17 | `rpt.vw_bom_standard` | Reference (BOM) |
| 18 | `rpt.vw_fact_sales_order_line` | Fact |
| 19 | `rpt.vw_fact_shipment` | Fact |
| 20 | `rpt.vw_fact_customer_invoice` | Fact |
| 21 | `rpt.vw_fact_customer_receipt` | Fact |
| 22 | `rpt.vw_fact_purchase_order` | Fact |
| 23 | `rpt.vw_fact_purchase_order_line` | Fact |
| 24 | `rpt.vw_fact_procure_to_pay` | Fact |
| 25 | `rpt.vw_fact_goods_receipt_line` | Fact |
| 26 | `rpt.vw_fact_supplier_invoice_line` | Fact |
| 27 | `rpt.vw_fact_supplier_payment` | Fact |
| 28 | `rpt.vw_fact_inventory_movement` | Fact |
| 29 | `rpt.vw_fact_inventory_daily` | Fact |
| 30 | `rpt.vw_fact_stock_transfer` | Fact |
| 31 | `rpt.vw_fact_production_order` | Fact |
| 32 | `rpt.vw_fact_production_issue` | Fact |
| 33 | `rpt.vw_fact_open_item_monthly` | Fact |
| 34 | `rpt.vw_fact_budget` | Fact |
| 35 | `rpt.vw_fact_operating_expense` | Fact |

Note: `rpt.vw_dim_date` filters `WHERE date_key <> -1` and adds `is_operating_period`. `rpt.vw_fact_shipment` adds `variance_band` / `variance_band_sort`. `rpt.vw_fact_inventory_daily` adds `movement_age_band` / `movement_age_sort`.

