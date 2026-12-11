# Enterprise Flow: Project Plan

*Integrated Financial & Procurement Intelligence for Manufacturing and Distribution (Idea 1)*

**Team:** Niraj Mehta · Akansha Rawat · Ishan Waghmare
**Target:** Phases 0–6 in 3 weeks (15 working days), full time. Phases 7–8 come afterwards, with no fixed date.
**Related:** `Project_Foundation_and_Dataset_Research_v1.pdf` (dataset research and the Idea 1 definition), and one file per phase in this folder (see §8).

> In the decision tables, **Team** means agreed by the team and **Proposal** means suggested during planning. Confirm or change proposals at kickoff, and record any change as an architecture decision record (ADR).

## 1. Context

This is a team portfolio project implementing **Idea 1** from `Project_Foundation_and_Dataset_Research_v1.pdf`. It models one fictional sporting-goods manufacturer-distributor whose procurement, inventory, manufacturing, sales and finance data connect end to end, from a supplier purchase order (PO) to the general ledger (GL). One project then gives evidence for business analyst, data analyst, data engineer and BI engineer roles, and later for ML engineer roles.

No public dataset covers that whole lifecycle, so the project combines real and synthetic data:

- **DataCo Smart Supply Chain** is the real backbone: about 180,519 order lines from Jan 2015 to Jan 2018 (CC BY 4.0).
- **Python-generated synthetic data** fills procurement, bill of materials (BOM) and manufacturing, inventory, and finance. DataCo's real demand drives it, and every synthetic row is labelled as synthetic.

**Scope of the 3 weeks:**
1. Requirements
2. Conceptual, logical and physical ERP model
3. Dimensional model
4. Data warehouse: SQL Server + SSIS
5. Five Power BI dashboards

The cloud move (Azure Data Factory (ADF) + Snowflake) and ML come later.

## 2. Team and domain ownership

Everyone works in every phase. Each member is the **domain expert** for one area: they own its business rules, KPI definitions, synthetic-data assumptions, star schemas and dashboard, and review anything that touches it. Each of us can then show one domain end to end in our portfolio, from requirements through to the dashboard.

| Member | Domain expert for | ERP schemas | Dashboards | Also leads |
|---|---|---|---|---|
| Niraj Mehta | **Supply chain** (inventory, manufacturing, sales and distribution) and **finance where it meets supply chain** (inventory valuation, COGS, standard costs, production variances, freight) | sales, inv, mfg, ref | Supply Chain Performance; domain review of Inventory Analytics | Data engineering platform: repo, CI, `efgen` framework and loads, SSIS framework and deployment; later Phase 7 |
| Ishan Waghmare | **Finance** (GL, AP/AR accounting, budget, cash, financial statements) | fin | Financial Performance; coordinates Executive Overview | Shared Power BI semantic model; reconciliation checks |
| Akansha Rawat | **Procurement** (suppliers, procure-to-pay, three-way match, supplier performance, replenishment) | proc | Procurement Analytics; builds Inventory Analytics | Requirements pack: charter, scenario, traceability matrix, user-acceptance testing |

The domains and Niraj's data engineering lead are team decisions. The "also leads" items for Ishan and Akansha, and who builds Inventory Analytics, are proposals. Inventory Analytics goes to Akansha to balance the workload: reorder needs and stockouts are procurement-facing, and Niraj stays its domain reviewer.

**Phase owners** keep their phase file current and run its gate demo (proposal):

| Phase | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
|---|---|---|---|---|---|---|---|---|---|
| Owner | Niraj | Akansha | Ishan | Akansha | Niraj | Ishan | Ishan | Niraj | to be assigned |

**Who does what in each phase:**

