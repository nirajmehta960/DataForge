# DataForge: Dimensional Model (`DF_DW`)

| Version | Status | Date | Related documents |
|---|---|---|---|
| 0.1 | Proposed, pending team review | 2026-12-19 | a. [erp_data_model.md](../data-model/erp_data_model.md) v0.1<br>b. [business_requirements.md](../requirements/business_requirements.md) v2.0<br>c. [kpi_dictionary.csv](../requirements/kpi_dictionary.csv)<br>d. [PHASE_3_DIMENSIONAL_MODEL.md](../../PHASE_3_DIMENSIONAL_MODEL.md) |

**Purpose:** define the star-schema warehouse `DF_DW` so that every KPI in the KPI dictionary can be computed, every warehouse column can be traced back to `DF_ERP`, and no measure is ever summed at the wrong grain.

## 1. What is in this folder

| # | File | What it holds |
|---|---|---|
| a | [DataForge_Dimensional_Model.xlsx](DataForge_Dimensional_Model.xlsx) | The full data dictionary: every dimension and fact, column by column, plus the bus matrix, the source-to-target mapping, the SCD policy, the KPI dictionary and the future-scope design. Seven sheets. |
| b | [bus_matrix.md](bus_matrix.md) | The enterprise bus matrix on its own, readable on GitHub. |
| c | [sttm.csv](sttm.csv) | The source-to-target mapping on its own: 449 rows, one per warehouse column. |
| d | [dataforge_dimensional_model.drawio](dataforge_dimensional_model.drawio) | The editable diagram source, six pages. |
| e | [diagrams/](diagrams/) | PNG and SVG exports of each page, so the diagrams render on GitHub. |

## 2. Star, not snowflake

The model is a **star schema**. Every hierarchy is flattened into its dimension:

| # | Hierarchy in `DF_ERP` | Where it lives in `DF_DW` |
|---|---|---|
| a | `ref.product_department` to `ref.item_category` to `ref.item` | `dim_item.product_department_name`, `dim_item.category_name` |
| b | `ref.state` to region | `dim_customer.region`, `dim_location.region`, `dim_geography.region` |
| c | `ref.service_area` to `ref.location` | `dim_geography.serving_location_code` |

There are no outrigger tables and no snowflaked branches in the first release.

**Why.** Power BI reads the warehouse over one shared semantic model. A star puts exactly one join between any fact and any attribute, which keeps the DAX simple, lets the engine compress repeated attribute values, and means a report author cannot accidentally take a different path through the hierarchy. Snowflaking `dim_item` would save a few megabytes and cost a join on every product query. The dimensions here are small: the largest, `dim_date`, is about 2,200 rows.

**The one case that could be argued.** `dim_geography` holds the serving distribution center for each state, which also exists in `dim_location`. That is denormalisation, not a snowflake: the value is copied, not referenced. If the serving rule later varies by date, `dim_geography` becomes SCD2 rather than an outrigger.

## 3. What the model contains

| # | Object type | Count | Notes |
|---|---|---|---|
| a | Conformed dimensions | 16 | Including three junk dimensions and one date dimension used in 7 roles. |
| b | Fact tables | 18 | 13 transaction, 3 periodic snapshot, 2 accumulating snapshot. |
| c | Defined columns | 449 | Every one mapped back to `DF_ERP` in `sttm.csv`. |
| d | Future-scope objects | 4 | The general ledger extension and payment allocation, designed but not built. |

### 3.1 The fact tables

