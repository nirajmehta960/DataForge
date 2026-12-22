# DataForge: Dimensional Model (`DF_DW`)

| Version | Status | Date | Related documents |
|---|---|---|---|
| 0.3 | Aligned to `kpi_dictionary.csv` (all 51 KPIs), implemented in `sql/dw/01`–`10`, and checked against the live `DF_DW` schema | 2026-12-21 | a. [erp_data_model.md](../data-model/erp_data_model.md) version 0.2<br>b. [kpi_dictionary.csv](../requirements/kpi_dictionary.csv)<br>c. [business_requirements.md](../requirements/business_requirements.md) version 2.1<br>d. [PHASE_3_DIMENSIONAL_MODEL.md](../../PHASE_3_DIMENSIONAL_MODEL.md) |

**Purpose:** define the star-schema data warehouse `DF_DW` built from `DF_ERP` on SQL Server 2022 (loaded via SSMS / T-SQL), consumed by Power BI Desktop through `rpt.*` views, and portable directly to Snowflake in Phase 4.

## 1. Define the schemas in `DF_DW`

| # | Schema | Purpose |
|---|---|---|
| a | `etl` | Two control tables: `etl.match_tolerance` (three-way-match tolerances) and `etl.load_run` (row count per load step) |
| b | `dw` | 15 conformed dimensions (`dim_*`) and 18 fact tables (`fact_*`) |
| c | `rpt` | 43 Power BI–facing SQL views: 8 flat views and 35 star views |

`sql/dw/01` creates only these three schemas. The load scripts read `DF_ERP` directly. There are no `stg` or `dq` schemas: staging and data-quality quarantine are deferred to the Phase 4 cloud pipeline.

## 2. Apply dimensional modeling rules

a. **Unknown member key `-1`.** Every dimension contains one unknown row with surrogate key `-1` so unmatched or quarantined references never drop fact rows.

b. **Slowly changing dimensions (SCD).** `dim_item` and `dim_supplier` use **SCD Type 2** (`effective_from`, `effective_to`, `is_current`) `dim_item` gets one version per list-price period from `DF_ERP.ref.item_price_history` (about 1,200 versions; `list_price` is the tracked attribute, all other item attributes are Type 1). `dim_supplier` versions are created on change: when classification, country, payment terms or status differ from the current version, that version is closed the day before the supplier's `modified_at` date (one version per supplier in the current data). Facts take the version whose `effective_from`..`effective_to` range contains the fact date (`sql/dw/04`–`07`); `sql/dw/09` checks for gaps, overlaps and out-of-range facts. All other dimensions use **SCD Type 1** (overwrite).

c. **Calendar.** Fiscal year equals calendar year. `dim_date` spans `2009-01-01` to `2020-12-31` (covering opening stock `2009-12-31` and trailing late-arriving rows `2020-01`).

d. **Additive facts and derived KPIs.** Facts store numeric base measures at atomic grain. Ratios (gross margin %, on-time %, yield %, turnover) are computed inside DAX measures or `rpt.*` views—never summed from pre-calculated percentages.

e. **Snowflake portability.** Every table uses standard SQL types (`INT`, `DECIMAL`, `DATE`, `VARCHAR`, `BOOLEAN`/`BIT`) with no SQL Server–only logic inside reporting views.

## 3. Visualize the star-schema landscape

```mermaid
flowchart LR
    ERP["DF_ERP (33 normalized tables)"] --> DW_D["dw.dim_* (15 conformed dims, -1 unknown)"]
    ERP --> F_O2C
    ERP --> F_P2P
    ERP --> F_INV
    ERP --> F_FIN
    TOL["etl.match_tolerance"] --> F_P2P
    DW_D --> F_O2C["Order-to-cash facts (4)"]
    DW_D --> F_P2P["Procure-to-pay facts (6)"]
    DW_D --> F_INV["Inventory & mfg facts (5)"]
    DW_D --> F_FIN["Finance facts (3)"]
    F_O2C --> RPT["rpt.* views (8 flat + 35 star)"]
    F_P2P --> RPT
    F_INV --> RPT
    F_FIN --> RPT
    DW_D --> RPT
    RPT --> PBI["Power BI Desktop"]
```

