# DataForge: Phases 0 to 4 Plan

| Version | Status | Date | Related documents |
|---|---|---|---|
| 1.0 | Approved and implemented (pending Windows SQL Server / SSMS install and team review) | 2026-12-19 | a. [PROJECT_PLAN.md](../PROJECT_PLAN.md)<br>b. [synthetic_data_plan.md](data/synthetic_data_plan.md) version 0.3<br>c. [erp_data_model.md](data-model/erp_data_model.md) version 0.2<br>d. [dimensional_model.md](dimensional/dimensional_model.md) version 0.1 |

**Purpose:** provide one consolidated reference for everything completed and verified through Phase 4 before starting Phase 5 (loading data into Windows SQL Server 2022 via SSMS) and Phase 6 (Power BI Desktop).

## 1. Record the project scope through Phase 6

| # | Item | Setting |
|---|---|---|
| a | Current focus | Phases 0 to 6 (data generation, SQL Server 2022 via SSMS, star-schema warehouse, Power BI Desktop) |
| b | Deferred work | Phase 7 (Azure Data Factory + Snowflake) and Phase 8 (AI/ML feature engineering in `data/feature/`) |
| c | Data window | `2010-01-01` to `2019-12-31` (120 months; opening stock dated `2009-12-31`) |
| d | Macro events | None (COVID-19, tariffs, forced sourcing shifts, and downloaded FRED/BLS price indexes are excluded) |
| e | Removed tooling | Docker (`infra/`, `.env`, `.env.example`) and GitHub Actions CI (`.github/workflows/`) |

## 2. Show the end-to-end flow

```mermaid
flowchart LR
    DC["DataCo CSV (calibration only)"] --> P0["Phase 0: Calibration Profile"]
    P0 --> P1["Phase 1: Requirements & Synthetic Data Plan v0.3"]
    P1 --> P2["Phase 2: ERP Model (32 tables, 50 FKs) + sql/erp/ DDL"]
    P2 --> P3["Phase 3: Dimensional Model (DF_DW design)"]
    P1 --> CFG["config/ (catalogue, BOM, suppliers, drift, DQ rates)"]
    P2 --> GEN["Phase 4: dfgen (deterministic Python generator)"]
    CFG --> GEN
    GEN --> RAW["data/raw/extracts/ (3 dirty systems + reference/)"]
    GEN --> PROC["data/processed/ (truth/, dq_issue_log.csv, manifest.json, validation_report.json)"]
    RAW --> P5["Phase 5: Load via SSMS into DF_ERP and build DF_DW"]
    PROC -. "verify ETL only" .-> P5
    P5 --> P6["Phase 6: Power BI Desktop"]
```

## 3. Summarize each phase

| # | Phase | Owner role | Status | Key deliverables |
|---|---|---|---|---|
| 0 | Setup and DataCo calibration | Supply chain lead | Complete on dev machine; Windows installs open | `pyproject.toml`, `uv.lock`, `dfgen download`, [dataco_calibration_profile.md](data/dataco_calibration_profile.md), [dataco_calibration.py](../notebooks/dataco_calibration.py) |
| 1 | Requirements | Procurement lead | Synced to `2010–2019` scope, pending sign-off | [business_requirements.md](requirements/business_requirements.md) v2.1, [data_dictionary_and_source_mapping.md](requirements/data_dictionary_and_source_mapping.md) v2.2, [synthetic_data_plan.md](data/synthetic_data_plan.md) v0.3 |
| 2 | ERP data model (`DF_ERP`) | Finance lead | Logical model verified; `sql/erp/` DDL ready for SSMS | [erp_data_model.md](data-model/erp_data_model.md) v0.2, [erp_data_model.drawio](data-model/diagrams/erp_data_model.drawio), `sql/erp/01` to `04` |
| 3 | Dimensional model (`DF_DW`) | Procurement lead | Design complete, pending review before Phase 5 T-SQL | [dimensional_model.md](dimensional/dimensional_model.md) v0.1 (5 schemas, 10 dimensions, 15 facts, 8 `rpt.*` views) |
| 4 | Synthetic data generator (`dfgen`) | Supply chain lead | Slices A, C, and B built, verified, and deterministic | `src/dfgen/`, `tests/` (82 passed), `data/raw/extracts/`, `data/processed/` |

## 4. Record the `data/` folder layout