| Phase | Niraj (supply chain + platform) | Ishan (finance) | Akansha (procurement) |
|---|---|---|---|
| 0 Setup & profiling | Repo, CI, environments, `efgen download`; profile fulfillment and demand columns | Profile financial columns: sales, discounts, profit, implied unit cost, order statuses | Profile the product/category hierarchy (make/buy candidates); start charter |
| 1 Requirements | Plan-to-Produce and Order-to-Cash process maps; supply-chain and inventory KPIs; make/buy list; BOM templates | Record-to-Report process map; finance KPIs; chart of accounts; posting rules; revenue-recognition and AR rules | Procure-to-Pay process map; procurement KPIs; supplier profiles, payment terms, three-way-match tolerances; charter, scenario doc, traceability matrix |
| 2 ERP model | `sales`, `inv`, `mfg`, `ref` schemas | `fin` schema; integrates and deploys all DDL | `proc` schema |
| 3 Dimensional model | Sales, inventory and production facts; item, location, geography, customer, ship-mode, order-profile dimensions | GL, budget and open-items facts; GL-account and cost-center dimensions | Procure-to-pay facts; supplier dimension; bus matrix and warehouse DDL integration |
| 4 Generator | Framework (CLI, seeds, manifest, validation, load, `dw build`); DataCo normalization; item/location master data; demand; inventory ledger; manufacturing (slice B) | Posting engine; slice C (operating expenses, payroll, depreciation, budget, AR and receipts, cash, close); finance validation checks | Procurement module: suppliers and approved lists, reorder-point POs, receipts, invoices, payments, planted anomalies; raw-material POs from MRP (slice B) |
| 5 Warehouse + ETL | SSIS framework (master, extract, logging), SSISDB, SQL Agent, incremental demo; supply-chain procedures | Finance procedures and SSIS packages; reconciliation checks (trial balance, subledgers, roll-forward) | Procure-to-pay procedures, DQ checks and SSIS packages |
| 6 Power BI | Supply Chain Performance; review of Inventory Analytics | Shared semantic model; Financial Performance; Executive Overview (coordinates, everyone adds tiles) | Procurement Analytics; Inventory Analytics; user-acceptance testing |

**Machines:**

| Machine | Used for |
|---|---|
| Niraj's Windows PC | Integration environment: SQL Server 2022 Developer (`EF_ERP`, `EF_DW`, the SSIS catalog SSISDB, SQL Agent), SSMS, Visual Studio + SSIS, Power BI Desktop |
| Akansha's and Ishan's Azure Windows VMs (one each, Azure for Students credit, auto-shutdown; a few dollars a day) | Power BI Desktop, Visual Studio + SSIS for their own packages, and SQL Server 2022 Developer holding a copy of the warehouse. Set up by D5–D6. |
| Everyone's laptop | SQL Server 2022 in Docker for SQL development; Python 3.12 via `uv` for `efgen` |

Any machine can rebuild the warehouse without SSIS by running `efgen dw build`, which executes the same T-SQL procedures SSIS calls. SSIS stays the official pipeline: it handles orchestration, logging, incremental runs and scheduling.

## 3. Goals, non-goals, anti-goals

**Goals**
- **One coherent dataset.** Every synthetic number traces to a business event, and finance reconciles to operations:
  - accounts payable (AP), accounts receivable (AR) and inventory subledgers equal their GL control accounts
  - the trial balance nets to zero in every period
- **A documented model at every stage**, plus repeatable ETL that runs both full and incremental loads.
- **The five dashboards in Appendix A**, with every KPI cross-checked against an independent SQL query (a "tie-out").
- **A local system that moves to ADF + Snowflake later** and produces the same numbers there.

**Non-goals (v1):** live ERP integration, real-time/streaming, multi-currency, audited financial statements, machine-level production scheduling, ML models, DataSF/USAspending integration.

**Anti-goals:**
- synthetic results presented as real-world facts
- joining unrelated public datasets on similar-looking names
- tables that load but don't reconcile
- moving to the cloud before the local system works

## 4. Decisions