## 4. Define the conformed dimensions (`dw.dim_*`)

| # | Dimension | Surrogate key | Business key | Source table(s) | SCD | Key attributes |
|---|---|---|---|---|---|---|
| a | `dim_date` | `date_key` (`YYYYMMDD` int) | `full_date` | Generated calendar | Static | year, quarter, month, month_name, week_of_year, day_of_week, is_weekend |
| b | `dim_item` | `item_key` | `item_code` | `ref.item`, `ref.item_price_history`, `ref.item_category`, `ref.product_department` | **SCD2** | item_name, category_name, product_department_name, item_type, make_buy_flag, unit_of_measure, list_price, is_active, effective_from, effective_to, is_current |
| c | `dim_supplier` | `supplier_key` | `supplier_code` | `proc.supplier` | **SCD2** | supplier_name, classification, country_code, payment_terms_days, status, effective_from, effective_to, is_current |
| d | `dim_location` | `location_key` | `location_code` | `ref.location`, `ref.state` | SCD1 | location_name, location_type (`PLANT`/`DC`), state_code, region |
| e | `dim_geography` | `geography_key` | `state_code` | `ref.state`, `ref.service_area`, `ref.location` | SCD1 | state_name, region, serving_dc_code, distance_miles |
| f | `dim_customer` | `customer_key` | `customer_code` | `sales.customer`, `ref.state` | SCD1 | segment (`CONSUMER`/`BUSINESS`/`INSTITUTION`), city, state_code, postal_code, region |
| g | `dim_department` | `department_key` | `department_name` | `ref.department` | SCD1 | department_name (6 rows) |
| h | `dim_reason_code` | `reason_code_key` | `reason_code` | `ref.reason_code` | SCD1 | description, reason_category (`PRODUCTION_DELAY`/`RECEIPT_REJECTION`) |
| i | `dim_ship_mode` | `ship_mode_key` | `ship_mode` | `ref.freight_rate` | SCD1 | ship_mode, promised_days |
| j | `dim_order_profile` | `order_profile_key` | `(order_status, payment_type)` | `sales.sales_order` | SCD1 | order_status, payment_type, is_closed_or_done |
| k | `dim_purchase_profile` | `purchase_profile_key` | `po_status` | Static | Static | `OPEN`, `PARTIALLY_RECEIVED`, `CLOSED`, `CANCELED`, `is_open` |
| l | `dim_movement_type` | `movement_type_key` | `movement_type_code` | Static | Static | 7 movement codes, `direction` (`IN`/`OUT`) |
| m | `dim_expense_category` | `expense_category_key` | `expense_category` | Static | Static | `SALARIES`, `RENT`, `UTILITIES`, `OTHER` |
| n | `dim_budget_type` | `budget_type_key` | `budget_type` | Static | Static | `OPERATING`, `PURCHASING` |
| o | `dim_ageing_bucket` | `ageing_bucket_key` | `bucket_name` | Static | Static | `Current`, `1-30 Days`, `31-60 Days`, `61-90 Days`, `90+ Days` |

## 5. Define the fact tables (`dw.fact_*`)

### 5.1 Order-to-cash

| # | Fact table | Grain | Source table(s) | Core measures |
|---|---|---|---|---|
| a | `fact_sales_order_line` | One customer order line | `sales.sales_order_line`, `sales.sales_order`, `sales.shipment`, `inv.inventory_transaction` | `quantity`, `unit_price`, `gross_amount`, `discount_amount`, `net_amount`, `cogs_amount` (from `SALES_SHIPMENT`), `gross_profit`, `is_revenue_recognised`, `is_canceled`, `is_suspected_fraud` |
| b | `fact_shipment` | One shipped customer order | `sales.shipment`, `sales.sales_order`, `sales.sales_order_line` | `shipped_quantity`, `scheduled_ship_days`, `actual_ship_days`, `ship_days_variance`, `delivery_status`, `freight_cost`, `is_fulfilled`, `is_late`, `is_on_time`, `is_advance` |
| c | `fact_customer_invoice` | One customer invoice | `fin.customer_invoice`, `sales.shipment`, `sales.sales_order`, `fin.customer_receipt` | `invoice_amount`, `terms_days`, `is_paid` |
| d | `fact_customer_receipt` | One customer payment | `fin.customer_receipt`, `fin.customer_invoice` | `receipt_amount`, `days_to_pay`, `days_past_due`, `is_late_payment` |

