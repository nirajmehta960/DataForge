# Build Plan: Supply Chain, then Procurement Dashboards

| Version | Status | Date | Related documents |
|---|---|---|---|
| 0.1 | Proposed | 2026-12-21 | a. [README.md](README.md), the Power BI master plan<br>b. [05_supply_chain_dashboard_plan.md](05_supply_chain_dashboard_plan.md)<br>c. [03_procurement_dashboard_plan.md](03_procurement_dashboard_plan.md)<br>d. [kpi_dictionary.csv](../docs/requirements/kpi_dictionary.csv)<br>e. [PHASE_6_POWER_APPS.md](../PHASE_6_POWER_APPS.md) (old numbering; now Phase 3) |

**Purpose:**

a. Set the order and the working method for building two dashboards: **Supply Chain & Order Fulfillment** first, then **Procurement Analytics**.

b. Explain the PBIP project format used by the master plan, for anyone new to it.

c. List the prerequisites, the steps, the checks and the git workflow for each dashboard.

Pages, relationships and tie-out queries are defined in the master plan and the two domain plans; this document sequences the work and records who does what. For Supply Chain it also ties each measure to the business question it answers, and changes six measures to use the order date (section 4.3, open point e).
The two dashboards have different builders. The supply chain lead builds Supply Chain (05), and also Inventory (04) and Manufacturing (06). The procurement lead builds Procurement (03) in parallel. Each works in a separate measure table and separate page folders; they share only the dimension tables.

The plan adds no new design. Pages, measures, relationships and tie-out queries are defined in the master plan and the two domain plans; this document only sequences the work and records who does what.

---

## 1. Define the terms used in this document

| # | Term | Definition |
|---|---|---|
| a | PBIX | The default Power BI Desktop file: one binary file holding data connections, model, measures and pages. Git cannot show or merge changes inside it. |
| b | PBIP (Power BI Project) | The same report saved as a folder of text files (**File → Save as → Power BI Project**). Git can show and merge every change. The master plan requires this format. |
| c | Semantic model | The data layer of a report: which tables load, how they relate, and the DAX measures that compute each KPI. Saved as TMDL files inside `DataForge.SemanticModel/`. |
| d | TMDL (Tabular Model Definition Language) | The text format of the semantic model: one file per table, plus files for relationships, roles and the model settings. |
| e | Report | The visual layer: pages, charts, cards and slicers that show the measures. Saved as PBIR files inside `DataForge.Report/`. |
| f | PBIR (Power BI Enhanced Report format) | The text format of the report: one folder per page and one small JSON file per visual. |
| g | Measure | A named DAX formula, such as `Customer OTD %`, evaluated in the context of the filters on a visual. |
| h | Tie-out | A check that a dashboard number equals the result of an independent SQL query on `DF_DW`. A KPI is done only when the tie-out passes. |

### 1.1 Show the PBIP folder layout

```
bi/powerbi/
├─ DataForge.pbip                          open this file in Power BI Desktop
├─ DataForge.SemanticModel/                the semantic model (TMDL)
│   └─ definition/
│       ├─ tables/Fact Shipment.tmdl       one file per table: columns and Power Query source
│       ├─ tables/_Measures_SupplyChain.tmdl
│       ├─ tables/_Measures_Procurement.tmdl
│       └─ relationships.tmdl
├─ DataForge.Report/                       the report (PBIR)
│   └─ definition/pages/<page>/visuals/    one JSON file per visual
└─ theme/dataforge_theme.json
```

Each domain lead owns a separate measure table and separate page folders, so two people can work on the same project at once and git merges the changes cleanly.

---

## 2. State the working method

**Purpose:** split the work between the AI coding assistant (Claude Code) and the dashboard builder by what each does reliably.

| # | Layer | Built by | Why |
|---|---|---|---|
| a | Semantic model: Power Query sources, relationships, `Dim Date`, measure tables, DAX measures (TMDL text) | SMEs| The model is text and logic. Every measure can be checked against SQL on the local `DF_DW` before it is used. |
| a | Semantic model: Power Query sources, relationships, `Dim Date`, measure tables, DAX measures (TMDL text) | Claude Code | The model is text and logic. Every measure can be checked against SQL on the local `DF_DW` before it is used. |
| b | Report pages and visuals (PBIR) | Dashboard builder, in Power BI Desktop | Visuals are placed and formatted by eye. Hand-written visual JSON often opens broken or misplaced, and building the pages by hand is the skill the portfolio has to show. |
| c | Tie-outs | Both | Claude Code runs the SQL side; the builder reads the matching value from the visual. |

---

## 3. Check the prerequisites

**Purpose:** confirm the local environment before any Power BI work starts.