| Area | Decision | Made by | Why / note |
|---|---|---|---|
| Backbone data | DataCo: Kaggle `shashwatwork/dataco-smart-supply-chain-for-big-data-analysis`, a mirror of Mendeley v5 | Team | |
| Manufacturing scope | **Hybrid make + buy.** Equipment-type lines are made in-house with BOMs. Brand-heavy lines are bought as finished merchandise. | Team | The per-product list is fixed in Phase 1 from the profiled categories. |
| Timeline | Phases 0–6 in 15 working days, full time; Phases 7–8 afterwards | Team | |
| Team model | Everyone works in every phase. Domain experts: Niraj for supply chain + finance, Ishan for finance, Akansha for procurement. Niraj leads the data engineering platform. | Team | Phase owners and the per-phase split (§2) are proposals. |
| Local stack | Niraj's Windows PC runs SQL Server 2022, SSIS, SSMS and Power BI Desktop. Akansha and Ishan each get an Azure Windows VM. Development uses SQL Server 2022 in Docker. | PC: team. VMs and version pin: proposal. | All three build Power BI pages and SSIS packages in weeks 2–3. |
| Cloud stack (later) | ADF for ingestion and orchestration; Snowflake as the warehouse | Team | "Azure Data Warehouse for ETL" is read as ADF. |
| Architecture | **ERP-first:** a normalized (3NF) operational database `EF_ERP`, loaded by SSIS into a star-schema warehouse `EF_DW` | Proposal | Gives the physical model a real home and SSIS real work. |
| ETL style | **T-SQL-first:** transformation logic lives in stored procedures. SSIS handles extraction, orchestration, incremental watermarks, logging, error handling and scheduling. | Proposal | Keeps Windows-only work small, lets every machine build the warehouse, and ports directly to Snowflake. |
| Synthetic method | **Demand-driven simulation**, deterministic: one fixed random seed reproduces the same data | Proposal | It's the only method whose numbers reconcile. |
| Build order | Design all modules in week 1 (Phases 1–3), then build slices **A → C → B** (finance before manufacturing) | Slicing: proposal. Order: team. | If time runs short, finance is protected. |
| Other PDF sources | P3/P4 are used only as references for table design and anomaly patterns. DataSF/USAspending are deferred. | Proposal | Keeps v1 to one coherent company. |
| Time window | Opening balances on 2014-12-31; activity from 2015-01-01 to 2018-01-31; fiscal year = calendar year | Proposal | Matches DataCo. Profiling confirms the exact date span. |
| Currency | USD only | Proposal | |
| Locations | 1 plant + 5 regional distribution centers (DCs), one per DataCo market | Proposal | Enables warehouse-utilization and regional KPIs. |
| Profit source of truth | The GL. Standard costs are calibrated to the unit cost implied by DataCo's figures, and DataCo's own profit columns are reconciled against the GL. | Proposal | Avoids having two competing "profit" numbers. |
| Python | 3.12, managed with `uv` | Proposal | The Mac's default 3.14 is ahead of some data libraries. |

## 5. Architecture

```
 Kaggle DataCo CSVs --> data/raw/ (immutable) + data/manifests/ (sha256, rows, license)
                          |
        efgen (Python): clean + normalize DataCo, simulate synthetic operations  <-- config/
                          |  one CSV per ERP table + run manifest
                          v  efgen load --as-of <date>
        EF_ERP   SQL Server, 3NF   [ref | sales | proc | mfg | inv | fin]        <- physical model
                          |  SSIS: extract (watermarks) -> calls T-SQL procedures (SCD1/2, facts,
                          |        snapshots) -> data-quality (DQ) checks; logging + error handling
                          v
        EF_DW    stg -> dw (facts + conformed dims) -> rpt (views) | etl | dq    <- dimensional model
                          v
        Power BI semantic model (PBIP/TMDL) --> 5 dashboards

 Later (Phase 7): EF_ERP on Azure SQL DB --ADF--> ADLS Gen2 --> Snowflake RAW -> CORE -> MART --> Power BI
```