### 5.2 Procure-to-pay

| # | Fact table | Grain | Source table(s) | Core measures |
|---|---|---|---|---|
| a | `fact_purchase_order` | One PO header | `proc.purchase_order`, `proc.purchase_order_line` | `ordered_value`, `expedite_cost`, `is_expedited` |
| b | `fact_purchase_order_line` | One PO line | `proc.purchase_order_line`, `proc.purchase_order` | `ordered_quantity`, `canceled_quantity`, `unit_price`, `ordered_amount` |
| c | `fact_procure_to_pay` | One PO line, with receipts and invoices to date | `proc.purchase_order_line`, `proc.goods_receipt_line`, `fin.supplier_invoice_line` | `ordered_quantity`, `canceled_quantity`, `accepted_quantity`, `invoiced_quantity`, `ordered_value`, `invoiced_value`, `committed_value` |
| d | `fact_goods_receipt_line` | One receipt line | `proc.goods_receipt_line`, `proc.goods_receipt`, `proc.purchase_order` | `received_quantity`, `accepted_quantity`, `rejected_quantity`, `lead_time_days`, `days_late_vs_expected`, `is_on_time` |
| e | `fact_supplier_invoice_line` | One supplier invoice line | `fin.supplier_invoice_line`, `fin.supplier_invoice`, `proc.purchase_order_line`, `proc.goods_receipt_line`, `etl.match_tolerance` | `invoiced_quantity`, `invoiced_unit_price`, `line_amount`, `po_unit_price`, `accepted_qty_total`, `quantity_variance_amount`, `price_variance_amount`, `is_duplicate_invoice`, `match_status` |
| f | `fact_supplier_payment` | One supplier payment | `fin.supplier_payment`, `fin.supplier_invoice` | `payment_amount`, `days_to_pay`, `days_past_due`, `is_late_payment` |

### 5.3 Inventory and manufacturing

| # | Fact table | Grain | Source table(s) | Core measures |
|---|---|---|---|---|
| a | `fact_inventory_movement` | One stock movement | `inv.inventory_transaction` | `quantity`, `unit_cost`, `movement_value`, `average_cost_after`, `movement_type_code` |
| b | `fact_inventory_daily` | One item × location × day, 2009-12-31 to 2019-12-31 (1,468,506 rows) | Derived from `inv.inventory_transaction` + `inv.item_location_policy` | `closing_quantity`, `closing_value`, `reorder_point`, `days_since_last_movement`, `is_stockout`, `is_below_reorder_point` |
| c | `fact_stock_transfer` | One plant-to-DC transfer | `inv.stock_transfer` | `quantity`, `transit_days`, `expedite_cost`, `is_expedited` |
| d | `fact_production_order` | One production run | `mfg.production_order`, `inv.inventory_transaction`, `proc.purchase_order_line` | `planned_quantity`, `good_quantity`, `scrap_quantity`, `scrap_value`, `delay_days`, `status`, `delay_reason_code`, `delayed_by_po_line_id` |
| e | `fact_production_issue` | One raw-material issue to a run | `mfg.production_issue`, `mfg.production_order`, `inv.inventory_transaction` | `issued_quantity`, `issue_value` |

### 5.4 Planning and operating expenses

| # | Fact table | Grain | Source table(s) | Core measures |
|---|---|---|---|---|
| a | `fact_open_item_monthly` | One open AP/AR invoice × month end, 2010-01-31 to 2019-12-31 | `fin.supplier_invoice*`, `fin.supplier_payment`, `fin.customer_invoice`, `fin.customer_receipt` | `item_class` (`AP`/`AR`), `days_past_due`, `open_amount`, `ageing_bucket_key` |
| b | `fact_budget` | One department × month × budget type | `fin.budget` | `budget_amount`, `budget_type` (`OPERATING`/`PURCHASING`) |
| c | `fact_operating_expense` | One department × month × expense category | `fin.operating_expense` | `expense_amount`, `expense_category` |

