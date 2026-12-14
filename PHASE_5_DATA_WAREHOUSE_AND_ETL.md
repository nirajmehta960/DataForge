# Phase 5: Data Warehouse and SSIS ETL

| Status | Owner | Days | Depends on |
|---|---|---|---|
| Not started | Finance lead | D7–D13 | Phase 3 warehouse DDL and source-to-target mapping; Phase 4 slices loaded into `DF_ERP` |

Part of the [project plan](PROJECT_PLAN.md).

## Objective

Load `DF_ERP` into the star-schema warehouse `DF_DW` through T-SQL procedures orchestrated by SSIS, covering both full and incremental runs. A data-quality (DQ) suite proves the warehouse matches the source and that finance reconciles.

## Who does what

| Supply chain lead (supply chain + platform) | Finance lead | Procurement lead |
|---|---|---|
| SSIS framework (master, extract, logging), SSISDB deployment, SQL Agent job, incremental demo; supply-chain procedures; `dfgen dw build` runner | Finance procedures and SSIS packages; reconciliation checks (trial balance, subledgers, inventory roll-forward) | Procure-to-pay procedures, DQ checks and SSIS packages |

Each domain builds its own procedures, DQ checks and SSIS packages.

## Timeline

| Day | Supply chain lead | Finance lead | Procurement lead |
|---|---|---|---|
| D7 | SSIS framework: master, extract, logging | GL-account and cost-center dimension procedures | Supplier dimension + procure-to-pay fact procedures |
| D8 | Supply-chain procedures (date, item with SCD2, geography, customer, sales fact, inventory movement + daily snapshot); `dfgen dw build` | | Procure-to-pay accumulating snapshot; procurement DQ checks + SSIS packages |
| D9 | SSIS full run of slice A; deploy to SSISDB | GL fact procedure | |
| D10 | SQL Agent job; incremental-load scaffolding | Budget + open-items facts; reconciliation checks | |
| D11 | | Finance SSIS packages | |
| D12 | Production fact procedure | | |
| D13 | SSIS full rerun of A + B + C; month-by-month incremental demo (at least 3 months) + SCD2 demo; runbook | Full reconciliation suite on final data | |

## Scope and deliverables

- **Procedures** in `sql/dw/`:
  - dimension loads use set-based `MERGE` for SCD1/SCD2, with HASHBYTES change detection
  - fact loads do surrogate-key lookups, with unknown (−1) and inferred members
  - snapshot builds: inventory daily, open items, and the accumulating snapshots
  - `dfgen dw build` runs them in order on any SQL Server, without SSIS
- **SSIS**, in `etl/ssis/`, using the project deployment model:

  | Package | What it does |
  |---|---|
  | `00_Master` | Assigns a batch id; on any error, logs to `etl.batch_log` |
  | `10_Extract_*` | ERP → `stg`, incremental using a `modified_at` watermark in `etl.watermark` |
  | `20_Dim_*`, `30_Fact_*`, `40_Snapshots` | Call the procedures; failing rows → `etl.error_row` |
  | `90_DQ` | Runs the DQ procedures, writing results to `dq.test_result`; any CRITICAL failure fails the batch |

  - **Deployment:** project parameters and SSISDB environments hold connection strings. Packages deploy to SSISDB on the integration PC and run from a SQL Agent job.
  - **Ownership of the project file:** the supply chain lead owns the `.dtproj` file; the others add packages through pull requests.
- **Incremental demo:** load the ERP as of 2016-12-31 and do a full run, then advance month by month with `dfgen load --as-of`. This shows SCD2 history and late-arriving facts.
- **DQ suite** in `sql/dq/`:
  - ERP vs warehouse row counts and amount totals per fact
  - trial balance = 0 in every period
  - inventory roll-forward, in quantity and in value at weighted average cost
  - SCD2 history with no gaps or overlaps
  - unknown-member rate thresholds
  - one tie-out query per KPI, used in Phase 6
- **Runbook** (`docs/etl/runbook.md`): how to run full and incremental loads, recover from failures, and read the logs.

## Exit criteria

- The SSIS full run and at least 3 incremental runs pass.
- The DQ suite reports no CRITICAL failures on the final data.
- `dfgen dw build` produces the same warehouse as SSIS.
- The runbook is written.

## Detailed plan

_To be written the day before the phase starts (D6)._ The detailed plan will list numbered tasks. Each task names an owner, the files the task creates or changes, the inputs the task needs from earlier tasks, the outputs the task produces, the exact commands to run, and a verification step with the expected result.

## Why (key decisions)

- **T-SQL-first.** Transformation logic lives in stored procedures, and SSIS only orchestrates. This keeps Windows-only work small, lets every machine build the warehouse (Docker, the Azure VMs, CI), and ports directly to Snowflake in Phase 7.
- **Set-based `MERGE` instead of the SSIS SCD wizard.** The wizard processes rows one at a time and is slow; `MERGE` with hash comparison is the standard pattern.
- **Watermark-based incremental extraction.** It works on any SQL Server edition and mirrors how ADF will do it in Phase 7.
- **DQ severity gating.** Every DQ check has a severity, and a CRITICAL failure stops the batch, so bad data never reaches the dashboards.

## Verification results

_Filled in at phase end._

| Check | Result | Evidence | Date |
|---|---|---|---|
| | | | |

## Issues and known data-quality behaviors

_Record ETL issues here, with the expected warnings and why they're acceptable._