This matches the research PDF's bronze/silver/gold layers: raw files = Bronze, `EF_ERP` = Silver, `EF_DW` = Gold.

## 6. Tools by phase

| Phase | Primary tools | Where |
|---|---|---|
| 0 Setup & profiling | Git/GitHub, Docker, uv, Kaggle API, pandas, ydata-profiling | any; installs on Niraj's PC |
| 1 Requirements | Markdown, draw.io (process maps), CSV (KPI dictionary, traceability matrix) | any |
| 2 ERP model | DBML / dbdiagram.io, T-SQL DDL, VS Code MSSQL or SSMS | any |
| 3 Dimensional model | Bus matrix, DBML, T-SQL DDL, source-to-target mapping (CSV) | any |
| 4 Generator | Python 3.12, pandas, numpy, Faker, pydantic, typer, pytest, bcp | any |
| 5 Warehouse + ETL | T-SQL procedures, SSIS (Visual Studio), SSISDB, SQL Agent, sqlfluff | procedures: any. SSIS: Windows (PC/VMs). |
| 6 Power BI | Power BI Desktop (PBIP/TMDL + PBIR pages), DAX Studio | Windows (PC/VMs) |
| 7 Cloud | ADF, ADLS Gen2, Azure SQL DB, Snowflake, optional Terraform | any |
| 8 ML | scikit-learn/XGBoost, statsmodels, OR-Tools, MLflow | any |

## 7. Schedule: 15 working days to Phase 6

### Week 1: design + foundations

| Day | Niraj | Ishan | Akansha |
|---|---|---|---|
| D1 | Repo, board, CI skeleton; Windows PC installs; Docker SQL Server; `efgen download` + manifest | Docker SQL Server; profile financial columns | Docker SQL Server; profile the product/category hierarchy; start charter |
| D2 | Profile fulfillment + demand; merge the profile report (**Phase 0 exit**); `efgen` skeleton | Record-to-Report process map; finance personas + KPIs | Charter + scenario doc; Procure-to-Pay process map; procurement persona + KPIs |
| D3 | Plan-to-Produce + Order-to-Cash maps; supply-chain and inventory KPIs; make/buy list (with Akansha) | Chart of accounts; posting rules; revenue-recognition + AR rules | Supplier profiles, payment terms, three-way-match tolerances; traceability matrix |
| D4 | All (morning): conceptual + logical model workshop. Afternoon: `sales`/`inv`/`mfg`/`ref` DDL; BOM templates | Afternoon: `fin` DDL; integrate + deploy all ERP DDL (**Phase 2 exit**) | Afternoon: `proc` DDL; finalize configs (**Phase 1 exit**) |
| D5 | All (morning): bus matrix + conformed dimensions workshop. Afternoon: supply-chain star schemas + source-to-target mapping (STTM); DataCo normalization module | Finance star schemas + STTM | Procure-to-pay star schemas + STTM; integrate warehouse DDL (**Phase 3 exit**); set up Azure VM |

- **End of D3 (all):** KPI dictionary sign-off.
- **Gate D5:** design is frozen for Phases 0–3. Any later change goes through a pull request plus an ADR.

### Week 2: slice A, then slice C

| Day | Niraj | Ishan | Akansha |
|---|---|---|---|
| D6 | Master data (items, locations, capacity, opening stock); demand; inventory ledger | Posting engine for slice A events; set up Azure VM | Suppliers + approved lists; reorder-point POs (buy items + stand-in contract manufacturer) |
| D7 | Slice A integration: shipments issue stock; `efgen load`; validation passing (with all); SSIS framework (master, extract, logging) | Finance validation checks (trial balance, subledgers); GL-account and cost-center dimension procedures | Receipts, invoices, payments, planted anomalies; supplier dimension + procure-to-pay fact procedures |
| D8 | Supply-chain procedures (date, item with SCD2, geography, customer, sales fact, inventory movement + daily snapshot); `efgen dw build` runner | Slice C: operating expenses, payroll, depreciation, AR + customer receipts | Procure-to-pay accumulating snapshot; procurement DQ checks + SSIS packages |
| D9 | SSIS full run of slice A; deploy to SSISDB; shared model skeleton (with Akansha); Supply Chain Performance page | Slice C: budget, cash, month-end close; GL fact procedure | Procurement Analytics page; procurement KPI tie-outs |
| D10 | Supply Chain tie-outs; SQL Agent job; incremental-load scaffolding | Slice C passing validation and loaded; budget + open-items facts; reconciliation checks; shared semantic model v1 (finance tables, model standards) | Procurement page finished; start Inventory Analytics (DC stock) |