## 6. Bus matrix (facts × conformed dimensions)

Built from the 81 foreign keys in `DF_DW`. `X (2)` means the fact holds two foreign keys to that dimension. The role names are listed below the table. [bus_matrix.md](bus_matrix.md) holds the same matrix with grains and slices.

| Fact table | Date | Item | Supplier | Location | Geography | Customer | Dept | Reason | Ship mode | Order profile | Purchase profile | Movement type | Expense category | Budget type | Ageing bucket |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `fact_sales_order_line` | X (2) | X |  | X | X | X |  |  | X | X |  |  |  |  |  |
| `fact_shipment` | X (2) |  |  | X | X | X |  |  | X | X |  |  |  |  |  |
| `fact_customer_invoice` | X (2) |  |  |  | X | X |  |  |  |  |  |  |  |  |  |
| `fact_customer_receipt` | X |  |  |  | X | X |  |  |  |  |  |  |  |  |  |
| `fact_purchase_order` | X (2) |  | X | X |  |  |  |  |  |  | X |  |  |  |  |
| `fact_purchase_order_line` | X | X | X | X |  |  |  |  |  |  | X |  |  |  |  |
| `fact_procure_to_pay` | X | X | X | X |  |  |  |  |  |  | X |  |  |  |  |
| `fact_goods_receipt_line` | X | X | X | X |  |  |  | X |  |  |  |  |  |  |  |
| `fact_supplier_invoice_line` | X | X | X | X |  |  |  |  |  |  |  |  |  |  |  |
| `fact_supplier_payment` | X |  | X |  |  |  |  |  |  |  |  |  |  |  |  |
| `fact_inventory_movement` | X | X |  | X |  |  |  |  |  |  |  | X |  |  |  |
| `fact_inventory_daily` | X | X |  | X |  |  |  |  |  |  |  |  |  |  |  |
| `fact_stock_transfer` | X (2) | X |  | X (2) |  |  |  |  |  |  |  |  |  |  |  |
| `fact_production_order` | X (2) | X | X | X |  |  |  | X |  |  |  |  |  |  |  |
| `fact_production_issue` | X | X (2) |  | X |  |  |  |  |  |  |  |  |  |  |  |
| `fact_open_item_monthly` | X |  | X |  | X | X |  |  |  |  |  |  |  |  | X |
| `fact_budget` | X |  |  |  |  |  | X |  |  |  |  |  |  | X |  |
| `fact_operating_expense` | X |  |  |  |  |  | X |  |  |  |  |  | X |  |  |

Role-playing foreign keys:

| # | Fact table | Dimension | Roles |
|---|---|---|---|
| a | `fact_sales_order_line` | `dim_date` | `order_date_key`, `ship_date_key` |
| b | `fact_shipment` | `dim_date` | `order_date_key`, `ship_date_key` |
| c | `fact_customer_invoice` | `dim_date` | `invoice_date_key`, `due_date_key` |
| d | `fact_purchase_order` | `dim_date` | `po_date_key`, `expected_date_key` |
| e | `fact_stock_transfer` | `dim_date` | `ship_date_key`, `receipt_date_key` |
| f | `fact_stock_transfer` | `dim_location` | `from_location_key`, `to_location_key` |
| g | `fact_production_order` | `dim_date` | `planned_start_date_key`, `completion_date_key` |
| h | `fact_production_issue` | `dim_item` | `product_item_key`, `component_item_key` |

## 7. Define Power BI reporting views (`rpt.*`)

Power BI Desktop reads **only** `rpt.*` views, isolating reports from schema refactors and simplifying the Phase 4 move to Snowflake. There are 43 views: 8 flat views from `sql/dw/08_create_rpt_views.sql` and 35 star views from `sql/dw/10_create_pbi_star_views.sql`.

### 7.1 Flat views (`sql/dw/08`)