| # | Fact | Type | Grain | Slice |
|---|---|---|---|---|
| a | `fact_purchase_order` | Transaction | One row per purchase order header. | A |
| b | `fact_purchase_order_line` | Transaction | One row per item on a purchase order. | A |
| c | `fact_goods_receipt_line` | Transaction | One row per purchase order line in a delivery. | A |
| d | `fact_supplier_invoice_line` | Transaction | One row per purchase order line billed on a supplier invoice. | A |
| e | `fact_supplier_payment` | Transaction | One row per supplier payment. One payment settles one invoice in full in the first release. | C |
| f | `fact_procure_to_pay` | Accumulating snapshot | One row per purchase order line, updated as the line moves through receipt, invoice and payment. | A |
| g | `fact_inventory_movement` | Transaction | One row per stock movement: one item, one site, one event. | A |
| h | `fact_inventory_daily` | Periodic snapshot | One row per item, site and day on which the item is stocked at that site. | B |
| i | `fact_stock_transfer` | Transaction | One row per item moved in one transfer from the plant to a distribution center. | B |
| j | `fact_production_order` | Accumulating snapshot | One row per production order, updated as the run is planned, started and completed. | B |
| k | `fact_production_issue` | Transaction | One row per raw material issued to a production run. | B |
| l | `fact_sales_order_line` | Transaction | One row per product on a customer order. | A |
| m | `fact_shipment` | Transaction | One row per shipped customer order. An order ships once and complete. | A |
| n | `fact_customer_invoice` | Transaction | One row per customer invoice, which is one row per shipped order. | C |
| o | `fact_customer_receipt` | Transaction | One row per payment received from a customer. | C |
| p | `fact_operating_expense` | Transaction | One row per operating expense. | C |
| q | `fact_budget` | Periodic snapshot | One row per department, month and budget type. | C |
| r | `fact_open_item_monthly` | Periodic snapshot | One row per open payable or receivable document per month end. | C |

### 3.2 The conformed dimensions

| # | Dimension | Change policy | Grain |
|---|---|---|---|
| a | `dim_date` | Static (generated once) | One row per calendar day, 2014-01-01 to 2019-12-31. |
| b | `dim_item` | SCD2 on category_name, product_department_name, item_type and make_buy_flag; SCD1 on the rest | One row per item per version of its SCD2 attributes. |
| c | `dim_supplier` | SCD2 on classification and payment_terms_days; SCD1 on the rest | One row per supplier per version of its SCD2 attributes. |
| d | `dim_customer` | SCD1 (overwrite) | One row per customer. |
| e | `dim_location` | SCD1 (overwrite) | One row per company site. |
| f | `dim_geography` | SCD1 (overwrite) | One row per US state. |
| g | `dim_department` | SCD1 (overwrite) | One row per company department (six rows). |
| h | `dim_ship_mode` | SCD1 (overwrite) | One row per shipping service (four rows). |
| i | `dim_movement_type` | SCD1 (overwrite) | One row per kind of stock movement (seven rows). |
| j | `dim_reason_code` | SCD1 (overwrite) | One row per reason code. |
| k | `dim_order_profile` | Static (all combinations generated once) | One row per combination of order status, payment type and delivery status that occurs. |
| l | `dim_purchase_profile` | Static (all combinations generated once) | One row per combination of purchase order status and expedite flag. |
| m | `dim_match_status` | Static (generated once) | One row per three-way match outcome (five rows). |
| n | `dim_expense_category` | SCD1 (overwrite) | One row per operating expense category (four rows). |
| o | `dim_budget_type` | Static (generated once) | One row per budget type (two rows). |
| p | `dim_open_item_profile` | Static (all combinations generated once) | One row per combination of open item class and ageing bucket. |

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
| a | Surrogate keys | Every dimension has an integer key named `<dimension>_key`. Business keys sit beside it and are never used to join. |
| b | Unknown member | Every dimension holds a row with key `-1`. A fact never carries a null foreign key, so an inner join never drops rows. |
| c | Durable keys | SCD2 dimensions keep the `DF_ERP` primary key as `<entity>_id`, so a thing can be followed across its versions. |
| d | Degenerate dimensions | Document numbers stay on the fact row and have no dimension table: purchase order, receipt, supplier invoice, customer invoice, sales order, production order and transfer numbers. |
| e | Role playing | `dim_date` is joined many times under different names through views. `dim_location` plays four roles and `dim_item` three. |
| f | Audit columns | Every table carries `source_system` (`DATACO` or `SYNTH`) and `dw_batch_id`. |
| g | Additivity | Every measure states whether it is additive, semi-additive or not additive. Semi-additive balances are never summed across dates. |

