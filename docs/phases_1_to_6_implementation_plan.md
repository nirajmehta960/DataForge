# DataForge: Detailed Implementation Plan (Phases 1 to 3)

| Version | Status | Date | Scope |
|---|---|---|---|
| 1.0 | Active master execution plan | 2026-12-21 | Phases 1 to 3 (`2010-01-01` to `2019-12-31`, SQL Server 2022 + SSMS + Power BI Desktop) |

**Purpose:**

a. Consolidate the full end-to-end execution specification for **Phases 1 through 3** of **DataForge** into one actionable document referencing every verified SQL script, data dictionary, and Power BI dashboard plan.

b. Record exact completion status for work already built (Phases 1 and 2, plus the Phase 3 SQL scripts) and exact literal commands for every remaining action (Windows SQL Server deployment, `DF_DW` reconciliation, Power BI Desktop build, RLS, performance pass, and SQL tie-outs).

c. Lock the team's pragmatic delivery path: load clean `data/processed/truth/` into `DF_ERP` -> `DF_DW` -> `rpt.*` star-schema views -> Power BI Desktop first; defer dirty-extract (`DQ01`-`DQ17`) ETL to **Phase 4 (Azure Data Factory + Snowflake)** and AI/ML feature engineering to **Phase 5**.

Sections labelled **Task** require action. Every other section is reference.

---

## 1. Build Index and Current Status

| # | Phase | Focus | Owner Role | Current Status | Primary Deliverables / Links |
|---|---|---|---|---|---|
| a | **Phase 1** | Requirements & KPI Dictionary | Procurement lead | Drafted & synced; pending sign-off | [business_requirements.md](requirements/business_requirements.md) v2.1, [data_dictionary_and_source_mapping.md](requirements/data_dictionary_and_source_mapping.md) v2.2, [kpi_dictionary.csv](requirements/kpi_dictionary.csv) (51 KPIs), [synthetic_data_plan.md](data/synthetic_data_plan.md) v0.3 |
| b | **Phase 1** | ERP Data Model (`DF_ERP`, OLTP) | Finance lead | Verified & scripted; pending SSMS run | [erp_data_model.md](data-model/erp_data_model.md) v0.2, [oltp_data_dictionary.md](data-model/oltp_data_dictionary.md), `sql/erp/01`-`05` |
| c | **Phase 2** | Dimensional Model (`DF_DW`, OLAP) | Procurement lead | Verified & scripted; pending SSMS run | [dimensional_model.md](dimensional/dimensional_model.md) v0.2, [olap_data_dictionary.md](dimensional/olap_data_dictionary.md), `sql/dw/01`-`04`, `08`, `10` |
| d | **Phase 2** | Synthetic Data Generator (`dfgen`) | Supply chain lead | Complete, tested, deterministic | `src/dfgen/`, `config/`, `tests/` (106 passed), `data/raw/extracts/`, `data/processed/` |
| e | **Phase 3** | Data Warehouse Deployment (`DF_ERP` -> `DF_DW`) | Finance lead & Supply chain lead | SQL scripts built, executed and reconciled on a local SQL Server (2026-12-21: all 16 scripts ran, every `09` diff `0.00`, reload idempotent); team deployment pending | `sql/erp/01`-`05`, `sql/dw/01`-`10`, `sql/dw/key_business_queries.sql` |
| f | **Phase 3** | Power BI Desktop Suite (6 domains, 32 pages) | Finance lead (all build domain pages) | Plans written; build next | [Power BI/README.md](../Power%20BI/README.md), plans `01`-`06` |

## 2. End-to-End Architecture Flow (Phases 1 to 3)

