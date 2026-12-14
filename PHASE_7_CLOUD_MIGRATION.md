# Phase 7: Cloud Migration (Azure Data Factory + Snowflake)

| Status | Owner | Days | Depends on |
|---|---|---|---|
| Not started (after Phase 6) | Supply chain lead | No fixed date | Phases 0–6 complete |

Part of the [project plan](PROJECT_PLAN.md).

## Objective

Run the same system in the cloud: Azure Data Factory (ADF) for ingestion and orchestration, and Snowflake as the warehouse. It has to produce exactly the same numbers as the local SQL Server build. Work on this phase starts only after Phase 6 is complete.

## Who does what

| Supply chain lead (supply chain + platform) | Finance lead | Procurement lead |
|---|---|---|
| Azure setup, ADF pipelines, Snowflake setup, procedure ports for supply-chain facts; migration notes | Port the finance procedures and reconciliation checks; repoint the shared semantic model | Port the procure-to-pay procedures and DQ checks; verify procurement dashboards on Snowflake |

## Timeline

There's no fixed date. Suggested order, with the 30-day Snowflake trial in mind:
1. Azure foundations; `DF_ERP` on Azure SQL Database; ADF copy pipelines.
2. Snowflake RAW → CORE: port the procedures.
3. Power BI repointed; reconciliation; cost and runtime comparison.

## Scope and deliverables

- **Azure** (Azure for Students):
  - ADLS Gen2 storage
  - Azure SQL Database (free offer) hosting `DF_ERP`, loaded with the same `dfgen load`
  - ADF, connected to the git repo, copying incrementally to parquet; one control table lists what to copy (control table → Lookup → ForEach → Copy)
- **Snowflake:**
  - schemas `RAW, STAGING, CORE, MART`
  - a storage integration + external stage on ADLS, loaded with COPY INTO
  - the warehouse procedures ported as Snowflake SQL (`MERGE` for SCD2 and facts, streams/tasks where useful), called from ADF
  - an extra-small warehouse with 60-second auto-suspend, a resource monitor capping credits, and role-based access
- **Deliverables:**
  - a mapping of each SSIS component to its ADF/Snowflake equivalent (`docs/cloud/`)
  - a cost and runtime comparison, SQL Server vs Snowflake
  - Power BI repointed to Snowflake through a source parameter
  - reconciliation queries showing Snowflake and SQL Server match exactly
  - optional: Terraform for Azure + Snowflake, with one folder per environment (`environments/dev`, `environments/prod`) built from shared `modules/`

## Exit criteria

- ADF runs the full and incremental pipelines end to end.
- Snowflake numbers match SQL Server exactly, for every fact and every KPI tie-out.
- The dashboards work on Snowflake.
- Migration notes and the cost comparison are written.

## Detailed plan

_To be written when the phase starts._ The detailed plan will list numbered tasks. Each task names an owner, the files the task creates or changes, the inputs the task needs from earlier tasks, the outputs the task produces, the exact commands to run, and a verification step with the expected result.

## Why (key decisions)

- **ADF + Snowflake** (team decision). "Azure Data Warehouse for ETL" is read as ADF; Azure's own warehouse product (Synapse) would duplicate Snowflake.
- **Procedures port, pipelines get rebuilt.** Because Phase 5 keeps logic in T-SQL, the Snowflake work is mostly a SQL translation, and ADF only replaces SSIS's orchestration.
- **Azure SQL Database free offer for the ERP.** ADF can reach it without a self-hosted integration runtime, which would need a Windows machine left running.
- **Start only when ready to finish.** The Snowflake trial lasts 30 days ($400 in credits). If time runs short, port only slice A.

## Verification results

_Filled in at phase end._

| Check | Result | Evidence | Date |
|---|---|---|---|
| | | | |

## Issues and open questions

_Record cloud issues and cost observations here._