## 6. Where this model departs from the phase brief

The phase brief was written before the ERP model and before requirements v2.0. Six changes follow from those two documents.

| # | Phase brief says | This model does | Why |
|---|---|---|---|
| a | `fact_gl_journal_line`, `fact_open_items_monthly`, `dim_gl_account`, `dim_cost_center` | Not built. Finance facts come from invoices, payments, expenses and budgets. `dim_department` carries the budget grain. The ledger design is kept on the Future Scope sheet and on diagram page 6. | Requirements v2.0 section 11a moves the general ledger to future scope, and `DF_ERP` has no ledger tables. |
| b | `fact_payment_allocation` at payment by invoice grain | Replaced by `fact_supplier_payment` at payment grain. | `DF_ERP` fixes one payment per supplier invoice; partial payments are future scope. |
| c | Allocated freight on `fact_sales_order_line` | Freight stays on `fact_shipment` at order grain. | Freight is an order-level cost. Allocating it to lines would invent precision the source does not have, and the brief's own grain-discipline rule argues against it. |
| d | `dim_geography` as market to region to country to state to city | `dim_geography` at US state level, with region, serving DC and distance. | ERP model change (e) removed the market hierarchy and replaced it with `ref.state` and `ref.service_area`. The company trades in the United States only. |
| e | `dim_location` with capacity | No capacity attribute. | Warehouse utilisation is future scope and `ref.location` holds no capacity. |
| f | Twelve facts | Eighteen facts. Added: `fact_purchase_order`, `fact_stock_transfer`, `fact_production_issue`, `fact_shipment`, `fact_customer_invoice`, `fact_customer_receipt`. | Each carries measures that exist only at its own grain: expedite cost, transfer cost and transit days, material consumption against the bill of materials, freight and delivery days, and the two sides of accounts receivable. |

## 7. Open points for team review

| # | Point | Proposal | Reviewer |
|---|---|---|---|
| a | Three-way match tolerances | Business rule (f) says the procurement lead sets one quantity tolerance and one price tolerance. Both are still unset, and `dim_match_status` cannot be populated without them. Proposal: 2 percent on quantity and 1 percent on price, held in the business-rule configuration rather than in code. | Procurement lead |
| b | `fact_inventory_daily` row count | One row per item, location and day over roughly 1,100 days. With about 120 stocked items across six sites this is near 800,000 rows, which is comfortable. If the item count grows, restrict the snapshot to item and location pairs that have ever moved. | Supply chain lead |
| c | Cost of goods sold held in two places | `fact_sales_order_line.cogs_amount` and the `SALES_SHIPMENT` rows of `fact_inventory_movement` hold the same money at different grains. Proposal: the sales line fact is the reporting source for margin by product and customer; the movement fact is the source for stock analysis; a tie-out query checks they agree each load. | Finance lead and supply chain lead |
| d | `dim_order_profile` cardinality | Nine order statuses times four payment types times five delivery statuses is 180 possible rows. Proposal: generate only the combinations that occur, and add new ones as they appear. | Supply chain lead |
| e | Degenerate production order number on `fact_production_issue` | The issue fact carries the production order number but not a production order key. Proposal: keep it degenerate, since `fact_production_order` is the only other fact at that grain and the two are joined through the number only in tie-out queries. | Supply chain lead |

## 8. Exit criteria for Phase 3

| # | Criterion | Status |
|---|---|---|
| a | Every KPI in the dictionary is computable from the bus matrix | Met. All 51 KPIs name a source fact that exists in this model. |
| b | The source-to-target mapping covers every warehouse column | Met. 449 of 449 columns mapped. |
| c | The warehouse DDL deploys cleanly | Not started. `sql/dw/` is the next piece of work. |
| d | Design frozen for phases 0 to 3 | Pending team review of this document and the open points in section 7. |
