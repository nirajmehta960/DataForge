# DataForge: Project Plan

*Integrated Financial, Procurement and Supply Chain Intelligence for Manufacturing and Distribution (Idea 1)*

**Team:** three members, each holding one domain role (see §2).
**Target:** Phases 1–3 in 3 weeks (15 working days), full time. The team finishes Phase 3 (Power BI) before starting anything else; Phases 4 (cloud) and 5 (AI/ML) start only after Phase 3 is complete, with no fixed date.
**Related:**
- `Project_Foundation_and_Dataset_Research_v1.pdf`: dataset research and the Idea 1 definition
- [docs/requirements/business_requirements.md](docs/requirements/business_requirements.md): business and functional requirements
- [docs/requirements/data_dictionary_and_source_mapping.md](docs/requirements/data_dictionary_and_source_mapping.md): sources, entities, source-to-target mapping and synthetic-data requirements
- one file per phase in this folder (see §8)

> In the decision tables, **Team** means agreed by the team and **Proposal** means suggested during planning. Confirm or change proposals at kickoff, and record any change as an architecture decision record (ADR).

## 1. Context

DataForge is a team portfolio project implementing **Idea 1** from `Project_Foundation_and_Dataset_Research_v1.pdf`. It models one fictional sporting-goods manufacturer-distributor whose procurement, inventory, manufacturing, sales and finance data connect end to end, from a supplier purchase order (PO) to a light general ledger (GL). One project then gives evidence for business analyst, data analyst, data engineer and BI engineer roles, and later for ML engineer roles.

Three business processes connect the departments:
- **Procure-to-pay:** requirement, PO, goods receipt, supplier invoice, supplier payment.
- **Inventory-to-operations:** material availability, material issue, production, material return, finished-goods receipt.
- **Order-to-cash:** customer order, picking and shipment, delivery, customer invoice, customer receipt.

Finance is not a separate process. Every event in the three processes, plus monthly operating expenses, posts to the light GL, so finance reconciles to operations.

No public dataset covers that whole lifecycle, so the project combines real and synthetic data:

- **DataCo Smart Supply Chain** is the real backbone: about 180,519 order lines from Jan 2015 to Jan 2018 (CC BY 4.0).
- **Python-generated synthetic data** fills procurement, bill of materials (BOM) and manufacturing, inventory, and finance. DataCo's real demand drives it, and every synthetic row is labelled as synthetic.

**Scope of the 3 weeks:**
1. Requirements
2. Conceptual, logical and physical ERP model
3. Dimensional model
4. Synthetic data generator
5. Data warehouse: SQL Server + SSIS
6. Five Power BI dashboards

The cloud move (Azure Data Factory (ADF) + Snowflake) and ML come after Phase 3.

## 2. Team and domain ownership

Everyone works in every phase. Each member holds one **domain role**: they own the domain's business rules, KPI definitions, synthetic-data assumptions, star schemas and dashboard, and review anything that touches it. Each of us can then show one domain end to end in our portfolio, from requirements through to the dashboard. Committed documents name roles, never people.

| Role | Domain | ERP schemas | Dashboards | Also leads |
|---|---|---|---|---|
| Supply chain lead | **Supply chain** (inventory, manufacturing, sales and distribution) and **finance where it meets supply chain** (inventory valuation at weighted average cost, COGS, production yield and scrap cost, freight) | sales, inv, mfg, ref | Supply Chain Performance; domain review of Inventory Analytics | Data engineering platform: repo, CI, `dfgen` framework and loads, SSIS framework and deployment; later Phase 4 |
| Finance lead | **Finance** (light GL, AP/AR, operating expenses, budget, cash) | fin | Financial Performance; coordinates Executive Overview | Shared Power BI semantic model; reconciliation checks |
| Procurement lead | **Procurement** (suppliers, procure-to-pay, three-way match, supplier performance, replenishment) | proc | Procurement Analytics; builds Inventory Analytics | Requirements pack: business requirements, scenario, traceability matrix, user-acceptance testing |

The domain roles and the supply chain lead's data engineering lead are team decisions. The "also leads" items for the finance and procurement leads, and who builds Inventory Analytics, are proposals. Inventory Analytics goes to the procurement lead to balance the workload: reorder needs and stockouts are procurement-facing, and the supply chain lead stays its domain reviewer.

