# DataForge: Dimensional Model (`DF_DW`)

| Version | Status | Date | Related documents |
|---|---|---|---|
| 0.2 | Aligned to `kpi_dictionary.csv` (all 51 KPIs) and implemented in `sql/dw/01`–`09` | 2026-12-20 | a. [erp_data_model.md](../data-model/erp_data_model.md) version 0.2<br>b. [kpi_dictionary.csv](../requirements/kpi_dictionary.csv)<br>c. [business_requirements.md](../requirements/business_requirements.md) version 2.1<br>d. [PHASE_3_DIMENSIONAL_MODEL.md](../../PHASE_3_DIMENSIONAL_MODEL.md) |

**Purpose:** define the star-schema data warehouse `DF_DW` built from `DF_ERP` on SQL Server 2022 (loaded via SSMS / T-SQL), consumed by Power BI Desktop through `rpt.*` views, and portable directly to Snowflake in Phase 7.

## 1. Define the schemas in `DF_DW`

| # | Schema | Purpose |
|---|---|---|
| a | `stg` | Raw source extract staging tables (every column stored as text) |
| b | `dq` | Quarantine tables and data-quality issue logs (`DQ01` to `DQ17`) |
| c | `etl` | Load batch metadata, row counts, and incremental watermarks |
| d | `dw` | Conformed dimensions (`dim_*`) and fact tables (`fact_*`) |
| e | `rpt` | Power BI–facing SQL views with clean labels and pre-joined keys |

## 2. Apply dimensional modeling rules

a. **Unknown member key `-1`.** Every dimension contains one unknown row with surrogate key `-1` so unmatched or quarantined references never drop fact rows.

b. **Slowly changing dimensions (SCD).** `dim_item` and `dim_supplier` use **SCD Type 2** (`effective_from`, `effective_to`, `is_current`) driven by monthly history snapshots (`item` list price, `supplier` status). All other dimensions use **SCD Type 1** (overwrite).

c. **Calendar.** Fiscal year equals calendar year. `dim_date` spans `2009-01-01` to `2020-12-31` (covering opening stock `2009-12-31` and trailing late-arriving rows `2020-01`).

d. **Additive facts and derived KPIs.** Facts store numeric base measures at atomic grain. Ratios (gross margin %, on-time %, yield %, turnover) are computed inside DAX measures or `rpt.*` views—never summed from pre-calculated percentages.

e. **Snowflake portability.** Every table uses standard SQL types (`INT`, `DECIMAL`, `DATE`, `VARCHAR`, `BOOLEAN`/`BIT`) with no SQL Server–only logic inside reporting views.

## 3. Visualize the star-schema landscape

```mermaid
flowchart LR
    ERP["DF_ERP (32 normalized tables)"] --> STG["stg.* (raw text)"]
    STG --> DQ["dq.* (quarantine + DQ log)"]
    STG --> DW_D["dw.dim_* (10 conformed dims, -1 unknown)"]
    DW_D --> F_O2C["Order-to-cash facts (4)"]
    DW_D --> F_P2P["Procure-to-pay facts (4)"]
    DW_D --> F_INV["Inventory & mfg facts (5)"]
    DW_D --> F_FIN["Budget & OpEx facts (2)"]
    F_O2C --> RPT["rpt.* views"]
    F_P2P --> RPT
    F_INV --> RPT
    F_FIN --> RPT
    RPT --> PBI["Power BI Desktop"]
```

## 4. Define the conformed dimensions (`dw.dim_*`)

| # | Dimension | Surrogate key | Business key | Source table(s) | SCD | Key attributes |
|---|---|---|---|---|---|---|
| a | `dim_date` | `date_key` (`YYYYMMDD` int) | `full_date` | Generated calendar | Static | year, quarter, month, month_name, week_of_year, day_of_week, is_weekend |
| b | `dim_item` | `item_key` | `item_code` | `ref.item`, `ref.item_category`, `ref.product_department` | **SCD2** | item_name, category_name, product_department_name, item_type, make_buy_flag, unit_of_measure, list_price, is_active, effective_from, effective_to, is_current |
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
| a | `fact_sales_order_line` | One customer order line | `sales.sales_order_line`, `sales.sales_order`, `inv.inventory_transaction` | `quantity`, `unit_price`, `gross_amount`, `discount_amount`, `net_amount`, `cogs_amount` (from `SALES_SHIPMENT`), `gross_profit`, `is_shipped`, `is_canceled`, `is_fraud` |
| b | `fact_shipment` | One shipped customer order | `sales.shipment`, `sales.sales_order` | `scheduled_ship_days`, `actual_ship_days`, `delay_days`, `freight_cost`, `is_late`, `is_on_time`, `is_advance` |
| c | `fact_customer_invoice` | One customer invoice | `fin.customer_invoice` | `invoice_amount`, `terms_days`, `is_paid` |
| d | `fact_customer_receipt` | One customer payment | `fin.customer_receipt`, `fin.customer_invoice` | `receipt_amount`, `days_to_pay`, `days_past_due`, `is_late_payment` |

