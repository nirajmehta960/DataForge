# DataForge Power BI Dashboard Suite: Master Plan

**Purpose:**

a. Provide one unified architecture, data-model blueprint, visual design system, and advanced-feature roadmap for the DataForge Power BI Desktop dashboard suite built on `DF_DW`.

b. Map all 51 KPIs in [kpi_dictionary.csv](../docs/requirements/kpi_dictionary.csv) to their exact `DF_DW` tables and `rpt.*` reporting views, and document every gap where helper SQL views are recommended.

c. Define the standard semantic model, role-playing date relationships, measure-table folders, PBIP (Power BI Project) workflow, and SQL reconciliation tie-out checklist shared by all six domain dashboard plans.

Sections labelled **Task** require action. Every other section is reference.

---

## 1. Dashboard Portfolio Index

Every dashboard targets a **moderate-to-advanced** portfolio level with **4 to 6 visible analytical pages** (plus hidden drill-through pages and custom tooltip pages), shared theme styling, and cross-domain navigation.

| # | Domain Plan | Pages (visible + hidden) | Primary Owner Role | KPIs Covered | Core Focus |
|---|---|---|---|---|---|
| a | [01_executive_overview_plan.md](01_executive_overview_plan.md) | 4 visible + 1 tooltip | Finance lead (all contribute) | `KPI-EXE-01` to `KPI-EXE-06` | Cross-functional scorecard, indexed Spend vs Output vs Revenue, risk monitor, decomposition tree |
| b | [02_finance_dashboard_plan.md](02_finance_dashboard_plan.md) | 6 visible + 1 drill-through + 1 tooltip | Finance lead | `KPI-FIN-01` to `KPI-FIN-15` | P&L waterfall, margin drivers, OpEx, Budget vs Actual & Committed, AR/AP ageing, cash flow & DSO/DPO |
| c | [03_procurement_dashboard_plan.md](03_procurement_dashboard_plan.md) | 6 visible + 2 drill-through + 1 tooltip | Procurement lead | `KPI-PRO-01` to `KPI-PRO-11`, `KPI-FIN-10`, `KPI-FIN-11` | Spend Pareto, PO pipeline & ageing, supplier OTD/rejections, price trend & PPV, three-way match workbench |
| d | [04_inventory_dashboard_plan.md](04_inventory_dashboard_plan.md) | 5 visible + 1 drill-through + 1 tooltip | Supply chain lead (procurement lead reviews) | `KPI-INV-01` to `KPI-INV-08`, `KPI-FIN-07` (transfer part) | Semi-additive stock value/qty, turnover, stockouts, reorder action list, slow-moving 90+ day stock, transfers |
| e | [05_supply_chain_dashboard_plan.md](05_supply_chain_dashboard_plan.md) | 6 visible + 1 drill-through + 1 tooltip | Supply chain lead | `KPI-SCO-01` to `KPI-SCO-05`, `KPI-FIN-06` | Fulfillment funnel, customer OTIF, ship-mode delivery variance, US regional map, freight economics, demand seasonality |
| f | [06_manufacturing_dashboard_plan.md](06_manufacturing_dashboard_plan.md) | 5 visible + 1 drill-through + 1 tooltip | Supply chain lead | `KPI-SCO-06` to `KPI-SCO-11`, `KPI-EXE-05` | Plan attainment, yield & scrap, delay reasons, supplier-to-plant delay impact, material usage vs BOM |

**Total suite:** 32 visible pages, 6 hidden drill-through pages, and 6 custom report-page tooltips covering all 51 KPIs.

---

## 2. Architecture Recommendation: One Shared Star-Schema Semantic Model

### 2.1 Why Star Schema Beats Connecting Directly to Flat `rpt.*` Views

The current 8 views in `sql/dw/08_create_rpt_views.sql` (`rpt.vw_sales_performance`, `rpt.vw_shipments_and_otif`, `rpt.vw_procurement_p2p`, `rpt.vw_three_way_match`, `rpt.vw_inventory_daily`, `rpt.vw_manufacturing`, `rpt.vw_finance_ar_ap_cash`, `rpt.vw_budget_vs_actual`) flatten dimensions into each fact view. Flat views are convenient for single-table charts, but they cause four issues in a moderate-to-advanced multi-page Power BI suite:

| # | Limitation of Flat Views | How a Shared Star-Schema Model Solves It |
|---|---|---|
| a | Repeated text columns (`item_name`, `supplier_name`, `state_name`) inflate VertiPaq memory size. | Dimension tables store text once; fact tables store compact integer keys (`date_key`, `item_key`, `supplier_key`). |
| b | Slicers cannot filter across multiple facts cleanly (for example, slicing both Revenue and COGS and Inventory by `category_name` and `year_month`). | Conformed dimension tables sit on the "1" side of 1-to-many single-direction relationships into every related fact table. |
| c | Multi-fact KPIs (`KPI-FIN-03` Gross Profit, `KPI-FIN-08` Net Profit, `KPI-EXE-03` Spend vs Output vs Revenue) risk accidental row-to-row joins. | Power BI keeps facts separate and evaluates measures per fact at the common `dim_date` filter context. |
| d | Drill-through across domains (for example, Supplier Delay in Manufacturing -> Supplier Scorecard in Procurement -> Item Movements in Inventory) requires identical filter fields. | Conformed dimensions (`dim_item`, `dim_supplier`, `dim_location`, `dim_date`) carry drill-through context seamlessly across every dashboard. |

### 2.2 Reporting Layer Decision (Keep `rpt.*` Contract Intact)

Per the project architecture, Power BI reads **only** from the `rpt` schema in `DF_DW` (never directly from `dw` tables), keeping the warehouse insulated from future Snowflake migration in Phase 4.

To enable a clean star schema **and** close every KPI gap between the 8 existing `rpt.*` views and the 51 KPIs in `kpi_dictionary.csv`, use thin pass-through views in `sql/dw/10_create_pbi_star_views.sql` (detailed in Section 3).

**Recommended deployment option:**

a. **Option A (Recommended — Multi-Domain Star Schema):** Expose all 15 `dw.dim_*` tables and 18 `dw.fact_*` tables as thin `rpt.vw_dim_*` and `rpt.vw_fact_*` views, plus `rpt.vw_dim_component` (the 13 raw-material components, a 16th dimension view) and `rpt.vw_bom_standard` for `KPI-SCO-11` BOM comparison. Build **one shared semantic model** (`bi/powerbi/DataForge.pbip`) and publish **either** one tabbed workbook per domain (thin reports connected to the published semantic model) **or** grouped PBIP report pages sharing the same TMDL model in `DataForge.SemanticModel/definition/tables/`.

b. **Option B (Immediate Quick Start — Existing 8 `rpt.*` Views Only):** Connect immediately after running `sql/dw/01` through `09` to build initial prototypes. Note which KPIs require extra views (listed in Section 3.1).

---

## 3. Data Coverage Audit: Existing 8 `rpt.*` Views vs All 51 KPIs

Before building visuals, confirm which KPIs are already covered by `sql/dw/08_create_rpt_views.sql` and which need extra `rpt.*` views.

### 3.1 Gap Matrix

| # | Missing Data in Existing 8 Views | Affected KPIs | Recommended New View in `sql/dw/10_create_pbi_star_views.sql` | Source `DF_DW` / `DF_ERP` Table |
|---|---|---|---|---|
| a | Purchase order header status, PO date, expected date, expedite cost | `KPI-PRO-04`, `KPI-PRO-05`, `KPI-FIN-07` (PO part) | `rpt.vw_fact_purchase_order` | `dw.fact_purchase_order` |
| b | PO line ordered quantities and agreed unit prices | `KPI-PRO-07` (Purchase Price Trend) | `rpt.vw_fact_purchase_order_line` | `dw.fact_purchase_order_line` |
| c | Open PO line commitment value (outside monthly budget rollup) | `KPI-FIN-11` (Committed Spending detail) | `rpt.vw_fact_procure_to_pay` | `dw.fact_procure_to_pay` |
| d | Inventory movement ledger (`SALES_SHIPMENT` exact COGS, unit cost, avg cost after) | `KPI-FIN-02`, `KPI-FIN-03`, `KPI-FIN-04`, `KPI-INV-03`, Drill-through Item History | `rpt.vw_fact_inventory_movement` | `dw.fact_inventory_movement` |
| e | Plant-to-DC stock transfers (transit days, expedite cost) | `KPI-FIN-07` (transfer part), Inventory Transfer page | `rpt.vw_fact_stock_transfer` | `dw.fact_stock_transfer` |
| f | Raw material issued to production orders | `KPI-SCO-11` (Material Consumed per Unit) | `rpt.vw_fact_production_issue` | `dw.fact_production_issue` |
| g | Standard BOM quantity per finished product & component | `KPI-SCO-11` (Actual vs BOM variance) | `rpt.vw_bom_standard` | `DF_ERP.mfg.bom` (joined to `dw.dim_item` current keys) |
| h | Operating expenses by expense category (`SALARIES`, `RENT`, `UTILITIES`, `OTHER`) | `KPI-FIN-05` (category drill-down) | `rpt.vw_fact_operating_expense` | `dw.fact_operating_expense` |
| i | Customer invoices, customer receipts, and supplier payments | `KPI-FIN-14`, `KPI-FIN-15`, DSO, DPO | `rpt.vw_fact_customer_invoice`, `rpt.vw_fact_customer_receipt`, `rpt.vw_fact_supplier_payment` | `dw.fact_customer_invoice`, `dw.fact_customer_receipt`, `dw.fact_supplier_payment` |