| # | Folder | Purpose | Size / status | Git |
|---|---|---|---|---|
| a | `data/raw/extracts/` | One CSV per table (33 files total) across `order_management/`, `purchasing_warehouse/`, `accounting/`, and clean `reference/` (DataCo raw files removed; calibration kept in `data/manifests/dataco.json`) | ~193 MB | Ignored |
| b | `data/processed/truth/` | Clean 32 ERP CSVs (one CSV per table) plus `history/` snapshots | ~293 MB | Ignored |
| c | `data/processed/` | `dq_issue_log.csv`, `manifest.json`, `validation_report.json` | ~12 MB | Ignored |
| d | `data/feature/` | Reserved for Phase 8 AI/ML feature engineering | Empty (`.gitkeep`) | `.gitkeep` committed |
| e | `data/manifests/` | Committed DataCo checksum manifest (`dataco.json`) | 4 KB | Committed |

## 5. Record the verified Phase 4 dataset (`data/processed/truth/`)

| # | Domain | Tables and row counts |
|---|---|---|
| a | Reference (`ref.*`) | `state` 51, `location` 5, `product_department` 5, `item_category` 16, `item` 104, `department` 6, `reason_code` 5, `service_area` 51, `freight_rate` 16 |
| b | Procurement (`proc.*`) | `supplier` 35, `supplier_item` 137, `purchase_order` 9,151, `purchase_order_line` 10,295, `goods_receipt` 10,721, `goods_receipt_line` 11,650 |
| c | Manufacturing (`mfg.*`) | `bom` 86, `production_order` 739, `production_issue` 2,841 |
| d | Inventory (`inv.*`) | `item_location_policy` 402, `stock_transfer` 2,926, `inventory_transaction` 670,424 |
| e | Sales and logistics (`sales.*`) | `customer` 62,408, `sales_order` 248,812, `sales_order_line` 733,982, `shipment` 224,817 |
| f | Finance (`fin.*`) | `customer_invoice` 224,817, `customer_receipt` 223,748, `supplier_invoice` 10,751, `supplier_invoice_line` 11,690, `supplier_payment` 10,594, `budget` 840, `operating_expense` 2,880 |

## 6. Record the verification results

| # | Check | Result |
|---|---|---|
| a | `uv run ruff check .` and `uv run ruff format --check .` | Passed (47 files clean) |
| b | `uv run pytest` | Passed (83 passed) |
| c | `uv run dfgen validate --path data --profile full` | 8 of 8 CRITICAL passed; 7 of 8 WARNING passed (gross margins 33.8 to 46.5 percent, late share 10.9 percent, rejection share 1.65 percent, split share 14.1 percent, max state gap 0.19 percentage points); `balance`: 0 empty months, 1 of 11,040 product-months under 10 lines, max product revenue share 4.7 percent |
| d | `uv run dfgen compare` (two full runs, seed `20100101`) | `identical` (exit code 0) |
| e | ERP model audit (`erp_data_model.md` vs. `schema.py` vs. CSVs) | 32/32 tables, 0 column mismatches, 0 type mismatches, 50/50 foreign keys resolve, 0 PK/UK/NULL/length issues, 0 cross-table business-rule issues |
| f | Physical DDL counts in `sql/erp/` | 32 `CREATE TABLE`, 50 `FOREIGN KEY`, 12 `CREATE INDEX`, 18 `CHECK` constraints |

## 7. Run the local commands

```bash
# Install or sync the locked Python 3.12 environment
uv sync

# Lint, format check, and run tests
uv run ruff check .
uv run ruff format --check .
uv run pytest

# Generate the full 2010-2019 dataset into data/raw/extracts/ and data/processed/
uv run dfgen generate --profile full --out data

# Validate data/processed/truth/
uv run dfgen validate --path data --profile full
```

## 8. Close the gate before Phase 5

a. Install **SQL Server 2022 Developer Edition**, **SSMS**, and **Power BI Desktop** on Windows.

b. Open SSMS and execute `sql/erp/01_create_database_and_schemas.sql` through `04_check_constraints.sql` in order to create `DF_ERP`.

c. Proceed to Phase 5: load `data/raw/extracts/` into `stg.*`, clean `DQ01` to `DQ17` into `dq.*` and `DF_ERP`, build `DF_DW` and `rpt.*` views in T-SQL, and connect Power BI Desktop (Phase 6).