**Gate D10:** slices A + C pass validation and are loaded into the warehouse. Procurement and Supply Chain dashboards are tied out.

### Week 3: slice B, then finish

| Day | Niraj | Ishan | Akansha |
|---|---|---|---|
| D11 | Slice B: BOM explosion / MRP, production orders, material issues, completions, plant → DC transfers | Financial Performance page; finance SSIS packages | Raw-material POs from MRP; Inventory Analytics page |
| D12 | Slice B integration: stand-in supplier replaced; full regeneration; determinism check; production fact procedure | Production postings (work-in-progress, variances) with Niraj; Executive Overview (everyone adds tiles) | Inventory page with raw materials and work-in-progress; row-level security (RLS) roles |
| D13 | SSIS full rerun of A + B + C; month-by-month incremental demo (at least 3 months) + SCD2 demo; runbook | Full reconciliation suite on final data; Financial page tie-outs | Inventory tie-outs (Niraj reviews); performance pass |

- **D14 (all three):** tie out every KPI on all 5 dashboards for 3 sample months; fix defects; user-acceptance testing against the traceability matrix, led by Akansha.
- **D15 (all three):** phase result logs, runbook, data cards, ADRs, README, screenshots and a recorded walkthrough; retro; prep list for Phase 7.

**Gate D15:** Phases 0–6 complete.

**If we fall behind (finance stays protected):**
1. If slice B isn't passing by the end of D12, ship a simpler slice B: one-level BOMs, production quantity matched exactly to demand, and no MRP lot sizing or supplier splits.
2. Cut next, in this order:
   - the procure-to-pay and open-items snapshot tables become views
   - the incremental demo shrinks to 1 month
   - the second RLS role is dropped

**Capacity:** the split above adds up to about 49 person-days against the 45 available. The cut list covers the gap, and Claude Code can speed up the code-heavy work.

**Daily rhythm:**
- 15-minute standup
- end-of-day integration on `main`: generate → load → `dw build` → DQ
- every pull request reviewed by one teammate; the domain expert reviews anything touching their domain
- a short demo at each gate (D5, D10, D15)

**Calendar:** if we start Monday 2026-12-14, gate D10 falls on Dec 25 and gate D15 on Jan 1. Shift those days or add days to the window.

## 8. Phases

Each phase has its own file in this folder. The phase file holds the scope, the who-does-what split, exit criteria and key decisions, plus the **detailed plan**, which is written when the phase starts.