**Phase owners** keep their phase file current and run its gate demo (proposal):

| Phase | 1 Setup | 1 Requirements | 1 ERP model | 2 Dimensional model | 2 Generator | 3 Warehouse | 3 Power BI | 4 Cloud | 5 AI/ML |
|---|---|---|---|---|---|---|---|---|---|
| Owner | Supply chain lead | Procurement lead | Finance lead | Procurement lead | Supply chain lead | Finance lead | Finance lead | Supply chain lead | to be assigned |

**Who does what in each phase:**

| Phase | Supply chain lead (supply chain + platform) | Finance lead | Procurement lead |
|---|---|---|---|
| 1 Setup & profiling | Repo, Python environment, `dfgen` skeleton and `dfgen download`; DataCo calibration profile | Install SQL Server 2022 + SSMS + Power BI Desktop on Windows (or review finance calibration figures) | Install SQL Server 2022 + SSMS + Power BI Desktop on Windows; review product calibration figures; start the requirements update |
| 1 Requirements | Inventory-to-operations and order-to-cash process maps; supply-chain and inventory KPIs; make/buy list; BOM templates; reason codes | Finance KPIs; chart of accounts; posting rules; revenue-recognition, AR and budget rules | Procure-to-pay process map; procurement KPIs; supplier profiles, payment terms, three-way-match tolerances; business requirements, scenario doc, traceability matrix |
| 1 ERP model | `sales`, `inv`, `mfg`, `ref` schemas | `fin` schema; integrates and deploys all DDL | `proc` schema |
| 2 Dimensional model | Sales, inventory and production facts; item, location, geography, customer, ship-mode, order-profile dimensions | GL, budget and open-items facts; GL-account and cost-center dimensions | Procure-to-pay facts; supplier dimension; bus matrix and warehouse DDL integration |
| 2 Generator | Builds every module: framework, synthetic price drift, master data, demand, daily stock simulation, manufacturing (slice B), finance (slice C), source extracts | Reviews slice C (invoices, receipts, payments, operating expenses, budgets) | Reviews suppliers, purchasing rules, and three-way-match exceptions |
| 3 Warehouse + ETL | SSIS framework (master, extract, logging), SSISDB, SQL Agent, incremental demo; supply-chain procedures | Finance procedures and SSIS packages; reconciliation checks (trial balance, subledgers, roll-forward) | Procure-to-pay procedures, DQ checks and SSIS packages |
| 3 Power BI | Supply Chain Performance; review of Inventory Analytics | Shared semantic model; Financial Performance; Executive Overview (coordinates, everyone adds tiles) | Procurement Analytics; Inventory Analytics; user-acceptance testing |

**Machines:**