```mermaid
flowchart LR
    P1["Phase 1: Requirements + 51 KPIs"] --> P2["Phase 1: DF_ERP OLTP (33 tables, 51 FKs)"]
    P1 --> P4["Phase 2: dfgen (2010-2019, seed 20100101)"]
    P2 --> P3["Phase 2: DF_DW OLAP (15 dims, 18 facts)"]
    P4 --> TRUTH["data/processed/truth/ (33 clean CSVs)"]
    P4 -. "deferred to Phase 4 (ADF + Snowflake)" .-> RAW["data/raw/extracts/ (33 dirty CSVs)"]
    TRUTH --> ERP["Phase 3A: DF_ERP in SQL Server 2022"]
    ERP --> DW["Phase 3B: DF_DW via sql/dw/01-10"]
    DW --> RPT["43 rpt.* views (use 35 star views)"]
    RPT --> PBI["Phase 3C: Power BI Desktop (6 dashboards, 32 pages)"]
```

**Why SSIS and Docker are excluded:** All work through Phase 3 runs directly on **Windows SQL Server 2022 Developer Edition + SSMS + Power BI Desktop** with clean `.sql` scripts and Git-friendly **PBIP (TMDL + PBIR)** files. Heavy dirty-data orchestration (`DQ01`-`DQ17`) moves to **Azure Data Factory + Snowflake** in Phase 4 so SQL logic stays portable and merge conflicts stay minimal.

---

## 3. Task — Phase 1 Gate: Finalize Requirements and KPI Sign-Off

**Purpose:** Confirm team sign-off on the `2010-2019` scope, all 51 KPI definitions, and default three-way-match tolerances before freezing downstream SQL and Power BI definitions.

| Field | Value |
|---|---|
| Owner | Procurement lead (finance lead and supply chain lead co-sign) |
| Files | a. `docs/requirements/business_requirements.md`<br>b. `docs/requirements/data_dictionary_and_source_mapping.md`<br>c. `docs/requirements/kpi_dictionary.csv`<br>d. `docs/data/synthetic_data_plan.md` |
| Consumes | a. `docs/data/dataco_calibration_profile.md` (Phase 1 baseline) |
| Produces | a. Frozen requirements baseline (51 KPIs, no macro events, no KPI targets)<br>b. Approved three-way-match tolerance rule (`0` units quantity, `1%` price) |

### 3.1 Review Scope Boundaries

a. Operating date window is **`2010-01-01` to `2019-12-31`** (120 months, opening stock dated `2009-12-31`, trailing late rows in early `2020-01`).

b. Macro events (COVID-19, tariffs, supply shocks, external FRED/BLS price downloads) are excluded; price drift uses offline synthetic annual drift (`~2.0%-2.5%/yr`).

c. Three business processes are in scope: **procure-to-pay**, **inventory-to-operations**, and **order-to-cash**. No general ledger, month-end close, tax, or depreciation.

d. No invented KPI targets: dashboards compare actuals against prior year (`PY`), rolling averages, and generated budgets (`fin.budget`).

### 3.2 Verification

a. Run `python3 -c "import csv; r=list(csv.DictReader(open('docs/requirements/kpi_dictionary.csv'))); print('KPI count:', len(r))"` from repo root. Expected result: `KPI count: 51`.

b. Confirm all three domain leads sign off on [kpi_dictionary.csv](requirements/kpi_dictionary.csv) and `etl.match_tolerance` defaults (`0.000` qty, `0.0100` price).

---

## 4. Task — Phase 1: Review and Freeze the OLTP Model (`DF_ERP`)

**Purpose:** Confirm the normalized 33-table operational schema (`DF_ERP`) matches every business rule and physical DDL script before loading data on Windows.

| Field | Value |
|---|---|
| Owner | Finance lead |
| Files | a. `docs/data-model/erp_data_model.md`<br>b. `docs/data-model/oltp_data_dictionary.md`<br>c. `docs/data-model/diagrams/erp_data_model.drawio`<br>d. `sql/erp/01_create_database_and_schemas.sql` through `05_load_truth_data.sql` |
| Consumes | a. Approved requirements and source mapping from task 3 |
| Produces | a. Verified OLTP DDL suite covering 6 schemas (`ref`, `[proc]`, `inv`, `mfg`, `sales`, `fin`), 33 tables, 51 FKs, 18 `CHECK` constraints, and 12 indexes |