| Phase | Objective | Owner | Days | File |
|---|---|---|---|---|
| 0 Setup & DataCo profiling | Working environments, DataCo downloaded with provenance, and a profile that sets the cleansing rules | Niraj | D1–D2 | [PHASE_0_SETUP_AND_PROFILING.md](PHASE_0_SETUP_AND_PROFILING.md) |
| 1 Requirements | Business scenario, process maps, a signed-off KPI dictionary and business-rule configs | Akansha | D1–D4 | [PHASE_1_REQUIREMENTS.md](PHASE_1_REQUIREMENTS.md) |
| 2 ERP data model | Conceptual, logical and physical ERP model; `EF_ERP` DDL deployed | Ishan | D3–D4 | [PHASE_2_ERP_DATA_MODEL.md](PHASE_2_ERP_DATA_MODEL.md) |
| 3 Dimensional model | Bus matrix, star schemas, SCD policy, source-to-target mapping; `EF_DW` DDL | Akansha | D5 | [PHASE_3_DIMENSIONAL_MODEL.md](PHASE_3_DIMENSIONAL_MODEL.md) |
| 4 Synthetic data generator | `efgen` generates reconciled synthetic ERP data in slices A → C → B and loads `EF_ERP` | Niraj | D2–D12 | [PHASE_4_SYNTHETIC_DATA_GENERATOR.md](PHASE_4_SYNTHETIC_DATA_GENERATOR.md) |
| 5 Warehouse + SSIS ETL | Warehouse procedures, SSIS pipelines and the DQ suite; full and incremental runs pass | Ishan | D7–D13 | [PHASE_5_DATA_WAREHOUSE_AND_ETL.md](PHASE_5_DATA_WAREHOUSE_AND_ETL.md) |
| 6 Power BI | Shared semantic model and the five dashboards, every KPI tied out | Ishan | D9–D15 | [PHASE_6_POWER_BI.md](PHASE_6_POWER_BI.md) |
| 7 Cloud migration | The same system on ADF + Snowflake, with matching numbers | Niraj | after D15 | [PHASE_7_CLOUD_MIGRATION.md](PHASE_7_CLOUD_MIGRATION.md) |
| 8 AI/ML | Forecasting, risk and anomaly models built on warehouse features | to be assigned | later | [PHASE_8_AI_ML.md](PHASE_8_AI_ML.md) |

## 9. Documentation structure

```
Enterprise Flow/
├─ PROJECT_PLAN.md                                  this document
├─ PHASE_0_SETUP_AND_PROFILING.md
├─ PHASE_1_REQUIREMENTS.md
├─ PHASE_2_ERP_DATA_MODEL.md
├─ PHASE_3_DIMENSIONAL_MODEL.md
├─ PHASE_4_SYNTHETIC_DATA_GENERATOR.md
├─ PHASE_5_DATA_WAREHOUSE_AND_ETL.md
├─ PHASE_6_POWER_BI.md
├─ PHASE_7_CLOUD_MIGRATION.md
├─ PHASE_8_AI_ML.md
└─ Project_Foundation_and_Dataset_Research_v1.pdf
```

Every phase file follows the same format:

```
# Phase N: <Title>
| Status | Owner | Days | Depends on |
## Objective
## Who does what
## Timeline
## Scope and deliverables
## Exit criteria
## Detailed plan        <- written when the phase starts: numbered tasks, each with owner, files, inputs and outputs, exact commands and a verification step
## Why (key decisions)
## Verification results <- filled in at phase end: checks run, results, evidence
## Issues and known data-quality behaviors
```

## 10. Engineering conventions

These rules apply to all code and SQL in the repo. The phase files refer to them.

| # | Area | Convention |
|---|---|---|
| a | Validation and DQ checks | Every check has a severity: INFO, WARNING or CRITICAL. Each run writes a JSON report whose overall result is CONTINUE, ALERT or HALT, and any CRITICAL failure halts. `efgen validate` and the warehouse DQ suite both work this way. |
| b | Plausibility checks | Rule-based, IQR and z-score checks flag values outside expected ranges. Rows that fail are quarantined with the reason, never silently dropped. |
| c | Synthetic data | Every calibration and assumption is recorded in a table with its source and rationale. One root random seed spawns a child seed per module, so one seed reproduces the whole dataset. Every synthetic row carries `source_system = 'SYNTH'`. |
| d | Configuration | Settings come from environment variables: `.env` stays out of git, and `.env.example` lists every variable. Settings are validated at startup, and no log or summary prints a secret. |
| e | Tests | `tests/` mirrors the `src/efgen/` package layout. A small row-builder helper creates test rows and overrides only the fields a test cares about. |
| f | CI | Runs only when relevant paths change, cancels superseded runs and caches dependencies. Checks: ruff, pytest with coverage, the determinism check, sqlfluff (T-SQL), and the ERP DDL deploy plus a sample load on a SQL Server service container. |
| g | Incremental loads | `MERGE` on business keys with hash-based change detection: T-SQL in Phase 5, Snowflake SQL in Phase 7. |
| h | Documentation | Phase files follow the format in §9. Each dataset gets a data card, the ETL gets a runbook, and each phase records its known data-quality behaviors. |