| Machine | Used for |
|---|---|
| Integration PC (the supply chain lead's Windows PC) | Integration environment: SQL Server 2022 Developer (`DF_ERP`, `DF_DW`, the SSIS catalog SSISDB, SQL Agent), SSMS, Visual Studio + SSIS, Power BI Desktop |
| Two Azure Windows VMs, one each for the finance and procurement leads (Azure for Students credit, auto-shutdown; a few dollars a day) | Power BI Desktop, Visual Studio + SSIS for their own packages, and SQL Server 2022 Developer holding a copy of the warehouse. Set up by D5–D6. |
| Everyone's laptop | Python 3.12 via `uv` for `dfgen`; SQL Server 2022 Developer, SSMS, and Power BI Desktop on Windows (no Docker needed) |

Any machine can rebuild the warehouse without SSIS by running `dfgen dw build`, which executes the same T-SQL procedures SSIS calls. SSIS stays the official pipeline: it handles orchestration, logging, incremental runs and scheduling.

## 3. Goals, non-goals, anti-goals

**Goals**
- **One coherent dataset.** Every synthetic number traces to a business event, and finance reconciles to operations:
  - accounts payable (AP), accounts receivable (AR) and inventory subledgers equal their GL control accounts
  - the trial balance nets to zero in every period
- **A documented model at every stage**, plus repeatable ETL that runs both full and incremental loads.
- **The five dashboards in Appendix A**, with every KPI cross-checked against an independent SQL query (a "tie-out").
- **A local system that moves to ADF + Snowflake later** and produces the same numbers there.

**Non-goals (v1):** an operational ERP application (`DF_ERP` is a database of ERP-style records, not an application), live ERP integration, real-time/streaming, multi-currency, month-end close, depreciation, tax, audited financial statements, machine-level production scheduling, KPI targets, ML models, DataSF/USAspending integration.

**Anti-goals:**
- synthetic results presented as real-world facts
- joining unrelated public datasets on similar-looking names
- tables that load but don't reconcile
- moving to the cloud before the local system works

## 4. Decisions

| Area | Decision | Made by | Why / note |
|---|---|---|---|
| Project name | **DataForge.** Code identifiers follow the name: the `dfgen` tool and the `DF_ERP` and `DF_DW` databases. | Team | Replaces the working name Enterprise Flow. |
| Data source | **Fully synthetic.** `dfgen` generates every record for one US company from 2010 to 2019 with no macro events, as [synthetic_data_plan.md](docs/data/synthetic_data_plan.md) v0.3 defines. DataCo (Kaggle `shashwatwork/dataco-smart-supply-chain-for-big-data-analysis`, a mirror of Mendeley v5) supplies calibration figures only. | Team, 2026-12-19 | Simplified to focus on learning data engineering and AI/ML without macro-shock or regulatory overhead. |
| Business processes | **Three:** procure-to-pay, inventory-to-operations, order-to-cash. Finance figures come from invoices, receipts, payments, operating expenses and budgets. | Team | Matches the business requirements document. |
| Manufacturing scope | **Hybrid make + buy.** Equipment-type lines are made in-house with BOMs. Brand-heavy lines are bought as finished merchandise. Make-to-stock. | Team | The per-product list is fixed in Phase 1 from the profiled categories. |
| Ledger scope | **No general ledger in Phases 1 to 3.** The business requirements moved journal entries and the trial balance to future scope; finance KPIs are calculated from the finance tables. | Team | Keeps the project focused on learning the tools. |
| Inventory valuation | **Moving weighted average cost** per item per location, recalculated at every receipt. Issues, shipments and transfers out are valued at the current average. | Team | Replaces standard cost. |
| KPI targets | **None.** Dashboards show actuals, trends and comparison with the generated budget. | Team | No target is invented without a source. |
| Timeline | Phases 1–3 in 15 working days, full time; Phases 4–5 only after Phase 3 is complete | Team | |
| Team model | Everyone works in every phase. Domain roles: supply chain lead (supply chain + finance where it meets supply chain), finance lead, procurement lead. The supply chain lead also leads the data engineering platform. | Team | Phase owners and the per-phase split (§2) are proposals. |
| Local stack | SQL Server 2022 Developer, SSMS, and Power BI Desktop on Windows. Data is loaded through SSMS / T-SQL (or Python) and visualized in Power BI Desktop. Docker and CI workflows are omitted until needed. | Team, 2026-12-19 | Keeps setup simple while focusing step by step through Power BI. |
| Cloud stack (later) | ADF for ingestion and orchestration; Snowflake as the warehouse | Team | "Azure Data Warehouse for ETL" is read as ADF. |
| Architecture | **ERP-first:** a normalized (3NF) operational database `DF_ERP`, loaded by SSIS into a star-schema warehouse `DF_DW` | Proposal | Gives the physical model a real home and SSIS real work. |
| ETL style | **T-SQL-first:** transformation logic lives in stored procedures. SSIS handles extraction, orchestration, incremental watermarks, logging, error handling and scheduling. | Proposal | Keeps Windows-only work small, lets every machine build the warehouse, and ports directly to Snowflake. |
| Synthetic method | **Hybrid demand-driven simulation**, deterministic: demand is generated in bulk, stock is simulated day by day, money is generated in bulk from the events. One seed reproduces the same files. Each run writes a clean truth dataset and dirty source extracts; the ETL loads the extracts into `DF_ERP`. | Team, 2026-12-18 | Only stock depends on the day before; see the "Why" section of [PHASE_4_SYNTHETIC_DATA_GENERATOR.md](PHASE_4_SYNTHETIC_DATA_GENERATOR.md). |
| Build order | Design all modules in week 1 (Phase 1 and the Phase 2 dimensional model), then build slices **A → C → B** (finance before manufacturing) | Slicing: proposal. Order: team. | If time runs short, finance is protected. |
| Other PDF sources | DataSF purchasing data is **excluded from the integrated model** and from Phases 1–3: it describes a different organization and shares no keys with DataCo. P3/P4 are used only as references for table design and anomaly patterns. USAspending is deferred. | Team | Keeps v1 to one coherent company. |
| Time window | Opening stock on 2009-12-31; activity from 2010-01-01 to 2019-12-31; fiscal year = calendar year | Team, 2026-12-19 | Ten continuous pre-pandemic years give clean trend, seasonality, and forecasting data. |
| Currency | USD only | Proposal | |
| Locations | 1 plant (Ohio) and 4 distribution centers (California, Texas, Pennsylvania, Georgia); each state is served by the nearest DC | Team, 2026-12-18 | Enables regional and warehouse KPIs. |
| Profit source of truth | Revenue from shipped order lines; cost from the moving weighted average cost of shipped stock; prices follow simple synthetic annual drift (synthetic data plan section 6.7) | Team, 2026-12-19 | One profit calculation, built in the warehouse, with no external index dependency. |
| Python | 3.12, managed with `uv` | Proposal | The Mac's default 3.14 is ahead of some data libraries. |

## 5. Architecture

```
 config/ (catalogue, suppliers, BOM, seasonality, dirty-data rates)
                          |
        dfgen generate (Python, one seed) --> data/generated/truth/     clean, one CSV per ERP table (tests only)
                          |              --> data/generated/extracts/  dirty monthly files from 3 source systems
                          |                  + dq_issue_log.csv + manifest.json
                          v  ETL: staging -> cleaning rules -> quarantine
        DF_ERP   SQL Server, 3NF   [ref | sales | proc | mfg | inv | fin]        <- physical model
                          |  SSIS: extract (watermarks) -> calls T-SQL procedures (SCD1/2, facts,
                          |        snapshots) -> data-quality (DQ) checks; logging + error handling
                          v
        DF_DW    stg -> dw (facts + conformed dims) -> rpt (views) | etl | dq    <- dimensional model
                          v
        Power BI semantic model (PBIP/TMDL) --> 5 dashboards

 Later (Phase 4): DF_ERP on Azure SQL DB --ADF--> ADLS Gen2 --> Snowflake RAW -> CORE -> MART --> Power BI
```

This matches the research PDF's bronze/silver/gold layers: source extracts = Bronze, `DF_ERP` = Silver, `DF_DW` = Gold.

## 6. Tools by phase

| Phase | Primary tools | Where |
|---|---|---|
| 1 Setup & profiling | Git/GitHub, uv, kagglehub, pandas, SQL Server 2022 + SSMS on Windows | Windows for SQL Server/SSMS |
| 1 Requirements | Markdown, draw.io (process maps), CSV (KPI dictionary, traceability matrix) | any |
| 1 ERP model | DBML / dbdiagram.io, T-SQL DDL, VS Code MSSQL or SSMS | any |
| 2 Dimensional model | Bus matrix, DBML, T-SQL DDL, source-to-target mapping (CSV) | any |
| 2 Generator | Python 3.12, pandas, numpy, pydantic, PyYAML, typer, pytest, ruff | any |
| 3 Warehouse + ETL | T-SQL procedures, SSIS (Visual Studio), SSISDB, SQL Agent, sqlfluff | procedures: any. SSIS: Windows (integration PC/VMs). |
| 3 Power BI | Power BI Desktop (PBIP/TMDL + PBIR pages), DAX Studio | Windows (integration PC/VMs) |
| 4 Cloud | ADF, ADLS Gen2, Azure SQL DB, Snowflake, optional Terraform | any |
| 5 ML | scikit-learn/XGBoost, statsmodels, OR-Tools, MLflow | any |

## 7. Schedule: 15 working days to Phase 3

### Week 1: design + foundations

| Day | Supply chain lead | Finance lead | Procurement lead |
|---|---|---|---|
| D1 | Repo, board, CI skeleton; integration PC installs; Docker SQL Server; `dfgen` skeleton; `dfgen download` + manifest | Docker SQL Server | Docker SQL Server; start the requirements update |
| D2 | DataCo calibration profile (**Phase 1 setup & profiling exit**); settings, random streams, reference content files | Finance personas + KPIs; budget rules | Business requirements + scenario doc; procure-to-pay process map; procurement persona + KPIs |
| D3 | Inventory-to-operations + order-to-cash maps; supply-chain and inventory KPIs; make/buy list (with the procurement lead) | Chart of accounts; posting rules; revenue-recognition + AR rules | Supplier profiles, payment terms, three-way-match tolerances; traceability matrix |
| D4 | All (morning): conceptual + logical model workshop. Afternoon: `sales`/`inv`/`mfg`/`ref` DDL; BOM templates | Afternoon: `fin` DDL; integrate + deploy all ERP DDL (**Phase 1 ERP model exit**) | Afternoon: `proc` DDL; finalize configs (**Phase 1 requirements exit**) |
| D5 | All (morning): bus matrix + conformed dimensions workshop. Afternoon: supply-chain star schemas + source-to-target mapping (STTM); price book and master data | Finance star schemas + STTM | Procure-to-pay star schemas + STTM; integrate warehouse DDL (**Phase 2 dimensional model exit**); set up Azure VM |

- **End of D3 (all):** KPI dictionary sign-off.
- **Gate D5:** design is frozen for Phase 1 and the Phase 2 dimensional model. Any later change goes through a pull request plus an ADR.

### Week 2: slice A, then slice C

| Day | Supply chain lead | Finance lead | Procurement lead |
|---|---|---|---|
| D6 | Demand; stock ledger; purchasing; daily stock simulation | Set up Azure VM | Review suppliers, purchasing rules and the stand-in contract manufacturer |
| D7 | Slice A integration: truth files, slice A extracts, issue log, validation passing; SSIS framework (master, extract, logging) | Cost-center dimension procedures | Review the purchasing extracts; supplier dimension + procure-to-pay fact procedures |
| D8 | Supply-chain procedures (date, item with SCD2, geography, customer, sales fact, inventory movement + daily snapshot); `dfgen dw build` runner | Slice C: operating expenses by department, AR + customer receipts | Procure-to-pay accumulating snapshot; procurement DQ checks + SSIS packages |
| D9 | SSIS full run of slice A; deploy to SSISDB; shared model skeleton (with the procurement lead); Supply Chain Performance page | Slice C: budget; operating expense fact procedure | Procurement Analytics page; procurement KPI tie-outs |
| D10 | Supply Chain tie-outs; SQL Agent job; incremental-load scaffolding | Slice C passing validation and loaded; budget + open-items facts; reconciliation checks; shared semantic model v1 (finance tables, model standards) | Procurement page finished; start Inventory Analytics (DC stock) |

**Gate D10:** slices A + C pass validation and are loaded into the warehouse. Procurement and Supply Chain dashboards are tied out.

### Week 3: slice B, then finish

| Day | Supply chain lead | Finance lead | Procurement lead |
|---|---|---|---|
| D11 | Slice B: BOM explosion / MRP, production orders, material issues and returns, completions, plant → DC transfers | Financial Performance page; finance SSIS packages | Raw-material POs from MRP; Inventory Analytics page |
| D12 | Slice B integration: stand-in supplier replaced; full regeneration; determinism check; production fact procedure | Production cost checks (scrap value) with the supply chain lead; Executive Overview (everyone adds tiles) | Inventory page with raw materials and work-in-progress; row-level security (RLS) roles |
| D13 | SSIS full rerun of A + B + C; month-by-month incremental demo (at least 3 months) + SCD2 demo; runbook | Full reconciliation suite on final data; Financial page tie-outs | Inventory tie-outs (the supply chain lead reviews); performance pass |

- **D14 (all three):** tie out every KPI on all 5 dashboards for 3 sample months; fix defects; user-acceptance testing against the traceability matrix, led by the procurement lead.
- **D15 (all three):** phase result logs, runbook, data cards, ADRs, README, screenshots and a recorded walkthrough; retro; prep list for Phase 4.

**Gate D15:** Phases 1–3 complete.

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
- every pull request reviewed by one teammate; the domain lead reviews anything touching their domain
- a short demo at each gate (D5, D10, D15)

**Calendar:** if we start Monday 2026-12-14, gate D10 falls on Dec 25 and gate D15 on Jan 1. Shift those days or add days to the window.

## 8. Phases

Each phase has its own file in this folder. The phase file holds the scope, the who-does-what split, exit criteria and key decisions, plus the **detailed plan**, which is written when the phase starts. Phases 1–3 come first; Phases 4 and 5 start only after Phase 3 is complete. The `PHASE_*.md` files keep their original 9-phase numbering (0 to 8) in their filenames and bodies as historical records; the table below shows the new phase each one belongs to.

| Phase | Objective | Owner | Days | File |
|---|---|---|---|---|
| 1 Setup & DataCo profiling | Working environments, the Python project and `dfgen` skeleton, CI, DataCo downloaded with provenance, and the DataCo calibration profile | Supply chain lead | D1–D2 | [PHASE_0_SETUP_AND_PROFILING.md](PHASE_0_SETUP_AND_PROFILING.md) |
| 1 Requirements | Business scenario, process maps, a signed-off KPI dictionary and business-rule configs | Procurement lead | D1–D4 | [PHASE_1_REQUIREMENTS.md](PHASE_1_REQUIREMENTS.md) |
| 1 ERP data model | Conceptual, logical and physical ERP model; `DF_ERP` DDL deployed | Finance lead | D3–D4 | [PHASE_2_ERP_DATA_MODEL.md](PHASE_2_ERP_DATA_MODEL.md) |
| 2 Dimensional model | Bus matrix, star schemas, SCD policy, source-to-target mapping; `DF_DW` DDL | Procurement lead | D5 | [PHASE_3_DIMENSIONAL_MODEL.md](PHASE_3_DIMENSIONAL_MODEL.md) |
| 2 Synthetic data generator | `dfgen` generates the truth dataset and the dirty source extracts for 2010 to 2019 across slices A, C, and B | Supply chain lead | D2–D12 | [PHASE_4_SYNTHETIC_DATA_GENERATOR.md](PHASE_4_SYNTHETIC_DATA_GENERATOR.md) |
| 3 Warehouse + SSIS ETL | Warehouse procedures, SSIS pipelines and the DQ suite; full and incremental runs pass | Finance lead | D7–D13 | [PHASE_5_DATA_WAREHOUSE_AND_ETL.md](PHASE_5_DATA_WAREHOUSE_AND_ETL.md) |
| 3 Power Apps (Power BI, Power Automate & Power Apps) | Shared semantic model, dashboards (KPIs tied out), alert flows and embedded write-back apps | Finance lead | D9–D15 + extension | [PHASE_6_POWER_APPS.md](PHASE_6_POWER_APPS.md) |
| 4 Cloud migration | The same system on ADF + Snowflake, with matching numbers | Supply chain lead | after Phase 3 | [PHASE_7_CLOUD_MIGRATION.md](PHASE_7_CLOUD_MIGRATION.md) |
| 5 AI/ML | Forecasting, risk and anomaly models built on warehouse features | to be assigned | after Phase 3 | [PHASE_8_AI_ML.md](PHASE_8_AI_ML.md) |

## 9. Documentation structure

```
DataForge/
├─ PROJECT_PLAN.md                                  this document
├─ PHASE_0_SETUP_AND_PROFILING.md
├─ PHASE_1_REQUIREMENTS.md
├─ PHASE_2_ERP_DATA_MODEL.md
├─ PHASE_3_DIMENSIONAL_MODEL.md
├─ PHASE_4_SYNTHETIC_DATA_GENERATOR.md
├─ PHASE_5_DATA_WAREHOUSE_AND_ETL.md
├─ PHASE_6_POWER_APPS.md
├─ PHASE_7_CLOUD_MIGRATION.md
├─ PHASE_8_AI_ML.md
├─ docs/requirements/business_requirements.md
├─ docs/requirements/data_dictionary_and_source_mapping.md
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
| a | Validation and DQ checks | Every check has a severity: INFO, WARNING or CRITICAL. Each run writes a JSON report whose overall result is CONTINUE, ALERT or HALT, and any CRITICAL failure halts. `dfgen validate` and the warehouse DQ suite both work this way. |
| b | Plausibility checks | Rule-based, IQR and z-score checks flag values outside expected ranges. Rows that fail are quarantined with the reason, never silently dropped. |
| c | Synthetic data | Every calibration and assumption is recorded in a table with its source and rationale. One root random seed spawns a child seed per module, so one seed reproduces the whole dataset. Every row carries `source_system` naming the imitated operational system (`OMS`, `PWS`, `ACCT`, or `REF`). |
| d | Configuration | Settings come from environment variables: `.env` stays out of git, and `.env.example` lists every variable. Settings are validated at startup, and no log or summary prints a secret. |
| e | Tests | `tests/` mirrors the `src/dfgen/` package layout. A small row-builder helper creates test rows and overrides only the fields a test cares about. |
| f | CI | Runs only when relevant paths change, cancels superseded runs and caches dependencies. Checks: ruff, pytest with coverage, the determinism check, sqlfluff (T-SQL), and the ERP DDL deploy plus a sample load on a SQL Server service container. |
| g | Incremental loads | `MERGE` on business keys with hash-based change detection: T-SQL in Phase 3, Snowflake SQL in Phase 4. |
| h | Documentation | Phase files follow the format in §9. Each dataset gets a data card, the ETL gets a runbook, and each phase records its known data-quality behaviors. Committed documents name roles, never team members. |

## 11. Repository layout

```
DataForge/  (git repo root)
├─ README.md, PROJECT_PLAN.md, PHASE_0 … PHASE_8 *.md
├─ docs/   adr/  data/  requirements/  data-model/  dimensional/  etl/  bi/  cloud/
├─ config/                    dfgen.yaml, item_classification.csv, bom_templates.yaml, supplier_profiles.yaml,
│                             chart_of_accounts.csv, posting_rules.csv, country_map.csv, reason_codes.csv
├─ src/dfgen/                 dataco/ master/ planning/ procurement/ manufacturing/ inventory/ finance/
│                             validate/ load/ dw/ cli.py
├─ tests/                     pytest, mirrors src/dfgen
├─ sql/erp/ sql/dw/ sql/dq/   numbered DDL, procedures, views, DQ tests
├─ etl/ssis/  etl/adf/        SSIS solution; ADF JSON (Phase 4)
├─ snowflake/                 Phase 4
├─ bi/powerbi/                PBIP project
├─ notebooks/                 profiling, calibration, exploratory analysis
├─ infra/                     added later in Phase 4 (cloud)
├─ data/                      raw/ and generated/ are gitignored; manifests/ is committed
└─ pyproject.toml, uv.lock
```

## 12. Portfolio evidence per role

Each member can show their domain end to end, plus the platform pieces they built.

| Role | End-to-end domain story | Extra technical evidence |
|---|---|---|
| Supply chain lead | Supply chain: inventory-to-operations and order-to-cash maps → `sales`/`inv`/`mfg` schemas → demand, inventory and manufacturing simulation → supply-chain stars → Supply Chain dashboard | `dfgen` framework, CI, SSIS framework, SSISDB/SQL Agent, incremental ETL; Phase 4 cloud |
| Finance lead | Finance: chart of accounts and posting rules → `fin` schema → posting engine and finance simulation (operating expenses, budget, cash) → finance stars → Financial Performance + Executive dashboards | Reconciliation framework (trial balance, subledgers), shared semantic model, DAX time intelligence |
| Procurement lead | Procurement: procure-to-pay map → `proc` schema → procurement simulation with planted anomalies → procure-to-pay stars → Procurement + Inventory dashboards | Business requirements, traceability matrix, three-way-match logic, user-acceptance testing, RLS |

## 13. Risks

| Risk | Mitigation |
|---|---|
| 3-week compression (~49 person-days planned vs 45 available) | Design frozen at D5; slices overlap rather than wait on each other; finance-first cut list in §7; daily integration; Claude Code assistance |
| The supply chain lead carries the platform plus supply chain | Procurement replenishment and Inventory Analytics moved to the procurement lead; SSIS packages split by domain; procedures do the heavy lifting |
| Windows-only tools | SSIS and Power BI run on the integration PC and the two Azure VMs; `dfgen dw build` lets any machine build the warehouse |
| The SQL Server image is x86-only and runs through Rosetta on Apple Silicon | Pin version 2022; if it's unstable, connect to the integration PC instead |
| Merge conflicts in shared files (SSIS `.dtproj`, PBIP) | One owner per shared file; per-domain package and page folders; PBIR page format |
| The synthetic data's realism gets challenged | Calibrate to DataCo (demand, seasonality, unit cost); document each assumption; label synthetic rows |
| Gate days fall on holidays if we start Dec 14 | Shift the gates or extend the window |

## 14. Verification

- **Generator:**
  - `uv run pytest` passes
  - `dfgen validate` reports no CRITICAL failures
  - two runs with the same seed produce identical manifest checksums (checked in CI)
- **ERP:** DDL deploys from scratch on SQL Server via SSMS; loaded row counts match the manifest.
- **Warehouse:** an SSIS full run, then at least 3 month-by-month incremental runs; the `sql/dq` suite passes:
  - trial balance = 0
  - ERP and warehouse counts and totals match
  - inventory roll-forward holds
  - SCD2 history is consistent
- **Power BI:** a KPI tie-out sheet for 3 sample months, re-run after every slice; RLS checked with "View as".
- **Gate demos** on D5, D10 and D15.

## 15. Next steps

1. At kickoff (D1), write the detailed plans for the Phase 1 setup and requirements work into their files. The Phase 1 ERP model plan is written by D3, and each later phase's the day before it starts.
2. Confirm or change the proposals (phase owners, who builds Inventory Analytics, Azure VMs, semantic-model owner) and record any change as an ADR.
3. Start Phase 1.

## 16. Details decided during implementation

- exact columns and data types
- BOM recipes and the raw-material list
- supplier count, distributions and rates (start from ~50 suppliers and ~50 raw materials)
- chart-of-accounts detail
- reason-code lists (production delays, stock adjustments, receipt rejections)
- DAX implementations
- which attributes get SCD1 vs SCD2 within the policy
- dashboard visual design

## Appendix A: Dashboard KPI list (from the team's dashboard plan)

| Dashboard | KPIs | Completed in slice | Domain | Data origin |
|---|---|---|---|---|
| 1. Financial Performance | Total Revenue; Total Expenses; Gross Profit; Net Profit; Gross Profit Margin; Monthly Cash Flow; Budget vs Actual; Accounts Payable and Receivable | C | Finance lead | Revenue comes from DataCo sales through the GL; expenses, budget and cash are synthetic |
| 2. Procurement Analytics | Total Procurement Spend; Supplier-wise Spend; Purchase Order Status; Purchase Price Variance; Supplier On-Time Delivery; Invoice Matching Exceptions; Supplier Performance Score | A | Procurement lead | Synthetic |
| 3. Inventory Analytics | Inventory Value; Inventory Turnover; Stock Aging; Slow-Moving Inventory; Stockout Rate; Reorder Requirements; Warehouse Utilization | B (DC stock already from A) | Supply chain lead (built by the procurement lead) | Synthetic, driven by DataCo demand |
| 4. Supply Chain Performance | Order Fulfillment Rate; Average Lead Time; On-Time Delivery; Shipping Costs; Supplier Reliability; Product Demand; Regional Performance | A | Supply chain lead | DataCo (fulfillment, demand, regions) + synthetic (freight, suppliers) |
| 5. Executive Overview | Revenue and Profitability; Procurement Spend; Inventory Investment; Cash Position; Supplier Risk; Operational Efficiency; Financial and Operational Trends | C (production measures need B) | All (finance lead coordinates) | Mixed |

**Proposed definitions**, finalized in the Phase 1 KPI dictionary. No KPI carries a target (§4):

| KPI | Proposed definition |
|---|---|
| Inventory Value | On-hand quantity × moving weighted average cost, per item per location |
| Purchase Price Variance | (Invoice unit price − PO unit price) × invoiced quantity |
| Warehouse Utilization | Occupied pallet positions ÷ capacity, per DC per day |
| Stockout Rate | Share of item × DC days with zero available stock, plus the share of order lines that needed an expedite |
| Supplier Performance Score | Weighted mix of on-time delivery, quality acceptance, invoice accuracy and price variance |
| Supplier Risk | Operational risk only: performance trend, spend concentration (category share, HHI), single-source items, lead-time variability. No credit or default claims. |
| Operational Efficiency | Production yield, on-time production completion, order cycle time, fulfillment cost per order. No labor/machine-hour efficiency (OEE). |
| Average Lead Time | Shown separately for customer order-to-delivery (DataCo) and supplier PO-to-receipt (synthetic) |
| Order Fulfillment Rate | Orders shipped complete and not canceled ÷ all orders. The status rule is confirmed in Phase 1. |
| Net Profit | Revenue − COGS − freight − operating expenses − purchase price variance − scrap and inventory adjustments, all from the GL |
| Monthly Cash Flow / Cash Position | Movements on the GL cash accounts, grouped by direct-method category |