| # | Prerequisite | State on the local machine (2026-12-21) | Action |
|---|---|---|---|
| a | `dfgen` data generated and validated | Done: 12 of 12 CRITICAL and 6 of 7 WARNING checks pass; status `ALERT` as expected; `pytest` 106 passed | None |
| b | `DF_ERP` loaded (`sql/erp/01`–`05`) | Done: all 33 table row counts match the README | None |
| c | `DF_DW` loaded (`sql/dw/01`–`09`) | Done: script `09` shows `diff = 0.00` on every total and `0` orphan keys | None |
| d | Star views (`sql/dw/10_create_pbi_star_views.sql`) | Done: 43 views in the `rpt` schema; `rpt.vw_dim_date` spans 2009-01-01 to 2020-12-31 with 4,383 rows | None |
| e | SQL Server instance | Default instance, `localhost` | Keep the Power Query parameter `p_ServerName` at its default `localhost`. Never commit a personal server name as the default |
| f | Power BI Desktop | Installed (Microsoft Store version) | Turn on **File → Options → Preview features → Power BI Project (.pbip) save option** and **Store semantic model using TMDL format** if they are off |
| g | Shared semantic model (master plan, Sprint 1, task 4.2) | Not built yet; owned by the finance lead, with the supply chain lead building the skeleton | Agree with the finance lead who builds the base model (section 4.1) |

---

## 4. Task — Build the Supply Chain & Order Fulfillment dashboard

**Purpose:** deliver the 6 visible pages, the `DT_Order_Detail` drill-through page and the regional tooltip page defined in [05_supply_chain_dashboard_plan.md](05_supply_chain_dashboard_plan.md), covering `KPI-SCO-01` to `KPI-SCO-05` and `KPI-FIN-06`.

| Field | Value |
|---|---|
| Branch | `feat/powerbi-supply-chain` |
| Files | a. `bi/powerbi/DataForge.SemanticModel/definition/tables/_Measures_SupplyChain.tmdl`<br>b. The supply chain tables and relationships, if the shared skeleton does not exist yet<br>c. `bi/powerbi/DataForge.Report/definition/pages/SC 0*` page folders |
| Consumes | a. `rpt.vw_dim_*` and `rpt.vw_fact_*` star views<br>b. Fact tables: `Fact Shipment`, `Fact Sales Order Line`<br>c. Dimensions: `Dim Date`, `Dim Geography`, `Dim Location`, `Dim Ship Mode`, `Dim Customer`, `Dim Item`, `Dim Order Profile` |
| Produces | A supply chain dashboard with every KPI tied out for `2014-06`, `2017-11` and `2019-12` |

### 4.1 Build the model foundation (only if the shared skeleton does not exist)

a. Create the PBIP project in `bi/powerbi/` with the `p_ServerName` and `p_DatabaseName` parameters (master plan, task 4.2.1).

b. Load the supply chain tables listed above from the star views and mark `Dim Date` as the date table (task 4.2.2). `rpt.vw_dim_date` already excludes `date_key = -1`.

c. Create the relationships in rows a and b of the relationship table in task 4.2.3: many-to-one, single direction, `ship_date_key` active and `order_date_key` inactive.

d. Create the empty `_Measures_SupplyChain` measure table with its four display folders (task 4.2.4).

### 4.2 Add the calculated columns and the field parameter

Follow section 2 of the supply chain plan: data categories on `Dim Geography`, the `Variance Band` column on `Fact Shipment`, and the field parameter `FP_SC_Map_Metric`.

### 4.3 Write and check the measures

a. Write every measure in section 3 of the supply chain plan into `_Measures_SupplyChain.tmdl`, in display folders `01 Fulfillment`, `02 Delivery & OTIF`, `03 Freight` and `04 Demand & Mix`.

b. Before any page is built, check each measure against its SQL query on `DF_DW` for the three sample months.

### 4.4 Build the pages in Power BI Desktop

Build the pages in this order, using the visual specifications in section 4 of the supply chain plan:

| # | Page | Main KPIs | Status | Record |
|---|---|---|---|---|
| a | `SC 01 - Overview` | Orders, fulfillment rate, customer on-time delivery, ship days, freight | Built; tie-out passed | [SC_01_Overview.md](Completed%20Dashboards/SC_01_Overview.md) |
| b | `SC 02 - Fulfillment Funnel` | `KPI-SCO-01` | Not started | — |
| c | `SC 03 - Delivery & Ship Mode` | `KPI-SCO-02` to `KPI-SCO-04` | Not started | — |
| d | `SC 04 - Regional Map` | Regional on-time delivery and freight | Not started | — |
| e | `SC 05 - Freight Economics` | `KPI-SCO-05`, `KPI-FIN-06` | Not started | — |
| f | `SC 06 - Demand & Seasonality` | Units ordered by month, segment and category | Not started | — |
| g | `DT_Order_Detail` (hidden drill-through) and the regional tooltip page | — | Not started | — |

When a page passes its tie-out, record it in [Completed Dashboards](Completed%20Dashboards/README.md): the visuals and why each was chosen, the findings, the tie-out results, and a screenshot in `Completed Dashboards/screenshots/`.

### 4.5 Verification

a. Run the tie-out table in section 5 of the supply chain plan. Expected result: exact match on counts and ratios, `0.00` difference on money.

b. Run **View → Performance Analyzer** on every page. Expected result: every page renders in under 2 seconds.

c. Run `git status`. Expected result: changes only in the supply chain measure table, supply chain page folders and, if built here, the shared skeleton files.