## 11. Repository layout

```
Enterprise Flow/  (git repo root)
├─ README.md, PROJECT_PLAN.md, PHASE_0 … PHASE_8 *.md
├─ docs/   adr/  data/  requirements/  data-model/  dimensional/  etl/  bi/  cloud/
├─ config/                    efgen.yaml, item_classification.csv, bom_templates.yaml, supplier_profiles.yaml,
│                             chart_of_accounts.csv, posting_rules.csv, country_map.csv
├─ src/efgen/                 dataco/ master/ planning/ procurement/ manufacturing/ inventory/ finance/
│                             validate/ load/ dw/ cli.py
├─ tests/                     pytest, mirrors src/efgen
├─ sql/erp/ sql/dw/ sql/dq/   numbered DDL, procedures, views, DQ tests
├─ etl/ssis/  etl/adf/        SSIS solution; ADF JSON (Phase 7)
├─ snowflake/                 Phase 7
├─ bi/powerbi/                PBIP project
├─ notebooks/                 profiling, calibration, exploratory analysis
├─ infra/                     docker-compose.yml (SQL Server 2022); terraform/ later
├─ data/                      raw/ and generated/ are gitignored; manifests/ is committed
├─ .github/workflows/ci.yml   ruff, pytest, determinism check, sqlfluff (tsql),
│                             ERP DDL + sample load on a SQL Server service container
└─ pyproject.toml, uv.lock, .env.example
```

## 12. Portfolio evidence per member

Each member can show their domain end to end, plus the platform pieces they built.

| Member | End-to-end domain story | Extra technical evidence |
|---|---|---|
| Niraj | Supply chain: process maps → `sales`/`inv`/`mfg` schemas → demand, inventory and manufacturing simulation → supply-chain stars → Supply Chain dashboard | `efgen` framework, CI, SSIS framework, SSISDB/SQL Agent, incremental ETL; Phase 7 cloud |
| Ishan | Finance: chart of accounts and posting rules → `fin` schema → posting engine and record-to-report simulation → finance stars → Financial Performance + Executive dashboards | Reconciliation framework (trial balance, subledgers), shared semantic model, DAX time intelligence |
| Akansha | Procurement: procure-to-pay map → `proc` schema → procurement simulation with planted anomalies → procure-to-pay stars → Procurement + Inventory dashboards | Charter, traceability matrix, three-way-match logic, user-acceptance testing, RLS |

## 13. Risks

| Risk | Mitigation |
|---|---|
| 3-week compression (~49 person-days planned vs 45 available) | Design frozen at D5; slices overlap rather than wait on each other; finance-first cut list in §7; daily integration; Claude Code assistance |
| Niraj carries the platform plus supply chain | Procurement replenishment and Inventory Analytics moved to Akansha; SSIS packages split by domain; procedures do the heavy lifting |
| Windows-only tools | SSIS and Power BI run on Niraj's PC and the two Azure VMs; `efgen dw build` lets any machine build the warehouse |
| The SQL Server image is x86-only and runs through Rosetta on Apple Silicon | Pin version 2022; if it's unstable, connect to Niraj's PC instead |
| Merge conflicts in shared files (SSIS `.dtproj`, PBIP) | One owner per shared file; per-domain package and page folders; PBIR page format |
| The synthetic data's realism gets challenged | Calibrate to DataCo (demand, seasonality, unit cost); document each assumption; label synthetic rows |
| Gate days fall on holidays if we start Dec 14 | Shift the gates or extend the window |

## 14. Verification

