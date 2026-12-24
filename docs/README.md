# DataForge Documentation Index

**Purpose:** provide one organized entry point for every active plan, specification, diagram, SQL script, and reference file in the DataForge repository.

**Current focus:** Phases 1 to 3 (`2010–2019` synthetic data with no macro events, loaded into Windows SQL Server 2022 via SSMS, modeled in `DF_DW`, and visualized in Power BI Desktop). Cloud migration (Azure Data Factory + Snowflake) and AI/ML follow in Phases 4 and 5.

## 1. Read the master plans

| # | Document | Purpose | Status |
|---|---|---|---|
| a | [PROJECT_PLAN.md](../PROJECT_PLAN.md) | Overall project roadmap, roles, architecture, and phase list | Active |
| b | [phases_1_to_6_implementation_plan.md](phases_1_to_6_implementation_plan.md) | Master execution plan for Phases 1 to 3 (SQL Server 2022, `DF_DW`, Power BI Desktop) | Active |
| c | [phases_0_to_4_plan.md](phases_0_to_4_plan.md) | Consolidated status, verified dataset counts, and gate checklist for Phases 1 and 2 | Reference |
| d | [README.md](../README.md) | Repository overview, setup commands, `data/` layout, and links | Active |

## 2. Read the phase files (repository root)

The `PHASE_*.md` files keep their original 9-phase numbering (0 to 8) as historical records; the Phase column below uses the current 5-phase numbering (mapping in [README.md section 1](../README.md#phase-numbering-in-older-files)).

| # | Phase | File | Status |
|---|---|---|---|
| a | 1: Setup and DataCo calibration | [PHASE_0_SETUP_AND_PROFILING.md](../PHASE_0_SETUP_AND_PROFILING.md) | Complete on dev machine; Windows installs open |
| b | 1: Requirements | [PHASE_1_REQUIREMENTS.md](../PHASE_1_REQUIREMENTS.md) | Docs synced to `2010–2019`, pending sign-off |
| c | 1: ERP data model (`DF_ERP`) | [PHASE_2_ERP_DATA_MODEL.md](../PHASE_2_ERP_DATA_MODEL.md) | Logical model v0.2 verified; `sql/erp/` DDL ready |
| d | 2: Dimensional model (`DF_DW`) | [PHASE_3_DIMENSIONAL_MODEL.md](../PHASE_3_DIMENSIONAL_MODEL.md) | Star-schema design drafted |
| e | 2: Synthetic data generator (`dfgen`) | [PHASE_4_SYNTHETIC_DATA_GENERATOR.md](../PHASE_4_SYNTHETIC_DATA_GENERATOR.md) | Slices A, C, and B built and verified |
| f | 3: Data warehouse and ETL | [PHASE_5_DATA_WAREHOUSE_AND_ETL.md](../PHASE_5_DATA_WAREHOUSE_AND_ETL.md) | Next |
| g | 3: Power Apps (Power BI, Power Automate & Power Apps) | [PHASE_6_POWER_APPS.md](../PHASE_6_POWER_APPS.md) | In progress |
| h | 4: Cloud migration (ADF + Snowflake) | [PHASE_7_CLOUD_MIGRATION.md](../PHASE_7_CLOUD_MIGRATION.md) | Deferred |
| i | 5: AI/ML and feature engineering | [PHASE_8_AI_ML.md](../PHASE_8_AI_ML.md) | Deferred |

## 3. Browse specifications inside `docs/`

### 3.1 Requirements (`docs/requirements/`)

| # | Document | Purpose |
|---|---|---|
| a | [business_requirements.md](requirements/business_requirements.md) (v2.1) | Fictional company, three core processes, objectives, KPI scope, and synthetic-data assumptions |
| b | [data_dictionary_and_source_mapping.md](requirements/data_dictionary_and_source_mapping.md) (v2.2) | Active extract-to-`DF_ERP` source mapping (section 0) plus historical DataCo column analysis |

### 3.2 Data plan and calibration (`docs/data/`)

| # | Document | Purpose | Status |
|---|---|---|---|
| a | [synthetic_data_plan.md](data/synthetic_data_plan.md) (v0.3) | Authoritative specification for `2010–2019` synthetic data, catalogue, pricing drift, and `DQ01`–`DQ17` | Active |
| b | [dataco_calibration_profile.md](data/dataco_calibration_profile.md) (v0.1) | Calibration figures measured from DataCo (reproduced by `notebooks/dataco_calibration.py`) | Reference |
| c | [dataco_us_adaptation_plan.md](data/dataco_us_adaptation_plan.md) (v0.1) | Earlier adaptation plan kept for historical record only | Superseded |

### 3.3 ERP data model (`docs/data-model/`)

| # | File | Purpose |
|---|---|---|
| a | [erp_data_model.md](data-model/erp_data_model.md) (v0.2) | Full logical definition of all 33 `DF_ERP` tables, 51 foreign keys, and business rules |
| b | [erp_data_model.drawio](data-model/diagrams/erp_data_model.drawio) | Editable ER diagram source (8 pages) |
| c | [diagrams/](data-model/diagrams/) | Exported PNGs: overview, master data, procurement, warehouse/inventory, manufacturing, sales, supply chain/logistics, finance |

### 3.4 Dimensional model (`docs/dimensional/`)

| # | Document | Purpose |
|---|---|---|
| a | [dimensional_model.md](dimensional/dimensional_model.md) (v0.1) | `DF_DW` star schema: 5 schemas, 10 conformed dimensions (`-1` unknown, SCD2 on item and supplier), 15 fact tables, bus matrix, and 8 `rpt.*` Power BI views |

### 3.5 Original background PDFs (`docs/`)

| # | File | Purpose |
|---|---|---|
| a | `Project_Foundation_and_Dataset_Research_v1.pdf` | Original foundation research (read-only) |
| b | `BRD v0.2 — Finance, Procurement & Operations Intelligence.pdf` | Original BRD input |

## 4. Locate SQL, config, code, and data

| # | Folder | Contents |
|---|---|---|
| a | `sql/erp/` | SQL Server 2022 DDL scripts (`01_create_database_and_schemas.sql` through `04_check_constraints.sql`) |
| b | `config/` | Generator YAML/CSV settings (catalogue, BOM, raw materials, suppliers, seasonality, DQ rates) |
| c | `src/dfgen/` | Deterministic Python synthetic data generator package |
| d | `tests/` | Automated `pytest` suite (106 tests) |
| e | `data/raw/` | One CSV per table under `extracts/` (dirty source extracts for SQL Server load; DataCo raw files removed after calibration) |
| f | `data/processed/` | Clean 33 ERP CSVs (`truth/`), `dq_issue_log.csv`, `manifest.json`, and `validation_report.json` |
| g | `data/feature/` | Reserved for Phase 5 AI/ML feature engineering |
| h | `data/manifests/` | Committed DataCo checksum manifest (`dataco.json`) |