---

## 5. Task — Build the Procurement Analytics dashboard

**Purpose:** deliver the 6 visible pages, the 2 drill-through pages and the supplier tooltip page defined in [03_procurement_dashboard_plan.md](03_procurement_dashboard_plan.md), covering `KPI-PRO-01` to `KPI-PRO-11`, `KPI-FIN-10` and `KPI-FIN-11`.

| Field | Value |
|---|---|
| Branch | `feat/powerbi-procurement`, started from `main` by the procurement lead, in parallel with the supply chain branch |
| Files | a. `bi/powerbi/DataForge.SemanticModel/definition/tables/_Measures_Procurement.tmdl`<br>b. The procurement tables and relationships<br>c. `bi/powerbi/DataForge.Report/definition/pages/Proc 0*` page folders |
| Consumes | a. Fact tables: `Fact Purchase Order`, `Fact Purchase Order Line`, `Fact Procure To Pay`, `Fact Goods Receipt Line`, `Fact Supplier Invoice Line`<br>b. Dimensions: `Dim Supplier` (SCD2), `Dim Item` (SCD2), `Dim Location`, `Dim Purchase Profile`, `Dim Reason Code`, `Dim Date` |
| Produces | A procurement dashboard with every KPI tied out for the three sample months |

### 5.1 Extend the model

a. Load the procurement tables and create relationships e to i in master plan task 4.2.3, including the inactive `expected_date_key` relationship on `Fact Purchase Order`.

b. Add the PO calculated columns and ageing bands (procurement plan, section 2.1).

c. Add the three What-If weight parameters for the supplier composite score (section 2.2).

### 5.2 Write and check the measures

Write every measure in section 3 of the procurement plan into `_Measures_Procurement.tmdl` (folders `01 Spend` to `06 Supplier Score`), and check each one against SQL before the pages are built.

### 5.3 Build the pages in Power BI Desktop

| # | Page | Main KPIs |
|---|---|---|
| a | `Proc 01 - Overview` | Spend, active suppliers, committed spending, supplier on-time delivery, rejection rate, match exceptions |
| b | `Proc 02 - Spend & Pareto` | `KPI-PRO-02`, `KPI-PRO-03` |
| c | `Proc 03 - PO Pipeline` | `KPI-PRO-04`, `KPI-PRO-05` |
| d | `Proc 04 - Supplier Quality` | `KPI-PRO-08` to `KPI-PRO-10` |
| e | `Proc 05 - Price & PPV` | `KPI-PRO-06`, `KPI-PRO-07` |
| f | `Proc 06 - 3-Way Match` | `KPI-PRO-11` |
| g | `DT_Supplier_Profile`, `DT_PO_Invoice_Detail` (hidden drill-through) and `TT_Supplier_Summary` (tooltip) | — |

### 5.4 Verification

a. Run the tie-out table in section 5 of the procurement plan. Expected result: `0.00` difference on spend and purchase price variance, about `1.65%` supplier rejection rate, and the three-way match breakdown equal to grid 3 of `sql/dw/09_reconciliation_checks.sql`.

b. Run Performance Analyzer on every page. Expected result: under 2 seconds per page.

---

## 6. Follow the git workflow

a. Work on a feature branch in the fork, never on `main`.

b. Before starting each day, pull the latest `main` and merge it into the feature branch. Only the `origin` remote exists today; if an `upstream` remote is added later (`git remote -v` lists it), pull from `upstream` instead.

c. Before the first PBIP commit, add the PBIP cache files to `.gitignore`: `**/.pbi/localSettings.json` and `**/.pbi/cache.abf`. They are not in it yet.

d. Commit the PBIP text files only. Never commit generated CSVs or a `.pbix` copy.

e. Open one pull request per dashboard into `main` (from the fork to `upstream`, if that remote exists). The domain lead for the dashboard reviews it: the supply chain lead for Supply Chain, the procurement lead for Procurement.

---

## 7. List the open points

| # | Point | Proposal | Decided by |
|---|---|---|---|
| a | Who builds the shared model skeleton (master plan task 4.2) | The supply chain lead builds the skeleton with the supply chain tables in section 4.1; the finance lead adds the finance tables and owns the model from then on, as `PHASE_6_POWER_APPS.md` (old numbering; now Phase 3) states | Finance lead and supply chain lead |
| b | Build order | The master plan builds Procurement in Sprint 2 and Supply Chain in Sprint 3; this plan reverses the two. Confirm that the reversal does not block the finance lead | All leads |
| c | Manufacturing dashboard ([06_manufacturing_dashboard_plan.md](06_manufacturing_dashboard_plan.md)) | Also owned by the supply chain lead; out of this plan's scope, to be scheduled after Procurement | Supply chain lead |
| d | Calculation group `CG Time Intelligence` and RLS roles | Built once in the shared model by the finance lead, who owns master plan task 4.2. `PHASE_6_POWER_APPS.md` names the procurement lead for RLS; the master plan takes precedence. The supply chain and procurement measures use them but do not create them | All leads |