### 3.2 Key Naming Rules & Existing Column Verification

Exact values confirmed in `sql/dw/04_load_dimensions.sql`, `sql/dw/06_load_p2p_and_fin_facts.sql`, and `config/` CSVs (use these exact literals in DAX filters and conditional formatting):

| # | Column | Verified Distinct Values |
|---|---|---|
| a | `location_code` | `PLANT` (Canton, OH), `DC_WEST` (Ontario, CA), `DC_CENTRAL` (Dallas, TX), `DC_EAST` (Harrisburg, PA), `DC_SOUTHEAST` (Atlanta, GA) |
| b | `department_name` | `Procurement`, `Warehouse and Inventory`, `Manufacturing`, `Supply Chain and Logistics`, `Sales`, `Finance`, plus `Unknown` |
| c | `expense_category` | `SALARIES`, `RENT`, `UTILITIES`, `OTHER`, plus `UNKNOWN` |
| d | `budget_type` | `OPERATING`, `PURCHASING`, plus `UNKNOWN` on the `-1` row |
| e | `po_status` | `OPEN`, `PARTIALLY_RECEIVED`, `CLOSED`, `CANCELED`, plus `UNKNOWN` |
| f | `movement_type_code` | `OPENING_BALANCE`, `PURCHASE_RECEIPT`, `PRODUCTION_RECEIPT`, `TRANSFER_IN`, `PRODUCTION_ISSUE`, `TRANSFER_OUT`, `SALES_SHIPMENT`, plus `UNKNOWN` |
| g | `match_status` | `MATCHED`, `PRICE_VARIANCE`, `QTY_VARIANCE`, `BOTH_VARIANCE`, `DUPLICATE` |
| h | `reason_code` (`PRODUCTION_DELAY`) | `MATERIAL_SHORTAGE`, `EQUIPMENT_ISSUE` |
| i | `reason_code` (`RECEIPT_REJECTION`) | `DAMAGED`, `WRONG_SPEC`, `LATE_SHIPMENT` |
| j | `reason_code` (key `-1`) | `NONE`: the value on accepted receipts and on-time production orders |
| k | `bucket_name` (`dim_ageing_bucket`) | `Current` (`1`), `1-30 Days` (`2`), `31-60 Days` (`3`), `61-90 Days` (`4`), `90+ Days` (`5`), plus `Unknown` (key `-1`, `sort_order` `99`) |
| l | `delivery_status` | `ON_TIME`, `ADVANCE`, `LATE` |
| m | `segment` | `CONSUMER`, `BUSINESS`, `INSTITUTION`, plus `UNKNOWN` |
| n | `item_class` | `AP`, `AR` |
| o | `region` (`dim_geography`) | `WEST`, `MIDWEST`, `SOUTH`, `NORTHEAST`, plus `UNKNOWN` (upper case) |

---

## 4. Shared Semantic Model Setup (Build Once, Reuse Everywhere)

### 4.1 Task — Create the Star-Schema `rpt` Views in `DF_DW`

**Purpose:** Expose all conformed dimensions, fact tables, and the standard BOM reference cleanly under the `rpt` schema so Power BI imports only from `rpt.*`.

| Field | Value |
|---|---|
| Owner | Supply chain lead |
| Files | `sql/dw/10_create_pbi_star_views.sql` (new) |
| Consumes | a. `dw.dim_*` tables created in `sql/dw/02_create_dimensions.sql`<br>b. `dw.fact_*` tables created in `sql/dw/03_create_facts.sql`<br>c. `DF_ERP.mfg.bom` loaded in `sql/erp/05_load_truth_data.sql` |
| Produces | a. 16 `rpt.vw_dim_*` views (15 pass-through plus `rpt.vw_dim_component`)<br>b. 18 `rpt.vw_fact_*` views<br>c. `rpt.vw_bom_standard` view<br>Total with the 8 original views: 43 = 8 + 16 + 18 + 1 |

#### 4.1.1 Write the dimension and fact pass-through views

Create `sql/dw/10_create_pbi_star_views.sql` using `CREATE OR ALTER VIEW rpt.vw_<name> AS SELECT ... FROM dw.<name>;` with explicit column lists (never `SELECT *`). Include these key rules:

a. `rpt.vw_dim_date` already excludes the `date_key = -1` unknown row (0 rows), so time-intelligence functions (`DATESYTD`, `SAMEPERIODLASTYEAR`) work without blank-date errors. No extra filter is needed in Power Query.

b. In `rpt.vw_dim_date`, confirm `full_date` spans `2009-01-01` through `2020-12-31` continuously with no gaps (required for Power BI **Mark as Date Table**).

