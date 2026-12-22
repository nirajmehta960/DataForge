# DataForge: Dimensional Model (`DF_DW`)

| Version | Status | Date | Related documents |
|---|---|---|---|
| 0.2 | Updated to the built `DF_DW` (live schema export) | 2026-12-21 | a. [erp_data_model.md](../data-model/erp_data_model.md) v0.1<br>b. [business_requirements.md](../requirements/business_requirements.md) v2.0<br>c. [kpi_dictionary.csv](../requirements/kpi_dictionary.csv)<br>d. [PHASE_3_DIMENSIONAL_MODEL.md](../../PHASE_3_DIMENSIONAL_MODEL.md) |

**Purpose:** define the star-schema warehouse `DF_DW` so that every KPI in the KPI dictionary can be computed, every warehouse column can be traced back to `DF_ERP`, and no measure is ever summed at the wrong grain.

## 1. What is in this folder

| # | File | What it holds |
|---|---|---|
| a | [DataForge_Dimensional_Model.xlsx](DataForge_Dimensional_Model.xlsx) | The v0.1 pre-build design workbook: data dictionary, bus matrix, source-to-target mapping, SCD policy, KPI dictionary and future-scope design. Seven sheets. It predates the build and still shows `dim_match_status`, `dim_open_item_profile` and audit columns. Use the files below for the built warehouse. |
| b | [olap_data_dictionary.md](olap_data_dictionary.md) | The column-level dictionary of the built warehouse: every table, key, foreign key and `rpt` view. |
| c | [dimensional_model.md](dimensional_model.md) | The model rules, the dimensions, the facts and the reporting views. |
| d | [bus_matrix.md](bus_matrix.md) | The enterprise bus matrix on its own, readable on GitHub. |
| e | [sttm.csv](sttm.csv) | The source-to-target mapping on its own: one row per warehouse column. |
| f | [dataforge_dimensional_model.drawio](dataforge_dimensional_model.drawio) | The editable diagram source, six pages. |
| g | [diagrams/](diagrams/) | PNG and SVG exports of each page, so the diagrams render on GitHub. |

## 2. Star, not snowflake

The model is a **star schema**. Every hierarchy is flattened into its dimension:

| # | Hierarchy in `DF_ERP` | Where it lives in `DF_DW` |
|---|---|---|
| a | `ref.product_department` to `ref.item_category` to `ref.item` | `dim_item.product_department_name`, `dim_item.category_name` |
| b | `ref.state` to region | `dim_customer.region`, `dim_location.region`, `dim_geography.region` |
| c | `ref.service_area` to `ref.location` | `dim_geography.serving_dc_code` |

There are no outrigger tables and no snowflaked branches in the first release.

**Why.** Power BI reads the warehouse over one shared semantic model. A star puts exactly one join between any fact and any attribute, which keeps the DAX simple, lets the engine compress repeated attribute values, and means a report author cannot accidentally take a different path through the hierarchy. Snowflaking `dim_item` would save a few megabytes and cost a join on every product query. The dimensions here are small: the largest, `dim_customer`, has 62,409 rows, and `dim_date` has 4,384.

**The one case that could be argued.** `dim_geography` holds the serving distribution center for each state, which also exists in `dim_location`. That is denormalisation, not a snowflake: the value is copied, not referenced. If the serving rule later varies by date, `dim_geography` becomes SCD2 rather than an outrigger.

## 3. What the model contains

| # | Object type | Count | Notes |
|---|---|---|---|
| a | Conformed dimensions | 15 | Including two profile (junk) dimensions and one date dimension joined under 16 role names. |
| b | Fact tables | 18 | 13 transaction, 3 periodic snapshot, 2 accumulating snapshot. |
| c | Defined columns | 299 | In the 33 `dw` tables: 89 in dimensions, 210 in facts. The 2 `etl` tables add 9 more. |
| d | Foreign keys | 81 | Every one runs from a fact to a dimension, and every one is `NOT NULL`. |
| e | Reporting views | 43 | 8 flat views from `sql/dw/08` and 35 star views from `sql/dw/10`. |
| f | Future-scope objects | 4 | The general ledger extension and payment allocation, designed but not built. |

### 3.1 The fact tables

`Slice` is the `dfgen` build slice that produces the fact's source rows: A is buy, stock, sell; C is money; B is make. See [bus_matrix.md](bus_matrix.md).