| # | View | Dashboard(s) |
|---|---|---|
| a | `rpt.vw_sales_performance` | Executive Overview, Financial Performance, Supply Chain |
| b | `rpt.vw_shipments_and_otif` | Supply Chain and Operations |
| c | `rpt.vw_procurement_p2p` | Procurement Analytics (PO, GR, rejections, lead time) |
| d | `rpt.vw_three_way_match` | Procurement Analytics, Financial Performance |
| e | `rpt.vw_inventory_daily` | Inventory Analytics, Executive Overview |
| f | `rpt.vw_manufacturing` | Supply Chain and Operations |
| g | `rpt.vw_finance_ar_ap_cash` | Financial Performance |
| h | `rpt.vw_budget_vs_actual` | Financial Performance, Executive Overview |

### 7.2 Star views (`sql/dw/10`)

One view per dimension and per fact, plus one role view and one reference view. Each view selects the columns of its table, except where noted.

| # | View | Source |
|---|---|---|
| a | `rpt.vw_dim_date` | `dw.dim_date`. Drops the `-1` row and adds `is_operating_period`. |
| b | `rpt.vw_dim_item` | `dw.dim_item` |
| c | `rpt.vw_dim_component` | `dw.dim_item`, raw materials only, for the `component_item_key` role |
| d | `rpt.vw_dim_supplier` | `dw.dim_supplier` |
| e | `rpt.vw_dim_location` | `dw.dim_location` |
| f | `rpt.vw_dim_geography` | `dw.dim_geography` |
| g | `rpt.vw_dim_customer` | `dw.dim_customer` |
| h | `rpt.vw_dim_department` | `dw.dim_department` |
| i | `rpt.vw_dim_reason_code` | `dw.dim_reason_code` |
| j | `rpt.vw_dim_ship_mode` | `dw.dim_ship_mode` |
| k | `rpt.vw_dim_order_profile` | `dw.dim_order_profile` |
| l | `rpt.vw_dim_purchase_profile` | `dw.dim_purchase_profile` |
| m | `rpt.vw_dim_movement_type` | `dw.dim_movement_type` |
| n | `rpt.vw_dim_expense_category` | `dw.dim_expense_category` |
| o | `rpt.vw_dim_budget_type` | `dw.dim_budget_type` |
| p | `rpt.vw_dim_ageing_bucket` | `dw.dim_ageing_bucket` |
| q | `rpt.vw_bom_standard` | `DF_ERP.mfg.bom` with current item keys, for KPI-SCO-11 |
| r | `rpt.vw_fact_sales_order_line` | `dw.fact_sales_order_line` |
| s | `rpt.vw_fact_shipment` | `dw.fact_shipment`. Adds `variance_band` and `variance_band_sort`. |
| t | `rpt.vw_fact_customer_invoice` | `dw.fact_customer_invoice` |
| u | `rpt.vw_fact_customer_receipt` | `dw.fact_customer_receipt` |
| v | `rpt.vw_fact_purchase_order` | `dw.fact_purchase_order` |
| w | `rpt.vw_fact_purchase_order_line` | `dw.fact_purchase_order_line` |
| x | `rpt.vw_fact_procure_to_pay` | `dw.fact_procure_to_pay` |
| y | `rpt.vw_fact_goods_receipt_line` | `dw.fact_goods_receipt_line` |
| z | `rpt.vw_fact_supplier_invoice_line` | `dw.fact_supplier_invoice_line` |
| aa | `rpt.vw_fact_supplier_payment` | `dw.fact_supplier_payment` |
| ab | `rpt.vw_fact_inventory_movement` | `dw.fact_inventory_movement` |
| ac | `rpt.vw_fact_inventory_daily` | `dw.fact_inventory_daily`. Adds `movement_age_band` and `movement_age_sort`. |
| ad | `rpt.vw_fact_stock_transfer` | `dw.fact_stock_transfer` |
| ae | `rpt.vw_fact_production_order` | `dw.fact_production_order` |
| af | `rpt.vw_fact_production_issue` | `dw.fact_production_issue` |
| ag | `rpt.vw_fact_open_item_monthly` | `dw.fact_open_item_monthly` |
| ah | `rpt.vw_fact_budget` | `dw.fact_budget` |
| ai | `rpt.vw_fact_operating_expense` | `dw.fact_operating_expense` |