- **Generator:**
  - `uv run pytest` passes
  - `efgen validate` reports no CRITICAL failures
  - two runs with the same seed produce identical manifest checksums (checked in CI)
- **ERP:** DDL deploys from scratch in Docker and on Niraj's PC; loaded row counts match the manifest.
- **Warehouse:** an SSIS full run, then at least 3 month-by-month incremental runs; the `sql/dq` suite passes:
  - trial balance = 0
  - ERP and warehouse counts and totals match
  - inventory roll-forward holds
  - SCD2 history is consistent
- **Power BI:** a KPI tie-out sheet for 3 sample months, re-run after every slice; RLS checked with "View as".
- **Gate demos** on D5, D10 and D15.

## 15. Next steps

1. At kickoff (D1), write the detailed plans for Phases 0 and 1 into their files. Phase 2's is written by D3, and each later phase's the day before it starts.
2. Confirm or change the proposals (phase owners, who builds Inventory Analytics, Azure VMs, semantic-model owner) and record any change as an ADR.
3. Start Phase 0.

## 16. Details decided during implementation

- exact columns and data types
- BOM recipes and the raw-material list
- supplier count, distributions and rates (start from ~50 suppliers and ~50 raw materials)
- chart-of-accounts detail
- DAX implementations
- which attributes get SCD1 vs SCD2 within the policy
- dashboard visual design

## Appendix A: Dashboard KPI list (from the team's dashboard plan)

| Dashboard | KPIs | Completed in slice | Domain | Data origin |
|---|---|---|---|---|
| 1. Financial Performance | Total Revenue; Total Expenses; Gross Profit; Net Profit; Gross Profit Margin; Monthly Cash Flow; Budget vs Actual; Accounts Payable and Receivable | C | Ishan | Revenue comes from DataCo sales through the GL; the rest is synthetic |
| 2. Procurement Analytics | Total Procurement Spend; Supplier-wise Spend; Purchase Order Status; Purchase Price Variance; Supplier On-Time Delivery; Invoice Matching Exceptions; Supplier Performance Score | A | Akansha | Synthetic |
| 3. Inventory Analytics | Inventory Value; Inventory Turnover; Stock Aging; Slow-Moving Inventory; Stockout Rate; Reorder Requirements; Warehouse Utilization | B (DC stock already from A) | Niraj (built by Akansha) | Synthetic, driven by DataCo demand |
| 4. Supply Chain Performance | Order Fulfillment Rate; Average Lead Time; On-Time Delivery; Shipping Costs; Supplier Reliability; Product Demand; Regional Performance | A | Niraj | DataCo (fulfillment, demand, regions) + synthetic (freight, suppliers) |
| 5. Executive Overview | Revenue and Profitability; Procurement Spend; Inventory Investment; Cash Position; Supplier Risk; Operational Efficiency; Financial and Operational Trends | C (production measures need B) | All (Ishan coordinates) | Mixed |

**Proposed definitions**, finalized in the Phase 1 KPI dictionary:

| KPI | Proposed definition |
|---|---|
| Warehouse Utilization | Occupied pallet positions ÷ capacity, per DC per day |
| Stockout Rate | Share of item × DC days with zero available stock, plus the share of order lines that needed an expedite |
| Supplier Performance Score | Weighted mix of on-time delivery, quality acceptance, invoice accuracy and price variance |
| Supplier Risk | Operational risk only: performance trend, spend concentration (category share, HHI), single-source items, lead-time variability. No credit or default claims. |
| Operational Efficiency | Production yield, on-time production completion, order cycle time, fulfillment cost per order. No labor/machine-hour efficiency (OEE). |
| Average Lead Time | Shown separately for customer order-to-delivery (DataCo) and supplier PO-to-receipt (synthetic) |
| Order Fulfillment Rate | Orders shipped complete and not canceled ÷ all orders. The status rule is confirmed in Phase 1. |
| Monthly Cash Flow / Cash Position | Movements on the GL cash accounts, grouped by direct-method category |