### 5.2 Procure-to-pay

| # | Fact table | Grain | Source table(s) | Core measures |
|---|---|---|---|---|
| a | `fact_purchase_order` | One PO header | `proc.purchase_order`, `proc.purchase_order_line` | `ordered_value`, `expedite_cost`, `is_expedited` |
| b | `fact_purchase_order_line` | One PO line | `proc.purchase_order_line`, `proc.purchase_order` | `ordered_quantity`, `canceled_quantity`, `unit_price`, `ordered_amount` |
| c | `fact_procure_to_pay` | One PO line commitment | `proc.purchase_order_line`, `proc.goods_receipt_line`, `fin.supplier_invoice_line` | `ordered_value`, `invoiced_value`, `committed_value` |
| d | `fact_goods_receipt_line` | One receipt line | `proc.goods_receipt_line`, `proc.goods_receipt`, `proc.purchase_order` | `received_quantity`, `accepted_quantity`, `rejected_quantity`, `lead_time_days`, `days_late_vs_expected`, `is_on_time` |
| e | `fact_supplier_invoice_line` | One supplier invoice line | `fin.supplier_invoice_line`, `fin.supplier_invoice`, `proc.purchase_order_line`, `proc.goods_receipt_line` | `invoiced_quantity`, `invoiced_unit_price`, `line_amount`, `po_unit_price`, `accepted_qty_total`, `quantity_variance_amount`, `price_variance_amount`, `is_duplicate_invoice`, `match_status` |
| f | `fact_supplier_payment` | One supplier payment | `fin.supplier_payment`, `fin.supplier_invoice` | `payment_amount`, `days_to_pay`, `days_past_due`, `is_late_payment` |

### 5.3 Inventory and manufacturing

| # | Fact table | Grain | Source table(s) | Core measures |
|---|---|---|---|---|
| a | `fact_inventory_movement` | One stock movement | `inv.inventory_transaction` | `quantity`, `unit_cost`, `movement_value`, `average_cost_after`, `transaction_type` |
| b | `fact_inventory_daily` | One item × location × day (~1.47M rows) | Derived from `inv.inventory_transaction` + `inv.item_location_policy` | `closing_quantity`, `closing_value`, `reorder_point`, `days_since_last_movement`, `is_stockout`, `is_below_reorder_point` |
| c | `fact_stock_transfer` | One plant-to-DC transfer | `inv.stock_transfer` | `quantity`, `transit_days`, `expedite_cost`, `is_expedited` |
| d | `fact_production_order` | One production run | `mfg.production_order` | `planned_quantity`, `good_quantity`, `scrap_quantity`, `yield_rate`, `delay_days`, `delayed_by_po_line_id` |
| e | `fact_production_issue` | One raw-material issue to a run | `mfg.production_issue`, `inv.inventory_transaction` | `issued_quantity`, `issue_value` |

### 5.4 Planning and operating expenses

| # | Fact table | Grain | Source table(s) | Core measures |
|---|---|---|---|---|
| a | `fact_open_item_monthly` | One open AP/AR invoice × month end | `fin.supplier_invoice*`, `fin.supplier_payment`, `fin.customer_invoice`, `fin.customer_receipt` | `item_class` (`AP`/`AR`), `days_past_due`, `open_amount`, `ageing_bucket_key` |
| b | `fact_budget` | One department × month × budget type | `fin.budget` | `budget_amount`, `budget_type` (`OPERATING`/`PURCHASING`) |
| c | `fact_operating_expense` | One department × month × expense category | `fin.operating_expense` | `expense_amount`, `expense_category` |

## 6. Bus matrix (facts × conformed dimensions)

| Fact table | Date | Item | Supplier | Location | Geography | Customer | Dept | Reason | Ship mode | Order profile |
|---|---|---|---|---|---|---|---|---|---|---|
| `fact_sales_order_line` | X | X | | X | X | X | | | X | X |
| `fact_shipment` | X | | | X | X | X | | | X | X |
| `fact_customer_invoice` | X | | | | X | X | | | | |
| `fact_customer_receipt` | X | | | | X | X | | | | |
| `fact_purchase_order_line` | X | X | X | X | | | | | | |
| `fact_goods_receipt_line` | X | X | X | X | | | | X | | |
| `fact_supplier_invoice_line` | X | X | X | X | | | | | | |
| `fact_supplier_payment` | X | | X | | | | | | | |
| `fact_inventory_movement` | X | X | | X | | | | | | |
| `fact_inventory_snapshot_monthly` | X | X | | X | | | | | | |
| `fact_stock_transfer` | X | X | | X | | | | | | |
| `fact_production_order` | X | X | | X | | | | X | | |
| `fact_production_issue` | X | X | | X | | | | | | |
| `fact_budget` | X | | | | | | X | | | |
| `fact_operating_expense` | X | | | | | | X | | | |

## 7. Define Power BI reporting views (`rpt.*`)

Power BI Desktop reads **only** `rpt.*` views (one view per major star or dashboard dataset), isolating reports from schema refactors and simplifying the Phase 7 move to Snowflake:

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