### 4.1 Key Design Rules to Preserve

a. **Provenance:** every table carries `source_system`, `source_record_id`, `created_at`, and `modified_at` (`NOT NULL`).

b. **Privacy:** customer names, emails, passwords, and street addresses never enter `DF_ERP`.

c. **Costing & Revenue:** inventory uses moving weighted average cost per item per location (`inv.inventory_transaction.average_cost_after`); revenue is recognised strictly at customer shipment (`sales.shipment`).

### 4.2 Verification

a. Open [oltp_data_dictionary.md](data-model/oltp_data_dictionary.md) and confirm `33` tables, `51` FKs, `18` `CHECK` constraints, and `12` indexes match `sql/erp/02`-`04`.

b. Confirm `sql/erp/05_load_truth_data.sql` references all 33 CSV filenames under `data\processed\truth\` with `CODEPAGE = '65001'`, `ROWTERMINATOR = '0x0a'`, and `KEEPNULLS`.

---

## 5. Task — Phase 2: Review and Freeze the OLAP Star Schema (`DF_DW`)

**Purpose:** Confirm the analytical star-schema warehouse (`DF_DW`) covers all 51 KPIs and exposes clean read-only `rpt.*` views for Power BI.

| Field | Value |
|---|---|
| Owner | Procurement lead |
| Files | a. `docs/dimensional/dimensional_model.md`<br>b. `docs/dimensional/olap_data_dictionary.md`<br>c. `sql/dw/01_create_dw_database_and_schemas.sql` through `10_create_pbi_star_views.sql` |
| Consumes | a. `DF_ERP` table structure from task 4<br>b. `docs/requirements/kpi_dictionary.csv` from task 3 |
| Produces | a. 2 `etl.*` control tables (`etl.match_tolerance`, `etl.load_run`)<br>b. 15 conformed dimensions (all seeded with `-1` unknown row)<br>c. 18 fact tables (81 inline FKs, 3 explicit fact indexes)<br>d. 43 `rpt.*` views (8 flat views + 35 Power BI star-schema/reference views) |

### 5.1 Key Modeling Rules to Preserve

a. **Unknown member `-1`:** every `dw.dim_*` table contains surrogate key `-1` so missing references never drop fact rows.

b. **SCD Type 2:** `dw.dim_item` and `dw.dim_supplier` track `effective_from`, `effective_to`, and `is_current`. All other dimensions are `SCD1` or `Static`.

c. **Role-playing keys:** `fact_sales_order_line`/`fact_shipment` carry both `order_date_key` and `ship_date_key`; `fact_stock_transfer` carries `from_location_key` and `to_location_key`; `fact_production_issue` and `rpt.vw_bom_standard` carry `product_item_key` and `component_item_key`.

d. **Semi-additive balances:** `fact_inventory_daily` (`closing_quantity`, `closing_value`) and `fact_open_item_monthly` (`open_amount`) represent point-in-time balances and must never be summed across dates.

e. **Snowflake portability:** all `rpt.*` views use explicit column lists and standard SQL types with no SQL Server-only tricks.

### 5.2 Verification

a. Review [olap_data_dictionary.md](dimensional/olap_data_dictionary.md) and confirm `2` `etl.*` tables, `15` dimensions, `18` facts, `81` FKs, and `43` `rpt.*` views match `sql/dw/01`-`03`, `08`, and `10`.

---

## 6. Task — Phase 2: Generate and Validate Synthetic Data Locally (`dfgen`)

**Purpose:** Ensure every teammate generates the exact same deterministic `2010-2019` CSV dataset locally using seed `20100101`.

| Field | Value |
|---|---|
| Owner | Supply chain lead (every teammate runs locally) |
| Files | a. `src/dfgen/`, `config/`, `tests/`<br>b. Generated (git-ignored): `data/raw/extracts/`, `data/processed/truth/`, `data/processed/manifest.json`, `data/processed/validation_report.json` |
| Consumes | a. `pyproject.toml`, `uv.lock`, and `config/` YAML/CSV inputs |
| Produces | a. 33 clean CSVs in `data/processed/truth/` (~289 MB)<br>b. 33 dirty/reference CSVs in `data/raw/extracts/` (~198 MB, reserved for Phase 4)<br>c. `data/processed/dq_issue_log.csv`, `manifest.json`, `validation_report.json` |

### 6.1 Run Environment Sync, Generation, and Checks

```bash
uv sync
uv run dfgen generate --profile full --out data
uv run dfgen validate --path data --profile full
uv run ruff check .
uv run ruff format --check .
uv run pytest
```

### 6.2 Optional Determinism Check

```bash
# Confirm identical SHA-256 checksums across two full runs (use C:\temp on Windows)
uv run dfgen generate --profile full --out /tmp/dfgen_check
uv run dfgen compare data/processed/manifest.json /tmp/dfgen_check/processed/manifest.json
```

### 6.3 Verification

a. `uv run dfgen validate --path data --profile full` passes **12 of 12 `CRITICAL`** checks and **6 of 7 `WARNING`** checks (gross margin `33.9%`-`46.5%`, late share `10.1%`, rejection share `1.49%`, split share `14.0%`, max state gap `0.19%`; `balance` reports `0` empty months, `1` of `11,040` product-months under 10 lines, max product revenue share `4.7%`).

b. `uv run pytest` passes (`106 passed`); `uv run ruff check .` and `uv run ruff format --check .` pass cleanly.

c. `uv run dfgen compare` prints `identical` (exit code `0`).

---

## 7. Task — Phase 3: Deploy `DF_ERP` and `DF_DW` on Windows SQL Server 2022

**Purpose:** Execute all OLTP (`sql/erp/01`-`05`) and OLAP (`sql/dw/01`-`10`) scripts on Windows SQL Server 2022, verify exact row counts, and pass every reconciliation check before starting Power BI.

| Field | Value |
|---|---|
| Owner | Finance lead & Supply chain lead (run on Windows PC / team VMs) |
| Files | a. `sql/erp/01_create_database_and_schemas.sql` to `05_load_truth_data.sql`<br>b. `sql/dw/01_create_dw_database_and_schemas.sql` to `10_create_pbi_star_views.sql`<br>c. `sql/dw/key_business_queries.sql` (ad-hoc monitoring) |
| Consumes | a. `data/processed/truth/*.csv` from task 6<br>b. Windows SQL Server 2022 Developer Edition and SSMS |
| Produces | a. Populated `DF_ERP` (33 tables)<br>b. Populated `DF_DW` (15 dims, 18 facts, ~1.47M `fact_inventory_daily` rows)<br>c. 43 `rpt.*` views ready for Power BI Desktop |

### 7.1 Execute `DF_ERP` Build and Bulk Load (Windows PowerShell)

Run from the root of the cloned `DataForge` repository (use `NT Service\MSSQL$SQLEXPRESS` if running Express):

```powershell
$Server = "localhost"
$Repo   = (Get-Location).Path

icacls "$Repo\data" /grant "NT Service\MSSQLSERVER:(OI)(CI)RX" /T

sqlcmd -S $Server -E -b -C -i "sql\erp\01_create_database_and_schemas.sql"
sqlcmd -S $Server -E -b -C -i "sql\erp\02_create_tables.sql"
sqlcmd -S $Server -E -b -C -i "sql\erp\03_create_foreign_keys_and_indexes.sql"
sqlcmd -S $Server -E -b -C -i "sql\erp\04_check_constraints.sql"

$LoadSql = "$env:TEMP\05_load_truth_data_local.sql"
(Get-Content "sql\erp\05_load_truth_data.sql") -replace "C:\\PATH_TO_REPO", $Repo | Set-Content $LoadSql -Encoding UTF8
sqlcmd -S $Server -E -b -C -i $LoadSql
Remove-Item $LoadSql
```

*(`-C` trusts the local self-signed certificate; `sqlcmd` with ODBC Driver 18 refuses to connect without it on a default install. Alternatively, run each file in SSMS with `F5`: in `05_load_truth_data.sql` edit the one `EDIT THIS` line (`@repo`) to your clone folder first. The load checks every file is readable before changing anything, can be re-run, and ends with `untrusted_constraints_expect_0` = `0`.)*

### 7.2 Execute `DF_DW` Build, Load, Views, and Reconciliation (Windows PowerShell)

```powershell
$Server = "localhost"

sqlcmd -S $Server -E -b -C -i "sql\dw\01_create_dw_database_and_schemas.sql"
sqlcmd -S $Server -E -b -C -i "sql\dw\02_create_dimensions.sql"
sqlcmd -S $Server -E -b -C -i "sql\dw\03_create_facts.sql"
sqlcmd -S $Server -E -b -C -i "sql\dw\04_load_dimensions.sql"
sqlcmd -S $Server -E -b -C -i "sql\dw\05_load_o2c_and_inv_facts.sql"
sqlcmd -S $Server -E -b -C -i "sql\dw\06_load_p2p_and_fin_facts.sql"
sqlcmd -S $Server -E -b -C -i "sql\dw\07_load_mfg_and_snapshot_facts.sql"
sqlcmd -S $Server -E -b -C -i "sql\dw\08_create_rpt_views.sql"
sqlcmd -S $Server -E -b -C -i "sql\dw\09_reconciliation_checks.sql"
sqlcmd -S $Server -E -b -C -i "sql\dw\10_create_pbi_star_views.sql"
```

### 7.3 Smoke-Test Analytical Queries

Open `sql\dw\key_business_queries.sql` in SSMS and execute Sections 1 to 7 selectively to inspect real trends across P&L, procurement spend, three-way-match exceptions, stockouts, OTIF, and supplier-to-plant delays.

### 7.4 Verification (Phase 3 SQL Server Gate)

a. Compare the final `COUNT(*)` query from `05_load_truth_data.sql` against [oltp_data_dictionary.md](data-model/oltp_data_dictionary.md) Section 1.1 (`sales_order_line` = `733,982`, `inventory_transaction` = `649,046`, `shipment` = `219,550`).

b. In `09_reconciliation_checks.sql`:
   - Grid 1 (Revenue, COGS, Supplier Spend, Inventory Ending Value `2019-12-31`, Operating Expenses): every `diff = 0.00`.
   - Grid 2 (`sol_orphans`, `ship_orphans`, `sil_orphans`, `inv_orphans`): all `0`.
   - Grid 3 (`match_status`): shows `MATCHED`, `PRICE_VARIANCE`, `QTY_VARIANCE`, `BOTH_VARIANCE`, and `DUPLICATE`.
   - Grid 4 (Gross Margin %): every product department and year sits between `33.9%` and `46.5%`.

c. In `10_create_pbi_star_views.sql` output: `rpt_view_count` = `43`; `rpt.vw_dim_date` spans `2009-01-01` to `2020-12-31` (`4,383` continuous rows).

d. Capture execution timings and record any Windows SQL Server errors in `PHASE_5_DATA_WAREHOUSE_AND_ETL.md`.

---

## 8. Task — Phase 3: Build the Power BI Desktop Semantic Model and 6 Dashboards

**Purpose:** Deliver one governed **PBIP** semantic model and **6 domain dashboards** (**32 visible pages**, **7 hidden drill-through pages**, **6 custom report-page tooltips**) covering all **51 KPIs**.

| Field | Value |
|---|---|
| Owner | Finance lead (coordinates model & Executive); Procurement lead (Procurement, Inventory, RLS, UAT); Supply chain lead (Supply Chain, Manufacturing) |
| Files | a. `bi/powerbi/DataForge.pbip` (TMDL model + PBIR pages)<br>b. `bi/powerbi/theme/dataforge_theme.json`<br>c. Reference specifications: [Power BI/README.md](../Power%20BI/README.md) and plans `01` to `06` |
| Consumes | a. `DF_DW` `rpt.vw_dim_*` (16), `rpt.vw_bom_standard` (1), and `rpt.vw_fact_*` (18) views from task 7 |
| Produces | a. Shared Import-mode semantic model with `CG Time Intelligence` & RLS<br>b. 6 completed domain dashboards reconciled against SQL for 3 sample months |

### 8.1 Build Sprint 1 — Shared Semantic Model Foundation

a. Open Power BI Desktop -> **File -> Options and settings -> Options -> Current File -> Data Load** -> uncheck **Autodetect new relationships after data is loaded**.

b. Create Power Query parameters `p_ServerName` (default `localhost`) and `p_DatabaseName` (default `DF_DW`).

c. Import in **Import** mode **only** `rpt.vw_dim_*` (16 views), `rpt.vw_bom_standard` (1 view), and `rpt.vw_fact_*` (18 views). Do not import the 8 flat views from `08_create_rpt_views.sql` into the same star schema.

d. Wire every active and inactive `*:1` single-direction relationship explicitly in **Model View** using [Power BI/README.md Section 4.2.3](../Power%20BI/README.md#423-configure-star-schema-relationships-active-vs-inactive-role-playing).

e. Mark `Dim Date` as Date Table (`full_date`), configure sort-by columns, create hierarchies (`Date`, `Item`, `Geography`, `Location`), create 6 empty measure tables (`_Measures_*`), create calculation group `CG Time Intelligence`, create theme JSON (`#1B365D` navy palette), and configure 3 RLS roles (`Executive_All`, `Region_Manager`, `Location_Manager`).

f. Save as **Power BI Project (`.pbip`)** inside `bi/powerbi/`.

### 8.2 Build Sprint 2 — Finance and Procurement Dashboards

a. **Finance (6 visible + 1 drill-through + 1 tooltip):** follow [02_finance_dashboard_plan.md](../Power%20BI/02_finance_dashboard_plan.md) (`KPI-FIN-01` to `15`: P&L Waterfall, What-If discount simulator, OpEx, Budget vs Actual & Committed, AR/AP ageing, Cash Flow, DSO/DPO, invoice drill-through).

b. **Procurement (6 visible + 2 drill-through + 1 tooltip):** follow [03_procurement_dashboard_plan.md](../Power%20BI/03_procurement_dashboard_plan.md) (`KPI-PRO-01` to `11`: Dynamic 80/20 Pareto & ABC tiers, PO pipeline & ageing bands, OTD/rejection quadrant scatter, What-If weighted Supplier Composite Score with SVG bars, price trend & PPV, three-way match workbench, supplier & PO drill-through).

### 8.3 Build Sprint 3 — Inventory, Supply Chain, and Manufacturing Dashboards

a. **Inventory (5 visible + 1 drill-through + 1 tooltip):** follow [04_inventory_dashboard_plan.md](../Power%20BI/04_inventory_dashboard_plan.md) (`KPI-INV-01` to `08`: semi-additive stock value/qty, turnover & DIO, stockouts & What-If ROP slider with SVG bars, 90+ day slow-moving stock, transfers, and cross-domain Moving Weighted Avg Cost drill-through).

b. **Supply Chain (6 visible + 1 drill-through + 1 tooltip):** follow [05_supply_chain_dashboard_plan.md](../Power%20BI/05_supply_chain_dashboard_plan.md) (`KPI-SCO-01` to `05` + `KPI-FIN-06`: fulfillment funnel, variance histogram, Key Influencers AI visual, US Filled Map with Field Parameter, freight economics, and 12x10 seasonality heatmap).

c. **Manufacturing (5 visible + 1 drill-through + 1 tooltip):** follow [06_manufacturing_dashboard_plan.md](../Power%20BI/06_manufacturing_dashboard_plan.md) (`KPI-SCO-06` to `11` + `KPI-EXE-05`: attainment, yield/scrap Pareto, delay reasons with Decomposition Tree, supplier-to-plant delay traceability, and Actual vs BOM matrix).

### 8.4 Build Sprint 4 — Executive Overview, QA, and Walkthrough

a. **Executive Overview (4 visible + 1 tooltip):** follow [01_executive_overview_plan.md](../Power%20BI/01_executive_overview_plan.md) (`KPI-EXE-01` to `06`: Scorecard with SVG sparklines, Base-100 indexed value chain, Risk Monitor, Decomposition Tree + Key Influencers).

b. Reconcile headline KPIs across all 6 dashboards for **3 sample months (`2014-06`, `2017-11`, `2019-12`)** against T-SQL queries in [09_reconciliation_checks.sql](../sql/dw/09_reconciliation_checks.sql) and each domain plan's verification table.

c. Run **View -> Performance Analyzer** on every visible page and inspect model memory in **DAX Studio -> View Metrics** (VertiPaq Analyzer).

d. Test RLS roles (`Executive_All`, `Region_Manager`, `Location_Manager`) with **Modeling -> View as**.

e. Record screenshots, short walkthrough demo, and update `PHASE_6_POWER_APPS.md` verification table.

### 8.5 Verification (Phase 3 Power BI Gate)

a. Every KPI across all 51 definitions reconciles to T-SQL (`0.00` dollar diff; exact match on counts and ratios) for `2014-06`, `2017-11`, and `2019-12`.

b. Every visible page renders in **under 2.0 seconds** cold refresh inside Performance Analyzer.

c. Model memory footprint stays well under **300 MB** in VertiPaq Analyzer; zero bidirectional relationships and zero fact-to-fact joins exist in Model View.

d. Cross-domain drill-through (`Supplier` -> `DT_Supplier_Profile`, `Item` -> `DT_Item_Movement_History`, `Order` -> `DT_Order_Detail`, `MO` -> `DT_Production_Order`) works without broken filters.

e. RLS **View as** accurately restricts `Region_Manager` and `Location_Manager` views.

---

## 9. Recommended 4-Week Execution Schedule

| # | Week | Milestones | Primary Output |
|---|---|---|---|
| a | **Week 1** | Phase 1-2 sign-off + Phase 2 local dataset generation on every machine + Phase 3 SQL Server deployment & reconciliation | `DF_ERP` + `DF_DW` + 43 `rpt.*` views passing `09_reconciliation_checks.sql` |
| b | **Week 2** | Phase 3 Power BI Sprint 1 (shared semantic model, `CG Time Intelligence`, RLS, theme) + Sprint 2 (Finance & Procurement dashboards) | `DataForge.pbip` + 12 visible pages built |
| c | **Week 3** | Phase 3 Power BI Sprint 3 (Inventory, Supply Chain, Manufacturing dashboards + cross-domain drill-throughs) | 28 visible pages built |
| d | **Week 4** | Phase 3 Power BI Sprint 4 (Executive Overview, 3-month SQL tie-outs, Performance Analyzer, DAX Studio, UAT, screenshots, walkthrough) | Complete Phase 3 milestone ready for Phase 4 |

---

## 10. Excluded from Phases 1 to 3 (Deferred to Phases 4 and 5)

a. **Dirty-extract ETL (`data/raw/extracts/`, `DQ01`-`DQ17`)**: deferred to **Phase 4** (Azure Data Factory orchestration + Snowflake `stg` -> `dq` -> `dw` cleaning). The already-reconciled Phase 3 numbers serve as the validation answer key.

b. **SSIS packages (`.dtsx`)**: skipped to avoid Windows Visual Studio overhead and XML merge conflicts; T-SQL and Snowflake SQL remain the core ETL language.

c. **Docker & GitHub Actions CI**: removed to keep Phases 1 to 3 focused on SQL Server, SSMS, and Power BI Desktop.

d. **AI/ML forecasting, churn, anomaly detection, and `data/feature/` engineering**: deferred to **Phase 5**.

e. **General Ledger trial balance, tax, depreciation, and month-end close**: out of scope per `business_requirements.md`.