| # | Fact | Type | Grain | Slice |
|---|---|---|---|---|
| a | `fact_purchase_order` | Transaction | One row per purchase order header. | A |
| b | `fact_purchase_order_line` | Transaction | One row per item on a purchase order. | A |
| c | `fact_goods_receipt_line` | Transaction | One row per purchase order line in a delivery. | A |
| d | `fact_supplier_invoice_line` | Transaction | One row per purchase order line billed on a supplier invoice. | C |
| e | `fact_supplier_payment` | Transaction | One row per supplier payment. One payment settles one invoice in full in the first release. | C |
| f | `fact_procure_to_pay` | Accumulating snapshot | One row per purchase order line, with accepted and invoiced quantity and value to date. Rebuilt on every load. | A, C |
| g | `fact_inventory_movement` | Transaction | One row per stock movement: one item, one site, one event. | A |
| h | `fact_inventory_daily` | Periodic snapshot | One row per item, site and day, for every item and site with a stocking policy, from 2009-12-31 to 2019-12-31. | A |
| i | `fact_stock_transfer` | Transaction | One row per transfer of one item from the plant to a distribution center. | A |
| j | `fact_production_order` | Accumulating snapshot | One row per production order. The completion date key is -1 until the run completes. | B |
| k | `fact_production_issue` | Transaction | One row per raw material issued to a production run. | B |
| l | `fact_sales_order_line` | Transaction | One row per product on a customer order. | A |
| m | `fact_shipment` | Transaction | One row per shipped customer order. An order ships once and complete. | A |
| n | `fact_customer_invoice` | Transaction | One row per customer invoice, which is one row per shipped order. | C |
| o | `fact_customer_receipt` | Transaction | One row per payment received from a customer. | C |
| p | `fact_operating_expense` | Transaction | One row per department, month and expense category. | C |
| q | `fact_budget` | Periodic snapshot | One row per department, month and budget type. | C |
| r | `fact_open_item_monthly` | Periodic snapshot | One row per open payable or receivable invoice per month end. | C |

### 3.2 The conformed dimensions

Row counts are from the built warehouse and exclude the `-1` unknown member.

| # | Dimension | Change policy | Grain |
|---|---|---|---|
| a | `dim_date` | Static (generated once) | One row per calendar day, 2009-01-01 to 2020-12-31 (4,383 days). |
| b | `dim_item` | SCD2 on list_price only, from `ref.item_price_history`; the other attributes are overwritten on every version | One row per item per list-price period (1,196 rows). Raw materials keep one version. |
| c | `dim_supplier` | SCD2 on classification, country_code, payment_terms_days and status; SCD1 on supplier_name | One row per supplier per version (35 rows, one version each today). |
| d | `dim_customer` | SCD1 | One row per customer (62,408 rows). |
| e | `dim_location` | SCD1 | One row per company site: one plant and four distribution centers (5 rows). |
| f | `dim_geography` | SCD1 | One row per US state or DC (51 rows). |
| g | `dim_department` | SCD1 | One row per company department (6 rows). |
| h | `dim_ship_mode` | SCD1 | One row per shipping service (4 rows). |
| i | `dim_movement_type` | Static (generated once) | One row per kind of stock movement (7 rows). |
| j | `dim_reason_code` | SCD1 | One row per reason code (5 rows). |
| k | `dim_order_profile` | SCD1 (combinations added as they occur) | One row per combination of order status and payment type that occurs (32 rows). |
| l | `dim_purchase_profile` | Static (generated once) | One row per purchase order status (4 rows). |
| m | `dim_expense_category` | Static (generated once) | One row per operating expense category (4 rows). |
| n | `dim_budget_type` | Static (generated once) | One row per budget type (2 rows). |
| o | `dim_ageing_bucket` | Static (generated once) | One row per payables and receivables ageing bucket (5 rows). |

`sql/dw/04` adds new members to the SCD1 dimensions. It does not yet update changed attributes of existing members.

## 4. The diagrams

| # | Page | Image |
|---|---|---|
| 1 | Overview | [dim_01_overview.png](diagrams/dim_01_overview.png) |
| 2 | Procure-to-Pay | [dim_02_procure_to_pay.png](diagrams/dim_02_procure_to_pay.png) |
| 3 | Inventory and Manufacturing | [dim_03_inventory_manufacturing.png](diagrams/dim_03_inventory_manufacturing.png) |
| 4 | Order-to-Cash | [dim_04_order_to_cash.png](diagrams/dim_04_order_to_cash.png) |
| 5 | Finance | [dim_05_finance.png](diagrams/dim_05_finance.png) |
| 6 | Future scope: general ledger extension | [dim_06_future_general_ledger.png](diagrams/dim_06_future_general_ledger.png) |

Colours follow the ERP diagram convention in [erp_data_model.md](../data-model/erp_data_model.md) section 2.2: blue for conformed dimensions, green for procurement, yellow for warehouse and inventory, orange for manufacturing, purple for sales, red for logistics, teal for finance, grey for future scope.

![Overview](diagrams/dim_01_overview.png)

## 5. Conventions

