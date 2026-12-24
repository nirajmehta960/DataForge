# Phase 6: Power Apps (Power BI, Power Automate & Power Apps)

| Status | Owner | Days | Depends on |
|---|---|---|---|
| In progress (Power BI); Power Automate & Power Apps planned | Finance lead | D9–D15 (Power BI) + post-dashboard extension | Phase 1 KPI dictionary; Phase 5 `rpt` views, `etl` control tables and tie-out queries |

Part of the [project plan](PROJECT_PLAN.md).

> **Note:** Phase 6 keeps its original 9-phase filename number (`PHASE_6_*`), mapped to **Phase 3** in the 5-phase roadmap in [README.md](README.md#phase-numbering-in-older-files). It covers the full Microsoft Power Platform layer: **Power BI**, **Power Automate**, and **Power Apps**.

## Objective

Build the complete interactive analytics, alerting, and write-back layer on top of `DF_DW`:

1. **Power BI:** One shared semantic model and the domain dashboards, with every KPI tied out to an independent SQL query.
2. **Power Automate:** Automated alert, escalation, and ETL-monitoring flows driven by warehouse exceptions and load logs.
3. **Power Apps:** Lightweight embedded write-back apps and configuration UIs that let reviewers resolve exceptions, edit match tolerances, and record variance commentary without mutating immutable `DF_ERP` / `dw.fact_*` rows.

Phase 6 completes the first milestone (Power BI first, then Power Automate and Power Apps as the operational extension); cloud migration (Phase 7) and AI/ML (Phase 8) start only after the Power BI milestone is complete.

---

## Who does what

| Supply chain lead (supply chain + platform) | Finance lead | Procurement lead |
|---|---|---|
| Supply Chain, Inventory (review), and Manufacturing dashboards; shared model skeleton; **Power Automate** stockout/reorder, material-shortage delay, and ETL-monitoring flows; On-premises Data Gateway setup | Shared semantic model (owner from D10); Financial Performance & Executive Overview; **Power Automate** overdue AR/AP escalation flow; **Power Apps** budget variance commentary app | Procurement Analytics & Inventory Analytics dashboards; row-level security (RLS) roles; user-acceptance testing (UAT); **Power Automate** three-way match exception alert flow; **Power Apps** exception resolution & match tolerance editor apps |

---

## Timeline

| Day | Supply chain lead | Finance lead | Procurement lead |
|---|---|---|---|
| D9 | Shared model skeleton (conformed dimensions, sales + procure-to-pay facts) with the procurement lead; Supply Chain Performance page | | Procurement Analytics page; procurement KPI tie-outs |
| D10 | Supply Chain tie-outs | Semantic model v1: finance tables, model standards (naming, display folders, measure tables) | Procurement page finished; start Inventory Analytics (DC stock) |
| D11 | | Financial Performance page | Inventory Analytics page |
| D12 | | Executive Overview (everyone adds tiles) | Inventory page with raw materials and work-in-progress; RLS roles |
| D13 | | Financial page tie-outs | Inventory tie-outs (the supply chain lead reviews); performance pass |
| D14 | All: tie out every KPI across all dashboards for 3 sample months (`2014-06`, `2017-11`, `2019-12`); fix defects; UAT led by the procurement lead | | |
| D15 | All: screenshots, recorded walkthrough, Power BI sign-off | | |
| Post-D15, step 0 (gate) | All: run the tenant and licensing check in [Prerequisites](#prerequisites-licensing-and-connector-options) and decide SQL Server vs SharePoint path (open question a) before any build work | | |
| Post-D15, core | Install/configure Data Gateway (or SharePoint fallback); `etl.usp_reconciliation_summary`; `DF_ETL_Load_Monitor` (flow 5) | Review `DF_APP` design | Create `DF_APP` (`sql/app/01_create_app_database.sql`); `DF_Demo_Clock_Advance` (flow 0); `DF_3WayMatch_Exception_Alert` (flow 1); `DataForge Exception Resolver` (app 1) |
| Post-D15, optional | Stockout/reorder digest (flow 2); material-shortage alert (flow 4) | Overdue AR/AP escalation (flow 3); variance commentary app (app 3) | Match tolerance editor (app 2) |

---

## Part A: Power BI Dashboards

### Scope and deliverables

- **PBIP project / report files** (`bi/powerbi/` or per-domain `.pbix` files documented in [Power BI/README.md](Power%20BI/README.md)): TMDL semantic model + PBIR page folders where used, separating measure tables and pages per domain owner.
- **Semantic model:** Import mode over the 43 `rpt.*` views (`8` flat + `35` star). Semi-additive balances (`fact_inventory_daily`, `fact_open_item_monthly`) never sum across dates. No invented KPI targets table: visuals show actuals, trends, and generated budgets.
- **Dashboards** (detailed plans live in [Power BI/](Power%20BI/README.md)):

| # | Dashboard | Plan | Built by | Domain review |
|---|---|---|---|---|
| 1 | Executive Overview | [01_executive_overview_plan.md](Power%20BI/01_executive_overview_plan.md) | All (finance lead coordinates) | All |
| 2 | Financial Performance | [02_finance_dashboard_plan.md](Power%20BI/02_finance_dashboard_plan.md) | Finance lead | Finance lead |
| 3 | Procurement Analytics | [03_procurement_dashboard_plan.md](Power%20BI/03_procurement_dashboard_plan.md) | Procurement lead | Procurement lead |
| 4 | Inventory Analytics | [04_inventory_dashboard_plan.md](Power%20BI/04_inventory_dashboard_plan.md) | Procurement lead | Supply chain lead |
| 5 | Supply Chain & Order Fulfillment | [05_supply_chain_dashboard_plan.md](Power%20BI/05_supply_chain_dashboard_plan.md) | Supply chain lead | Supply chain lead |
| 6 | Manufacturing & Production | [06_manufacturing_dashboard_plan.md](Power%20BI/06_manufacturing_dashboard_plan.md) | Supply chain lead | Supply chain lead |

- **Features:** cross-domain drill-through (`Supplier`, `Item`, `Order`, `Open Items`), custom tooltips, consistent themes ([financial_theme.json](Power%20BI/financial_theme.json), [supply_theme.json](Power%20BI/supply_theme.json)), and footer notes marking synthetic origin.
- **Publishing:** a report published to the Power BI Service that imports from the local SQL Server needs the **On-premises Data Gateway** to refresh, and sharing it needs Power BI Pro or Premium Per User (PPU) licences. Desktop-only delivery (`.pbix` files plus screenshots and a recorded walkthrough) needs neither and is enough for the Power BI milestone.
- **Row-level security (RLS):** `Executive_All` (unrestricted), `Region_Manager`, and `Location_Manager` roles tested with **View as**.
- **Performance:** pass with Performance Analyzer (< 2.0 s cold refresh per page) and DAX Studio / VertiPaq Analyzer (< 300 MB model).
- **KPI tie-out:** every KPI reconciled against independent SQL queries in `sql/dw/09_reconciliation_checks.sql` and `sql/dw/key_business_queries.sql` for 3 sample months (`2014-06`, `2017-11`, `2019-12`).

---

## Part B: Power Automate (Alerts, Escalations & ETL Monitoring)

**Goal:** Turn dashboard exceptions into proactive notifications and lightweight approval workflows without modifying historical `DF_ERP` / `dw.fact_*` data.

### The demo clock: why the alert flows need one

`DF_DW` holds a fixed 2010–2019 history; no new transactions arrive. A flow that reads "the latest snapshot" every day would send the same December 2019 alert each time, and the duplicate-suppression watermark would silence it after the first run.

The alert flows therefore read an **as-of month** from `app.demo_clock` (one row) instead of "today" or "latest", and only look at data up to that month end. Flow 0 moves the clock forward one month per run, so the flows replay the history month by month the way they would run in production. Pointing the flows at real time later means replacing one lookup, not redesigning them.

### Planned flows

| # | Flow name | Priority | Trigger / Schedule | Source table / view | Filter / Condition | Action | Owner |
|---|---|---|---|---|---|---|---|
| 0 | `DF_Demo_Clock_Advance` | Core | Manual button, or recurrence (for example hourly during a demo) | `app.demo_clock` | Stop at `2019-12-31` | Move `as_of_month_end` forward one month, then call flows 1–4 as child flows | Procurement lead |
| 1 | `DF_3WayMatch_Exception_Alert` | Core | After flow 0 | `DF_DW.dw.fact_supplier_invoice_line` + `app.vw_exception_review_latest` | Invoice date in the as-of month; `match_status <> 'MATCHED'` (includes `DUPLICATE`, `PRICE_VARIANCE`, `QTY_VARIANCE`); latest review status not `APPROVED` or `CLOSED` | Adaptive card / email to Procurement lead (also Finance lead for `DUPLICATE`) with invoice line, supplier, quantity/price variance, and a link to the Power BI page / Exception Resolver | Procurement lead |
| 2 | `DF_Inventory_Stockout_ROP_Digest` | Optional | After flow 0 | `DF_DW.dw.fact_inventory_daily` | `date_key` = as-of month end; `is_stockout = 1` or `is_below_reorder_point = 1` | HTML summary table (item, location, closing quantity, reorder point) to Teams / email | Supply chain lead |
| 3 | `DF_AR_AP_Overdue_Escalation` | Optional | After flow 0 | `DF_DW.dw.fact_open_item_monthly` | `month_end_date_key` = as-of month end; `ageing_bucket_key = 5` (`90+ Days`) and `open_amount > 0` | Separate AR collections digest and AP payment-priority digest with total overdue value and Top 10 counterparties | Finance lead |
| 4 | `DF_Mfg_Material_Shortage_Alert` | Optional | After flow 0 | `DF_DW.dw.fact_production_order` | `planned_start_date_key` in the as-of month; `delay_reason_code = 'MATERIAL_SHORTAGE'` and `delay_days > 0` | Alert with production order, item, delay days, and responsible supplier (`delay_supplier_key` / `delayed_by_po_line_id`) | Supply chain lead |
| 5 | `DF_ETL_Load_Monitor` | Core | Recurrence (for example every 15 minutes) | `DF_DW.etl.load_run` + `DF_DW.etl.usp_reconciliation_summary` | New `load_run` rows since the watermark **and** a row with `step_name = '07_load_mfg_and_snapshot_facts'` (the last load step) | Run the reconciliation procedure; post a green summary (row counts per step) if every check passes, or a high-priority red alert listing failed checks | Supply chain lead |

Flow 5 does not use the demo clock: it watches real load runs.

### What flow 5 needs from the warehouse

- **One reconciliation result set.** `sql/dw/09_reconciliation_checks.sql` returns several result sets with different column names, which a flow cannot read in one call. Add `etl.usp_reconciliation_summary` (new script `sql/dw/11_create_reconciliation_summary.sql`) that runs the same checks and returns one row per check: `check_name`, `expected`, `actual`, `diff`, `orphan_count`, `passed` (bit). Script 09 stays unchanged for manual SSMS use.
- **Detecting a finished load.** `etl.load_run` has only `run_id`, `step_name`, `rows_loaded`, and `ran_at`: no batch id or status. The flow stores the last `run_id` it processed in `app.flow_watermark`. A load counts as finished when rows with a higher `run_id` exist and one of them is the final step `07_load_mfg_and_snapshot_facts`. Pass or fail comes from the reconciliation procedure, not from `load_run`. If a proper batch table is wanted later, it belongs in the Phase 7 ETL work.

### Implementation notes

- **Idempotency:** each alert flow records what it has sent in `app.flow_watermark` (last as-of month for flows 1–4, last `run_id` for flow 5), so a re-run never sends duplicates.
- **No direct ERP or warehouse mutation:** flows only read `DF_DW` (`dw.*`, `rpt.*`, `etl.*`) and write only to `DF_APP` (or SharePoint Lists on the standard-connector path).
- **Export/source control:** export flows as Power Platform **Solution** packages (unpacked JSON or `.zip`) under `automation/power-automate/` when built, excluding personal connection credentials and server hostnames.

---

## Part C: Power Apps (Embedded Write-Back & Configuration UI)

**Goal:** Give business users simple, auditable forms, embedded inside Power BI or opened standalone, to close the loop on exceptions and manage configuration.

### Planned apps

| # | App name | Priority | Type / Placement | Target table | Core features | Owner |
|---|---|---|---|---|---|---|
| 1 | `DataForge Exception Resolver` | Core | Canvas app (embedded via **Power Apps visual** on the Procurement `Three-Way Match` page + standalone) | `DF_APP.app.exception_review` (reads `DF_DW.dw.fact_supplier_invoice_line`) | Receives the selected `supplier_invoice_line_id` from Power BI; shows PO vs goods receipt vs invoice and the variance amounts; saves a new review row with status (`NEW`, `IN_REVIEW`, `APPROVED`, `DISPUTED`, `HOLD`, `CLOSED`), assignee, and comment; records reviewer email and UTC time; shows the review history for the line | Procurement lead |
| 2 | `DataForge Match Tolerance Editor` | Optional | Canvas app (standalone or linked from the Procurement page) | `DF_DW.etl.match_tolerance` (row `tolerance_id = 1`) | Edits `qty_tolerance_units` (default `0.000`), `price_tolerance_pct` (default `0.0100` = 1%), and `effective_note`; validates `>= 0` and `price_tolerance_pct <= 0.25`; sets `updated_at`; warns that `sql/dw/06_load_p2p_and_fin_facts.sql` must be re-run to reclassify `match_status` | Procurement lead |
| 3 | `DataForge Variance Commentary` | Optional | Canvas app (embedded on the Finance `Budget vs Actual` page) | `DF_APP.app.variance_notes` (reads `DF_DW.dw.fact_budget`, `DF_DW.dw.fact_operating_expense`) | Receives the selected `year_month`, `department_id`, and `budget_type_key`; shows budget, actual, committed, and variance; saves one note per cell (edit replaces) with explanation, root-cause tag, and follow-up date; notes appear back in Power BI through `app.vw_variance_notes` | Finance lead |

App 2 is the only one that writes into `DF_DW`. It changes one control row, never fact data, and the reload it triggers is the normal script 06.

### Write-back database `DF_APP`

Reviewer input, notes, flow watermarks, and the demo clock live in a **separate database `DF_APP`** on the same SQL Server instance, created by `sql/app/01_create_app_database.sql`. Reasons:

- `DF_DW` is rebuilt from scratch by `sql/dw/01`–`08` (it was rebuilt and swapped once already). Tables inside `DF_DW` would lose every reviewer comment on a rebuild; `DF_APP` survives it.
- `DF_ERP`, `DF_DW`, and the `sql/dw/09` reconciliations (`diff = 0.00`) stay untouched.
- The app tables store **natural keys** (`supplier_invoice_line_id`, `department_id`, `budget_type_key`), which stay the same across a rebuild, instead of `dw` surrogate keys, which might not. Foreign keys cannot cross databases, so the views below join to `DF_DW` by three-part name, and rows whose key no longer exists show up as orphans instead of blocking a reload.

```sql
-- sql/app/01_create_app_database.sql
-- Write-back store for Power Apps / Power Automate, kept apart from DF_ERP and DF_DW.
IF DB_ID(N'DF_APP') IS NULL CREATE DATABASE DF_APP;
GO
USE DF_APP;
GO
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'app') EXEC(N'CREATE SCHEMA app');
GO

-- Append-only review history: one row per save.
CREATE TABLE app.exception_review (
    review_id                 INT IDENTITY(1, 1) NOT NULL PRIMARY KEY,
    supplier_invoice_line_id  INT                NOT NULL,  -- natural key of DF_DW.dw.fact_supplier_invoice_line
    review_status             VARCHAR(20)        NOT NULL
        CONSTRAINT ck_exception_review_status
        CHECK (review_status IN ('NEW', 'IN_REVIEW', 'APPROVED', 'DISPUTED', 'HOLD', 'CLOSED')),
    assignee_email            NVARCHAR(200)      NULL,
    reviewer_email            NVARCHAR(200)      NOT NULL,
    review_comment            NVARCHAR(1000)     NULL,
    reviewed_at               DATETIME2(0)       NOT NULL DEFAULT SYSUTCDATETIME()
);
CREATE INDEX ix_exception_review_line ON app.exception_review (supplier_invoice_line_id, reviewed_at DESC);
GO

-- Current status per invoice line (latest save wins). Used by flow 1, app 1, and Power BI.
CREATE VIEW app.vw_exception_review_latest AS
SELECT supplier_invoice_line_id, review_status, assignee_email, reviewer_email, review_comment, reviewed_at
FROM (
    SELECT r.*,
           ROW_NUMBER() OVER (PARTITION BY r.supplier_invoice_line_id
                              ORDER BY r.reviewed_at DESC, r.review_id DESC) AS rn
    FROM app.exception_review AS r
) AS x
WHERE rn = 1;
GO

-- One note per month x department x budget type; the app updates it in place.
CREATE TABLE app.variance_notes (
    note_id          INT IDENTITY(1, 1) NOT NULL PRIMARY KEY,
    year_month       CHAR(7)            NOT NULL,  -- 'YYYY-MM'
    department_id    INT                NOT NULL,  -- natural key of DF_DW.dw.dim_department
    budget_type_key  INT                NOT NULL,  -- DF_DW.dw.dim_budget_type (fixed values)
    note_text        NVARCHAR(1000)     NOT NULL,
    root_cause_tag   VARCHAR(40)        NULL
        CONSTRAINT ck_variance_notes_root_cause
        CHECK (root_cause_tag IN ('TIMING', 'VOLUME', 'PRICE', 'ONE_OFF', 'BUDGET_ERROR', 'OTHER')),
    follow_up_date   DATE               NULL,
    author_email     NVARCHAR(200)      NOT NULL,
    updated_at       DATETIME2(0)       NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT uq_variance_notes_cell UNIQUE (year_month, department_id, budget_type_key)
);
GO

-- Notes with warehouse names, for Power BI. Orphans (key not found in DF_DW) keep NULL names.
CREATE VIEW app.vw_variance_notes AS
SELECT n.note_id, n.year_month, n.department_id, d.department_name,
       n.budget_type_key, bt.budget_type, n.note_text, n.root_cause_tag,
       n.follow_up_date, n.author_email, n.updated_at
FROM app.variance_notes AS n
LEFT JOIN DF_DW.dw.dim_department  AS d  ON d.department_id    = n.department_id
LEFT JOIN DF_DW.dw.dim_budget_type AS bt ON bt.budget_type_key = n.budget_type_key;
GO

CREATE TABLE app.flow_watermark (
    flow_name           VARCHAR(100) NOT NULL PRIMARY KEY,
    last_processed_key  VARCHAR(100) NULL,  -- as-of month for flows 1-4, run_id for flow 5
    last_run_at         DATETIME2(0) NOT NULL DEFAULT SYSUTCDATETIME()
);

-- Single-row clock that drives the alert flows through the 2010-2019 history.
CREATE TABLE app.demo_clock (
    clock_id         TINYINT      NOT NULL PRIMARY KEY CONSTRAINT ck_demo_clock_single_row CHECK (clock_id = 1),
    as_of_month_end  DATE         NOT NULL CONSTRAINT ck_demo_clock_range CHECK (as_of_month_end BETWEEN '2010-01-31' AND '2019-12-31'),
    updated_at       DATETIME2(0) NOT NULL DEFAULT SYSUTCDATETIME()
);
INSERT INTO app.demo_clock (clock_id, as_of_month_end) VALUES (1, '2019-01-31');
GO
```

Rebuilding `DF_DW` never touches `DF_APP`. Dropping `DF_APP` itself loses all reviewer input, so back it up (`BACKUP DATABASE DF_APP`) before any change to it.

---

## Prerequisites, licensing and connector options

**Check these before building anything (post-D15 step 0).** If the tenant blocks the SQL Server path, the SharePoint path becomes the main plan, not a footnote.

| Requirement | Detail | What to check / options |
|---|---|---|
| **Account type** | Power BI Service, Power Automate, and Power Apps need a **work or school Microsoft 365 account**. Personal accounts (for example `@gmail.com`) cannot sign in. | Sign in at `make.powerapps.com` and `make.powerautomate.com` with the university account. University tenants often block creating environments or using Premium features; if so, ask IT or use a **Microsoft 365 Developer Program** tenant. |
| **Premium connector** | The **SQL Server** connector is **Premium** in Power Automate and Power Apps. | **Power Apps Developer Plan** (free) includes Premium connectors, but only in a developer environment for building and testing; it is not licensed for sharing apps with other users. |
| **Embedding in Power BI** | The **Power Apps visual** only runs in a report published to the **Power BI Service**, not in Desktop alone. Everyone who opens the report needs Power BI Pro or PPU, plus a licence for the app. | If the team has no Pro/PPU, demonstrate the apps standalone and show the embedded version in one recorded walkthrough from a single account. |
| **Network connectivity (gateway)** | Cloud flows, apps, **and published Power BI refreshes** cannot reach `localhost` SQL Server. | Install the **On-premises Data Gateway (Standard mode)** on the PC that runs SQL Server, which must be on during demos. Or wait for **Phase 7** (Azure SQL / Snowflake), which removes the gateway. |
| **Write-back refresh in Power BI** | The app updates immediately; Import-mode visuals only update on refresh. | Use **DirectQuery** only for the small `DF_APP` views (`app.vw_exception_review_latest`, `app.vw_variance_notes`) in a composite model, keeping `dw` / `rpt` in Import mode; or trigger a dataset refresh from Power Automate when a note is saved. |

### Standard-connector path (no Premium, no gateway)

If Premium connectors or the gateway are unavailable:

| Piece | SQL Server path | Standard-connector path |
|---|---|---|
| Write-back store | `DF_APP` tables | SharePoint Lists `Exception Review`, `Variance Notes`, `Flow Watermark`, `Demo Clock` with the same columns |
| Alert source data | Flows query `DF_DW` | A scheduled export (SSMS or a small script) writes the as-of month's exceptions to an Excel file in OneDrive; flows read it with the Excel Online connector |
| Power BI | DirectQuery to `DF_APP` views | SharePoint Online List connector (Import, refreshed on schedule) |
| Tolerance editor (app 2) | Edits `etl.match_tolerance` | Dropped, or edits a list that a manual step copies into `etl.match_tolerance` |
| ETL monitor (flow 5) | Reads `etl.load_run` | The load script writes its reconciliation summary to the OneDrive Excel file; the flow reads that |

---

## Exit criteria

### Power BI milestone (required before Phase 7 / Phase 8)
- Every KPI across all dashboards is tied out to independent SQL queries for `2014-06`, `2017-11`, and `2019-12`.
- RLS has been tested with **View as**.
- UAT against the traceability matrix has passed.
- PBIP/PBIX deliverables, screenshots, and a short walkthrough are recorded.

### Power Automate & Power Apps extension (minimum scope)
- The tenant and licensing check is recorded and the SQL Server or SharePoint path is chosen (open question a).
- `DF_APP` (or the SharePoint Lists) is created, and `sql/dw/09_reconciliation_checks.sql` still returns `diff = 0.00` and no orphans.
- **Flow 0 + flow 1:** advancing the demo clock month by month sends each month's three-way match exceptions exactly once; lines marked `APPROVED` or `CLOSED` are not alerted again.
- **Flow 5:** a full reload of `sql/dw/04`–`07` produces one green summary; a deliberately broken check produces one red alert.
- **App 1:** opened from the Procurement page (or standalone with a line id), it saves a review, and the new status appears in `app.vw_exception_review_latest` and in Power BI.
- Exported solutions and documentation are committed without credentials or hostnames.
- Flows 2–4 and apps 2–3 are optional and do not block sign-off.

---

## Why (key decisions)

- **Power BI first, automation second.** Dashboards and SQL tie-outs are the core milestone; Power Automate and Power Apps build on top without delaying Phase 7.
- **Separate `DF_APP` database.** Reviewer input and notes survive a `DF_DW` rebuild, and `DF_ERP`, `DF_DW`, and the `0.00` reconciliations stay untouched. Natural keys keep the data valid across rebuilds.
- **Demo clock instead of "latest".** The data is a fixed history, so replaying it month by month is the only way the alert and duplicate-suppression logic can be shown working.
- **Append-only reviews with a "latest status" view.** Keeps a full audit trail while flows and reports read one current status per line.
- **Reconciliation summary procedure.** Gives flow 5 one result set without changing script 09.
- **Small core scope.** Flows 0, 1, 5 and app 1 show alerting, write-back, and monitoring end to end; the rest is optional.
- **Standard-connector path planned in full.** SQL Server is a Premium connector and university tenants are often restricted, so the SharePoint path is designed up front rather than improvised.

---

## Verification results

_Filled in as each part completes._

| Check | Part | Result | Evidence | Date |
|---|---|---|---|---|
| | Power BI | | | |
| | Power Automate | | | |
| | Power Apps | | | |

## Issues and open questions

| # | Question | Options / Proposal | Decided by |
|---|---|---|---|
| a | SQL Server (Premium) path or SharePoint (standard) path | Decide after the step 0 tenant check: can the university account create a developer environment, use Premium connectors, and publish to the Power BI Service? | All leads |
| b | Gateway hosting | Run the On-premises Data Gateway on the PC that runs SQL Server (on during demos), or defer cloud flows until Phase 7 (Azure SQL / Snowflake) | Supply chain lead |
| c | `Match Tolerance Editor` reload | Changing `etl.match_tolerance` either triggers an automated re-run of `sql/dw/06` (SQL Agent or flow) or only flags "re-run pending" on the Procurement page | Procurement lead |
| d | Demo clock speed | Manual button (presenter controls it) or a recurrence during demos | Procurement lead |