c. In `rpt.vw_bom_standard`, expose current `product_item_key`, `component_item_key`, and `quantity_per_unit` from `DF_ERP.mfg.bom` joined to `dw.dim_item` (`is_current = 1`).

d. Keep `rpt.vw_dim_item` and `rpt.vw_dim_supplier` with **both** SCD2 surrogate keys (`item_key`, `supplier_key`) and business keys (`item_code`, `supplier_code`), plus `is_current` and `effective_from`/`effective_to`. Historical facts join on the surrogate key in force at the transaction date.

e. `Dim Item` holds **one row per list-price version** (about 1,200 rows for 104 items; `list_price` is the only SCD2-tracked attribute, from `DF_ERP.ref.item_price_history`). Put `item_code`, `item_name`, `category_name` or `product_department_name` on visuals and slicers, never `item_key`, so all versions of an item roll up together. Show `list_price` only next to a date, or filter `is_current = TRUE` for today's price. `Dim Supplier` has one version per supplier in the current data; versions appear only when a tracked supplier attribute changes in `DF_ERP`.

#### 4.1.2 Verification

a. Run `sql/dw/10_create_pbi_star_views.sql` in SSMS against `DF_DW`. Expected result: zero errors.

b. Run `SELECT name FROM DF_DW.sys.views WHERE schema_id = SCHEMA_ID('rpt') ORDER BY name;` in SSMS. Expected result: 8 original views plus 35 new star/reference views (including `rpt.vw_dim_component`, **43 total**).

c. Run `SELECT MIN(full_date), MAX(full_date), COUNT(*) FROM rpt.vw_dim_date;`. Expected result: `2009-01-01`, `2020-12-31`, `4383` rows (exact continuous day count).

---

### 4.2 Task — Configure the Power BI Desktop PBIP Project and Data Connections

**Purpose:** Set up a git-friendly Power BI Project (`bi/powerbi/`) using Import mode connected to `DF_DW`.

| Field | Value |
|---|---|
| Owner | Finance lead (with supply chain lead skeleton) |
| Files | a. `bi/powerbi/DataForge.pbip`<br>b. `bi/powerbi/DataForge.SemanticModel/definition/tables/` (TMDL text files, one per table; relationships in `definition/relationships.tmdl`)<br>c. `bi/powerbi/DataForge.Report/` (PBIR JSON files)<br>d. `bi/powerbi/theme/dataforge_theme.json` |
| Consumes | a. `rpt.vw_dim_*`, `rpt.vw_fact_*`, and `rpt.vw_bom_standard` from task 4.1 |
| Produces | a. Base Import-mode semantic model with parameters, relationships, date table, and empty measure tables |

#### 4.2.1 Create Power Query Parameters

In Power Query (**Home -> Manage Parameters**), create two text parameters so teammates can switch SQL Server instances without editing queries:

a. `p_ServerName` — default `localhost` (teammates may change to `.\SQLEXPRESS` or their named instance).

b. `p_DatabaseName` — default `DF_DW`.

Use `Sql.Database(p_ServerName, p_DatabaseName)` in every query.

#### 4.2.2 Mark `Dim Date` and Sort Columns

a. Load `Dim Date` (`rpt.vw_dim_date`) as is. The view already excludes `date_key = -1` and spans `2009-01-01` through `2020-12-31`.

b. Right-click `Dim Date` -> **Mark as date table** -> select `full_date`.

c. Configure **Sort by Column** on every label column:
   - `month_name` sorted by `month`
   - `quarter_name` sorted by `quarter`
   - `day_name` sorted by `day_of_week`
   - `year_month` sorted by `year_month` (text `YYYY-MM` sorts chronologically)
   - `Dim Ageing Bucket[bucket_name]` sorted by `sort_order`

d. Create a **Date Hierarchy** inside `Dim Date`:
   - `Year` (`year`) -> `Quarter` (`quarter_name`) -> `Month` (`month_name`) -> `Date` (`full_date`)

e. Create an **Item Hierarchy** inside `Dim Item`:
   - `Department` (`product_department_name`) -> `Category` (`category_name`) -> `Item` (`item_name`)

f. Create a **Geography Hierarchy** inside `Dim Geography`:
   - `Region` (`region`) -> `State` (`state_name`)

g. Create a **Location Hierarchy** inside `Dim Location`:
   - `Location Type` (`location_type`) -> `Region` (`region`) -> `Location` (`location_code`)

h. Hide all surrogate key columns (`*_key`), `*_id` columns, and numeric columns summed via DAX measures (`net_amount`, `closing_value`, etc.) from Report View once base measures exist, so users always pick governed measures.

#### 4.2.3 Configure Star-Schema Relationships (Active vs Inactive Role-Playing)

All relationships are **Many-to-One (`*:1`)**, **Single cross-filter direction** (from Dimension to Fact). **Never** enable bidirectional filtering globally. Use `USERELATIONSHIP()` inside DAX for inactive dates and dual-role keys.