| # | Convention | Rule |
|---|---|---|
| a | Surrogate keys | Every dimension has an integer key named `<dimension>_key`. Business keys sit beside it and are never used to join. Facts keep the `DF_ERP` id as their primary key, for example `order_line_id`; `fact_purchase_order` names it `po_key`. The two periodic snapshots `fact_inventory_daily` and `fact_open_item_monthly` use composite keys. |
| b | Unknown member | Every dimension holds a row with key `-1`. A fact never carries a null foreign key, so an inner join never drops rows. |
| c | Durable keys | SCD2 dimensions keep the `DF_ERP` primary key as `<entity>_id`, so a thing can be followed across its versions. |
| d | Degenerate dimensions | Document numbers and ids stay on the fact row and have no dimension table: purchase order, receipt, supplier invoice, customer invoice, sales order, production order and transfer. |
| e | Role playing | `dim_date` is joined 24 times under 16 role names, such as `order_date_key` and `ship_date_key`. `dim_location` plays four roles, `dim_item` three and `dim_supplier` two. `rpt.vw_dim_component` is a separate view of `dim_item` for the component role. |
| f | Audit columns | The `dw` tables carry no audit columns. Each load step writes its row count to `etl.load_run`. |
| g | Additivity | Every measure states whether it is additive, semi-additive or not additive. Semi-additive balances are never summed across dates. |

## 6. Where this model departs from the phase brief

The phase brief was written before the ERP model and before requirements v2.0. Six changes follow from those two documents.

| # | Phase brief says | This model does | Why |
|---|---|---|---|
| a | `fact_gl_journal_line`, `fact_open_items_monthly`, `dim_gl_account`, `dim_cost_center` | The ledger fact and the two ledger dimensions are not built. Open items are built as `fact_open_item_monthly` from invoices and payments, not from a ledger. `dim_department` carries the budget grain. The ledger design is kept on the Future Scope sheet and on diagram page 6. | Requirements v2.0 section 11a moves the general ledger to future scope, and `DF_ERP` has no ledger tables. |
| b | `fact_payment_allocation` at payment by invoice grain | Replaced by `fact_supplier_payment` at payment grain. | `DF_ERP` fixes one payment per supplier invoice; partial payments are future scope. |
| c | Allocated freight on `fact_sales_order_line` | Freight stays on `fact_shipment` at order grain. | Freight is an order-level cost. Allocating it to lines would invent precision the source does not have, and the brief's own grain-discipline rule argues against it. |
| d | `dim_geography` as market to region to country to state to city | `dim_geography` at US state level, with region, serving DC and distance. | ERP model change (e) removed the market hierarchy and replaced it with `ref.state` and `ref.service_area`. The company trades in the United States only. |
| e | `dim_location` with capacity | No capacity attribute. | Warehouse utilisation is future scope and `ref.location` holds no capacity. |
| f | Twelve facts | Eighteen facts. Added: `fact_purchase_order`, `fact_stock_transfer`, `fact_production_issue`, `fact_shipment`, `fact_customer_invoice`, `fact_customer_receipt`. | Each carries measures that exist only at its own grain: expedite cost, transfer cost and transit days, material consumption against the bill of materials, freight and delivery days, and the two sides of accounts receivable. |

## 7. Open points for team review

| # | Point | Proposal | Reviewer |
|---|---|---|---|
| a | Three-way match tolerances | Set in the build. `etl.match_tolerance` holds 0 units on quantity and 1 percent on price. The result is the `match_status` column on `fact_supplier_invoice_line`, so no match-status dimension is needed. The procurement lead confirms the two values. | Procurement lead |
| b | `fact_inventory_daily` row count | Built at 1,468,506 rows: 402 item and site pairs over 3,653 days. This is comfortable. If the item count grows, restrict the snapshot to item and site pairs that have ever moved. | Supply chain lead |
| c | Cost of goods sold held in two places | `fact_sales_order_line.cogs_amount` and the `SALES_SHIPMENT` rows of `fact_inventory_movement` hold the same money at different grains. Proposal: the sales line fact is the reporting source for margin by product and customer; the movement fact is the source for stock analysis; a tie-out query checks they agree each load. | Finance lead and supply chain lead |
| d | `dim_order_profile` cardinality | Built from order status and payment type only. Only the combinations that occur are loaded (32 rows), and new ones are added as they appear. | Supply chain lead |
| e | Degenerate production order id on `fact_production_issue` | The issue fact carries `production_order_id` but no key to a dimension. Proposal: keep it degenerate, since `fact_production_order` is the only other fact at that grain and the two are joined through the id only in tie-out queries. | Supply chain lead |

## 8. Exit criteria for Phase 2 (dimensional model)

The roadmap has five phases: 1 Setup and ERP, 2 Dimensional model and `dfgen`, 3 SQL Server warehouse and Power BI, 4 Cloud with ADF and Snowflake, 5 AI and ML.

| # | Criterion | Status |
|---|---|---|
| a | Every KPI in the dictionary is computable from the bus matrix | Met. All 51 KPIs name a source fact that exists in this model. |
| b | The source-to-target mapping covers every warehouse column | Met. `sttm.csv` has one row for each of the 299 built `dw` columns, taken from the load scripts (regenerated 2026-12-21). |
| c | The warehouse DDL deploys cleanly | Met in Phase 3. `sql/dw/01` to `10` build `DF_DW`: 15 dimensions, 18 facts, 2 `etl` tables, 81 foreign keys and 43 `rpt` views. |
| d | Design frozen for Phase 1 and the Phase 2 dimensional model | Built as designed in this document. Team sign-off of the open points in section 7 is still to be recorded. |