| # | Fact Table | Active Date Relationship | Inactive Date Relationships | Other Active Dimensions | Inactive / Role-Playing Dimensions |
|---|---|---|---|---|---|
| a | `Fact Sales Order Line` | `ship_date_key` | `order_date_key` | `Item`, `Customer`, `Geography`, `Location` (`ship_from`), `Ship Mode`, `Order Profile` | — |
| b | `Fact Shipment` | `ship_date_key` | `order_date_key` | `Customer`, `Geography`, `Location` (`ship_from`), `Ship Mode`, `Order Profile` | — |
| c | `Fact Customer Invoice` | `invoice_date_key` | `due_date_key` | `Customer`, `Geography` | — |
| d | `Fact Customer Receipt` | `receipt_date_key` | — | `Customer`, `Geography` | — |
| e | `Fact Purchase Order` | `po_date_key` | `expected_date_key` | `Supplier`, `Location`, `Purchase Profile` | — |
| f | `Fact Purchase Order Line` | `po_date_key` | — | `Supplier`, `Item`, `Location`, `Purchase Profile` | — |
| g | `Fact Procure To Pay` | `po_date_key` | — | `Supplier`, `Item`, `Location`, `Purchase Profile` | — |
| h | `Fact Goods Receipt Line` | `receipt_date_key` | — | `Supplier`, `Item`, `Location`, `Reason Code` | — |
| i | `Fact Supplier Invoice Line` | `invoice_date_key` | — | `Supplier`, `Item`, `Location` | — |
| j | `Fact Supplier Payment` | `payment_date_key` | — | `Supplier` | — |
| k | `Fact Inventory Movement` | `movement_date_key` | — | `Item`, `Location`, `Movement Type` | — |
| l | `Fact Inventory Daily` | `date_key` | — | `Item`, `Location` | — |
| m | `Fact Stock Transfer` | `ship_date_key` | `receipt_date_key` | `Item`, `Location` (`to_location_key`) | `Location` (`from_location_key`) |
| n | `Fact Production Order` | `completion_date_key` | `planned_start_date_key` (delay measures `KPI-SCO-09`, `KPI-SCO-10` and `KPI-EXE-05` are defined by planned start, so they must use `USERELATIONSHIP` on it) | `Item`, `Location`, `Reason Code`, `Supplier` (`delay_supplier_key`) | — |
| o | `Fact Production Issue` | `issue_date_key` | — | `Item` (`product_item_key`), `Dim Component` (`component_item_key`, from `rpt.vw_dim_component`, 13 rows), `Location` | — |
| p | `Fact Open Item Monthly` | `month_end_date_key` | — | `Supplier`, `Customer`, `Geography`, `Ageing Bucket` | — |
| q | `Fact Budget` | `budget_date_key` | — | `Department`, `Budget Type` | — |
| r | `Fact Operating Expense` | `expense_date_key` | — | `Department`, `Expense Category` | — |
| s | `Ref BOM Standard` | — | — | `Item` (`product_item_key`), `Dim Component` (`component_item_key`) | — |

Rows o and s use a separate, active `Dim Component` instead of an inactive `Dim Item` role, so product and component can sit on one visual.

#### 4.2.4 Organize Dedicated Measure Tables & Display Folders

Create 6 empty measure tables using `Enter Data` (delete the placeholder column after adding the first measure) and move every measure into a numbered display folder:

| # | Measure Table | Display Folders |
|---|---|---|
| a | `_Measures_Executive` | `01 Scorecard`, `02 Indexed Trends`, `03 Risk & Health` |
| b | `Measures_Finance` (as built; see [02_finance_dashboard_plan.md](02_finance_dashboard_plan.md) §8) | `01 Revenue & Margin`, `02 Costs & Net Profit`, `03 Budget & Variance`, `04 AR AP Ageing`, `05 Cash Flow & Cycle` |
| c | `_Measures_Procurement` | `01 Spend`, `02 PO Pipeline`, `03 Delivery & Quality`, `04 Price & PPV`, `05 Three-Way Match`, `06 Supplier Score` |
| d | `_Measures_Inventory` | `01 Stock Balance`, `02 Turnover`, `03 Stockouts & ROP`, `04 Slow-Moving`, `05 Transfers`, `06 Movements` |
| e | `_Measures_SupplyChain` | `01 Fulfillment`, `02 Delivery & OTIF`, `03 Freight`, `04 Demand & Mix` |
| f | `_Measures_Manufacturing` | `01 Attainment & Output`, `02 Yield & Scrap`, `03 Delays & Supplier Impact`, `04 Material vs BOM` |

#### 4.2.5 Create One Shared Calculation Group (`Time Intelligence`)

Using **Tabular Editor 2/3** (or Power BI Desktop's built-in **Model Explorer -> Calculation Groups**), create one Calculation Group named `CG Time Intelligence` with precedence `10`:

| # | Calculation Item | DAX Expression |
|---|---|---|
| a | `Current` | `SELECTEDMEASURE()` |
| b | `MTD` | `TOTALMTD(SELECTEDMEASURE(), 'Dim Date'[full_date])` |
| c | `QTD` | `TOTALQTD(SELECTEDMEASURE(), 'Dim Date'[full_date])` |
| d | `YTD` | `TOTALYTD(SELECTEDMEASURE(), 'Dim Date'[full_date])` |
| e | `PY` | `CALCULATE(SELECTEDMEASURE(), SAMEPERIODLASTYEAR('Dim Date'[full_date]))` |
| f | `YoY Abs` | `SELECTEDMEASURE() - CALCULATE(SELECTEDMEASURE(), SAMEPERIODLASTYEAR('Dim Date'[full_date]))` |
| g | `YoY %` | `DIVIDE(SELECTEDMEASURE() - CALCULATE(SELECTEDMEASURE(), SAMEPERIODLASTYEAR('Dim Date'[full_date])), ABS(CALCULATE(SELECTEDMEASURE(), SAMEPERIODLASTYEAR('Dim Date'[full_date]))))` (Format: `0.0%`) |
| h | `R12M` | `CALCULATE(SELECTEDMEASURE(), DATESINPERIOD('Dim Date'[full_date], MAX('Dim Date'[full_date]), -12, MONTH))` |

**Constraint:** Do **not** apply `MTD`/`QTD`/`YTD`/`R12M` blindly to semi-additive inventory balance measures (`closing_value`, `closing_quantity`); keep `Current` / `PY` / `YoY %` on snapshot views, or guard via `NOT(ISSELECTEDMEASURE([Inventory Value], [Inventory Qty on Hand]))` inside the calculation items.

#### 4.2.6 Configure Row-Level Security (RLS) Roles

Create three RLS roles under **Modeling -> Manage roles** (test with **View as**):

| # | Role Name | Table Filtered | DAX Filter Expression | Purpose |
|---|---|---|---|---|
| a | `Executive_All` | None | (Unrestricted) | Full visibility for executives and finance lead |
| b | `Region_Manager` | `Dim Geography` | `[region] = "WEST"` (clone per region: `WEST`, `MIDWEST`, `SOUTH`, `NORTHEAST`, or dynamic via `USERPRINCIPALNAME()`) | Restricts sales, shipments, freight, and AR views to one US region. AP open items have `geography_key = -1`, so this role hides AP |
| c | `Location_Manager` | `Dim Location` | `[location_code] = "DC_WEST"` (parameterized by location role) | Restricts inventory, POs, receipts, and production views to one DC or `PLANT` |

Also create the calculated table **`Model Constants`** (**Modeling -> New table**). It is evaluated at refresh, outside RLS, so `[Is Company Scope]` (Finance plan §3.2) can detect a restricted role and blank `[Net Profit]` instead of subtracting company-wide OpEx and expedite cost from one region's revenue:

```dax
Model Constants =
ROW (
    "Geography Rows", COUNTROWS ( 'Dim Geography' ),
    "Location Rows",  COUNTROWS ( 'Dim Location' )
)
```

#### 4.2.7 Verification

a. Refresh all tables in Power BI Desktop. Expected result: zero load errors; `Fact Inventory Daily` loads approximately 1.47 million rows; `Fact Sales Order Line` loads 733,982 rows.

b. Open **Model View** and verify zero bidirectional (`<->`) relationships and zero ambiguous dotted paths.

c. Test `Executive_All` and `Region_Manager` via **Modeling -> View as**. Expected result: `Region_Manager` restricts Revenue and Shipments solely to the filtered region, `[COGS]` and `[Gross Profit]` follow the region, and `[Net Profit]` is BLANK (use `[Contribution Margin]`).

---

## 5. Shared Visual Design System & Layout Standards

Use one consistent JSON theme (`bi/powerbi/theme/dataforge_theme.json`) across all 32 visible pages so the suite feels like one unified enterprise product.

### 5.1 Color Palette (Colorblind-Safe Corporate Theme)

| # | Role | Hex Code | Usage |
|---|---|---|---|
| a | Primary Brand (Deep Navy) | `#1B365D` | Header bar, primary series (Actual / Revenue / Current Year), active tab |
| b | Secondary Accent (Steel Teal) | `#008080` | Secondary series (Output / Quantity / Benchmark), positive accent |
| c | Comparison Slate | `#6C7A89` | Prior Year (PY), Budget, Scheduled, Baseline |
| d | Favorable / Good (Emerald) | `#2E7D32` | On-time, Matched, Under budget, Positive margin variance |
| e | Warning / Watch (Amber) | `#D97706` | Approaching threshold, Partial receipt, `31-60 Days`, Price variance |
| f | Unfavorable / Risk (Crimson) | `#B91C1C` | Late, Stockout, Duplicate invoice, Over budget, `90+ Days`, Fraud/Canceled |
| g | Page Canvas Background | `#F4F6F9` | Subtle cool-gray canvas so white cards pop |
| h | Card / Visual Background | `#FFFFFF` | Rounded `8px` radius, `1px` border `#E2E8F0`, light shadow off |
| i | Primary Text | `#1E293B` | Titles, KPI numbers |
| j | Muted Label Text | `#64748B` | Subtitles, axis labels, footers |

### 5.2 Standard Page Grid (`1280 x 720` px, 16:9)

| # | Zone | Position & Size | Contents |
|---|---|---|---|
| a | Top Header Bar | `x=0, y=0, w=1280, h=56` | Logo mark (`DataForge`), dynamic page title + active filter summary, last refresh date, Navigation Menu button |
| b | Left Slim Nav Rail | `x=0, y=56, w=64, h=636` | Icon buttons linking pages within the domain + Home button back to Executive Overview |
| c | Collapsible Filter Drawer | Bookmark overlay (`x=64, y=56, w=260, h=636`) | Year/Month, Region, Category, Location, Supplier slicers + "Reset Filters" bookmark button (keeps canvas uncluttered!). A Supplier slicer next to `[Net Profit]` is safe only once the Finance plan's `[Is Company Scope]` also checks `Dim Supplier`, `Dim Purchase Profile` and `Dim Expense Category` |
| d | KPI Card Strip | `x=80, y=72, w=1184, h=96` | 4 to 6 New Card visuals (`Value`, `YoY %` or `vs PY`, mini SVG sparkline or reference label) |
| e | Main Visual Canvas | `x=80, y=180, w=1184, h=504` | Max 4 to 5 focused visuals per page (2x2 grid or 1 hero chart + 2 supporting charts + 1 matrix/table) |
| f | Footer Bar | `x=0, y=692, w=1280, h=28` | Data note: `"Synthetic US sporting-goods dataset (2010-2019, seed 20100101). Calibrated to DataCo structure. No external macro events."` |

### 5.3 Default Report-Level Filters

On every report, add the report-level filter **`'Dim Date'[is_operating_period] = "2010-2019 Operating"`**. `Dim Date` runs from 2009-01-01 to 2020-12-31, but the facts end at 2019-12-31; without this filter, month-end snapshot measures go blank on the trailing 2020 dates.

Set a default slicer selection of **`2019`** (or `2010-2019` trend with a Year slicer defaulting to `2019` on snapshot/ageing pages and `All` on 10-year trend pages). Clearly show the selected period in a dynamic header subtitle measure:

```dax
Page Subtitle Filter Context =
VAR _MinDate = MIN ( 'Dim Date'[full_date] )
VAR _MaxDate = MAX ( 'Dim Date'[full_date] )
VAR _Regions =
    IF (
        ISFILTERED ( 'Dim Geography'[region] ),
        CONCATENATEX ( VALUES ( 'Dim Geography'[region] ), 'Dim Geography'[region], ", " ),
        "All Regions"
    )
RETURN
    "Period: " & FORMAT ( _MinDate, "MMM YYYY" ) & " to " & FORMAT ( _MaxDate, "MMM YYYY" )
        & "  |  Region: " & _Regions
```

---

## 6. Advanced Power BI Features Matrix

Every feature below is assigned to specific dashboards so the suite demonstrates real-world, moderate-to-advanced Power BI engineering without gimmicks.

| # | Power BI Feature | Definition / Value | Where Implemented |
|---|---|---|---|
| a | **Drill-Down Hierarchies** | Click through nested levels inside one visual (`Year -> Qtr -> Month -> Date`, `Dept -> Category -> Item`, `Region -> State`). | All 6 domains |
| b | **Cross-Report / Page Drill-Through** | Right-click a supplier, item, order, or production run to jump to a hidden detail page preserving filter context. | Finance (1), Procurement (2), Inventory (1), Supply Chain (1), Manufacturing (1) |
| c | **Custom Report-Page Tooltips** | Rich `320 x 240` mini-dashboards (sparkline + breakdown + status) appearing on hover. | All 6 domains (1 dedicated tooltip page each) |
| d | **Field Parameters** | Let users dynamically swap chart axes (`Region` / `Segment` / `Category`) or metrics (`Revenue` / `Gross Profit` / `Units`) with one click. | Executive, Finance, Procurement, Supply Chain |
| e | **Calculation Groups** | Reusable `MTD / QTD / YTD / PY / YoY / R12M` modifier across dozens of base measures with zero measure bloat. | Global (`CG Time Intelligence`) |
| f | **Bookmarks & Selection Pane** | Collapsible filter drawer, **Reset Filters** button, and chart-vs-table toggle views. | All 6 domains (filter drawer + visual toggles) |
| g | **What-If Numeric Parameters** | Interactive sliders for scenario testing (Margin/Discount sensitivity, Supplier composite score weights, Reorder safety buffer days). | Finance, Procurement, Inventory |
| h | **Dynamic Titles & Conditional Formatting** | DAX-driven titles, icon/color rules (`#2E7D32`/`#D97706`/`#B91C1C`), data bars, and background heatmaps. | All 6 domains |
| i | **Inline SVG Sparklines & Progress Bars** | Render crisp 12-month SVG trendlines or bullet bars inside Matrix/Table rows via Data Category = `Image URL`. | Executive, Procurement, Inventory |
| j | **AI Visuals (Decomposition Tree & Key Influencers)** | Interactive root-cause breakdown of Margin, Late Deliveries, and Scrap without writing extra pages. | Executive, Supply Chain, Manufacturing |
| k | **Dynamic Pareto (80/20) & ABC Classification** | Cumulative share DAX measures and ABC tier tagging (`A`: <=80%, `B`: 80-95%, `C`: >95%). | Procurement, Inventory, Supply Chain |
| l | **Semi-Additive Balance Measures** | Correct closing-balance DAX (`LASTNONBLANK` / `MAX(date_key)`) so stock and open AR/AP are never summed across dates. | Executive, Finance, Inventory |
| m | **Row-Level Security (RLS)** | Role-based filtering by Region (`Dim Geography`) and Location (`Dim Location`). | Global (`Executive_All`, `Region_Manager`, `Location_Manager`) |
| n | **Performance Analyzer & DAX Studio** | Verify every page renders under 2 seconds cold / 1 second warm and formula-engine overhead stays low. | Gate review (Section 7) |

---

## 7. Build Order, Performance Pass, and SQL Tie-Out Gate

### 7.1 Recommended Build Sequence

a. **Sprint 1 (Foundation):** Run `sql/dw/10_create_pbi_star_views.sql` -> Build `DataForge.pbip` semantic model, relationships, `Dim Date`, `CG Time Intelligence`, RLS roles, and theme JSON.

b. **Sprint 2 (Core Operational & Finance Pages):** Build **Finance (02)** and **Procurement (03)** in parallel (different measure tables and page folders).

c. **Sprint 3 (Supply Chain, Inventory & Manufacturing):** Build **Inventory (04)**, **Supply Chain (05)**, and **Manufacturing (06)** including cross-domain drill-through targets.

d. **Sprint 4 (Executive Integration & QA):** Build **Executive Overview (01)** reusing existing domain measures -> Run SQL tie-out checks and Performance Analyzer pass -> Capture screenshots and walkthrough.

### 7.2 Mandatory SQL Tie-Out Verification

Every domain plan closes with a **Verification** table checking 3 sample months (`2014-06`, `2017-11`, `2019-12`) against direct T-SQL queries on `DF_DW`. Start from `sql/dw/09_reconciliation_checks.sql`:

a. Financial reconciliation diffs (`Revenue`, `COGS`, `Supplier Spend`, `Inventory Ending Value 2019-12-31`, `Operating Expenses`) must equal **`0.00`**. Supplier Spend (`KPI-PRO-01`) excludes duplicate invoice lines (`match_status = 'DUPLICATE'`), but script `09` compares the total that includes them. So the dashboard total (`243,917,186.29`) must equal the `09` figure (`245,041,508.63`) minus `1,124,322.34`, or equal this query:

```sql
SELECT SUM(line_amount) AS supplier_spend
FROM DF_DW.rpt.vw_fact_supplier_invoice_line
WHERE match_status <> 'DUPLICATE';
```

b. Gross Profit Margin across every product department and year must remain between **`33.9%` and `46.5%`**.

c. Every visible page must render in **under 2.0 seconds** in **Performance Analyzer** (`View -> Performance Analyzer -> Start recording -> Refresh visuals`).

d. Run **DAX Studio -> View Metrics** (VertiPaq Analyzer) to confirm total `.pbix` / model memory footprint stays well under 300 MB and no high-cardinality text column sits inside a fact table (`Fact Inventory Daily` holds numeric keys and metrics only).

---

## 8. Excluded from Phase 3 (Handled Later)

a. **Azure Data Factory / Snowflake DirectQuery or Hybrid tables:** deferred to **Phase 4**.

b. **ML forecast overlays (demand forecasting, churn, anomaly detection scores):** deferred to **Phase 5** (`data/feature/`).

c. **General Ledger trial balance & month-end close / tax / depreciation:** out of scope per `business_requirements.md`.

d. **External KPI targets:** no arbitrary targets are invented; dashboards compare actuals against prior year (`PY`), rolling averages, and generated budgets (`fact_budget`).
