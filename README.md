# DataForge

DataForge is a supply chain, procurement, manufacturing, inventory, sales, and finance data platform built around one fictional US sporting-goods company from **2010-01-01 to 2019-12-31**. Every operational row is generated deterministically in Python (`dfgen`) with no external macro events (no COVID-19, no tariffs, no downloaded price indexes) and no Docker, CI, or SSIS overhead.

---

## 1. Five-Phase Roadmap (How Every Folder Fits Together)

Instead of splitting code into separate phase folders, the repository keeps a clean standard layout (`config/`, `docs/`, `src/`, `sql/`, `data/`, `Power BI/`) and tracks progress across **5 clear phases**:

| # | Phase | What We Build | Where Files Live | Status |
|---|---|---|---|---|
| 1 | **Setup, Requirements & ERP Model (`DF_ERP`)** | Python 3.12 (`uv`), DataCo calibration, business requirements, **51 KPIs**, normalized **33-table OLTP database** (51 FKs, 18 `CHECK`s, 12 indexes) | [pyproject.toml](pyproject.toml), [notebooks/](notebooks/), [docs/requirements/](docs/requirements/), [docs/data-model/](docs/data-model/), [OLTP Data Dictionary](docs/data-model/oltp_data_dictionary.md), `sql/erp/` | Built & verified (pending sign-off) |
| 2 | **Dimensional Model (`DF_DW`) & Synthetic Data** | Star-schema **OLAP warehouse design** (15 conformed dims, 18 fact tables, 81 FKs) and deterministic **`2010–2019`** generator (`dfgen`, seed `20100101`) | [docs/dimensional/](docs/dimensional/), [OLAP Data Dictionary](docs/dimensional/olap_data_dictionary.md), [synthetic_data_plan.md](docs/data/synthetic_data_plan.md), `config/`, `src/dfgen/`, `tests/` | Complete & verified |
| 3 | **Data Warehouse & Power BI Desktop** | Deploy `DF_ERP` -> `DF_DW` on **Windows SQL Server 2022 + SSMS**, reconcile totals, expose **43 `rpt.*` views**, and build **6 Power BI dashboards (32 visible pages)** | `sql/erp/`, `sql/dw/` (`01`–`10` + `key_business_queries.sql`), [Power BI/README.md](Power%20BI/README.md), [phases_1_to_6_implementation_plan.md](docs/phases_1_to_6_implementation_plan.md) | SQL built & audited; Power BI plans ready |
| 4 | **Cloud Migration & Dirty-Extract ETL** | Ingest dirty `data/raw/extracts/` (`DQ01`–`DQ17`) using **Azure Data Factory** orchestration + **Snowflake** warehouse (`stg` -> `dq` -> `dw`), then re-point Power BI | Deferred (uses `data/raw/extracts/` + portable SQL in `sql/dw/`) | Deferred |
| 5 | **AI/ML Analysis & Feature Engineering** | Engineer features in `data/feature/` and train forecasting, late-shipment, supplier-risk, stockout, anomaly, and scrap models | Deferred (reserved folder `data/feature/`) | Deferred |

### Phase numbering in older files

The historical `PHASE_*.md` files in the repository root use an older 9-phase numbering (Phases 0 to 8). They keep their original filenames and numbering as historical records. This table maps them to the 5 phases above:

| # | Old phase | Historical file | New phase |
|---|---|---|---|
| a | 0 Setup & profiling | [PHASE_0_SETUP_AND_PROFILING.md](PHASE_0_SETUP_AND_PROFILING.md) | 1 |
| b | 1 Requirements | [PHASE_1_REQUIREMENTS.md](PHASE_1_REQUIREMENTS.md) | 1 |
| c | 2 ERP data model | [PHASE_2_ERP_DATA_MODEL.md](PHASE_2_ERP_DATA_MODEL.md) | 1 |
| d | 3 Dimensional model | [PHASE_3_DIMENSIONAL_MODEL.md](PHASE_3_DIMENSIONAL_MODEL.md) | 2 |
| e | 4 Synthetic data generator | [PHASE_4_SYNTHETIC_DATA_GENERATOR.md](PHASE_4_SYNTHETIC_DATA_GENERATOR.md) | 2 |
| f | 5 Data warehouse & ETL | [PHASE_5_DATA_WAREHOUSE_AND_ETL.md](PHASE_5_DATA_WAREHOUSE_AND_ETL.md) | 3 |
| g | 6 Power Apps (Power BI, Power Automate & Power Apps) | [PHASE_6_POWER_APPS.md](PHASE_6_POWER_APPS.md) | 3 |
| h | 7 Cloud migration | [PHASE_7_CLOUD_MIGRATION.md](PHASE_7_CLOUD_MIGRATION.md) | 4 |
| i | 8 AI/ML | [PHASE_8_AI_ML.md](PHASE_8_AI_ML.md) | 5 |

---

## 2. Prerequisites

| # | Tool | Required For | Install |
|---|---|---|---|
| a | Git | Cloning and pulling the repository | https://git-scm.com/ |
| b | `uv` (manages Python 3.12 automatically) | Running `dfgen`, tests, and data generation | https://docs.astral.sh/uv/ |
| c | SQL Server 2022 Developer Edition | Hosting `DF_ERP` and `DF_DW` (Windows) | https://www.microsoft.com/en-us/sql-server/sql-server-downloads |
| d | SQL Server Management Studio (SSMS) | Running and querying SQL scripts (Windows) | https://learn.microsoft.com/en-us/ssms/ |
| e | Power BI Desktop | Building the 6 domain dashboards (Windows) | https://powerbi.microsoft.com/desktop/ |

Install `uv` once on **Windows PowerShell**:

```powershell
powershell -ExecutionPolicy ByPass -c "irm https://astral.sh/uv/install.ps1 | iex"
```

---

## 3. Clone and Generate the Data

Generated CSVs stay out of git (`.gitignore` excludes `data/raw/`, `data/processed/`, and `data/feature/*`). Fixed seed **`20100101`** reproduces identical files on every machine in ~45 seconds.

```bash
git clone https://github.com/nirajmehta960/DataForge.git
cd DataForge
uv sync
uv run dfgen generate --profile full --out data
uv run dfgen validate --path data --profile full
uv run pytest
```

Expected results:
- **`data/processed/truth/`** (~289 MB, **33 clean CSVs** loaded into `DF_ERP`)
- **`data/raw/extracts/`** (~198 MB, **33 dirty/reference CSVs** reserved for Phase 4 ADF + Snowflake ETL)
- **`dfgen validate`:** **12/12 `CRITICAL`** passed; **6/7 `WARNING`** passed (gross margin `33.9%–46.5%`, late share `10.1%`, rejection share `1.49%`, split share `14.0%`, max state gap `0.19%`; `balance` warns on 1 product-month under 10 lines)
- **`uv run pytest`:** **`106 passed`**

Optional determinism check:

```bash
# Use C:\temp on Windows
uv run dfgen generate --profile full --out /tmp/dfgen_check
uv run dfgen compare data/processed/manifest.json /tmp/dfgen_check/processed/manifest.json
```

Expected output: `identical` (exit code `0`).

---

## 4. Set Up `DF_ERP` (OLTP) and `DF_DW` (OLAP) on Windows

### Option A: Direct Copy-Paste PowerShell (`sqlcmd`)

Run from the root of your cloned **`DataForge`** folder in **Windows PowerShell**:

```powershell
$Server = "localhost"  # or ".\SQLEXPRESS"
$Repo   = (Get-Location).Path

# Grant SQL Server read access to data\ (use NT Service\MSSQL$SQLEXPRESS for Express)
icacls "$Repo\data" /grant "NT Service\MSSQLSERVER:(OI)(CI)RX" /T

# 1. Build and load DF_ERP (OLTP: 33 tables, 51 FKs, 18 CHECKs, 12 indexes)
sqlcmd -S $Server -E -b -C -i "sql\erp\01_create_database_and_schemas.sql"
sqlcmd -S $Server -E -b -C -i "sql\erp\02_create_tables.sql"
sqlcmd -S $Server -E -b -C -i "sql\erp\03_create_foreign_keys_and_indexes.sql"
sqlcmd -S $Server -E -b -C -i "sql\erp\04_check_constraints.sql"

$LoadSql = "$env:TEMP\05_load_truth_data_local.sql"
(Get-Content "sql\erp\05_load_truth_data.sql") -replace "C:\\PATH_TO_REPO", $Repo | Set-Content $LoadSql -Encoding UTF8
sqlcmd -S $Server -E -b -C -i $LoadSql
Remove-Item $LoadSql

# 2. Build, load, verify, and expose DF_DW (OLAP: 15 dims, 18 facts, 43 rpt.* views)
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

*(`-C` trusts the local server's self-signed certificate; `sqlcmd` with ODBC Driver 18 refuses to connect without it on a default install. For SQL Server Authentication, replace `-E` with `-U your_user -P your_password`.)*

**Before you start:** generate the data first (`uv run dfgen generate --profile full --out data`, section 3); `data\` is not in Git. If you built `DF_ERP` / `DF_DW` from an **older version** of these scripts, drop both databases in SSMS first (right-click > Delete) so new tables and columns are created; the scripts add missing objects but never change existing ones. Re-running on an up-to-date build is safe: every script can be run again, and `05_load_truth_data.sql` clears and reloads `DF_ERP` (about 5–7 minutes on a re-run).

### Option B: Step-by-Step SSMS GUI

Connect to `localhost` (or `.\SQLEXPRESS`), open each script with **File -> Open -> File...**, and press **`F5`** in order:

1. **`sql\erp\01_create_database_and_schemas.sql`** -> **`04_check_constraints.sql`** (idempotent DDL, FKs, indexes, `CHECK`s)
2. **`sql\erp\05_load_truth_data.sql`** — edit the one line marked **`EDIT THIS`** near the top (`DECLARE @repo ... = N'C:\PATH_TO_REPO'`) to your clone folder, for example `N'C:\Users\you\DataForge'`, then press **`F5`** (about 1–3 minutes). It checks that all 33 files can be read before changing anything, and ends with `untrusted_constraints_expect_0` = `0` and the 33 row counts
3. **`sql\dw\01_create_dw_database_and_schemas.sql`** -> **`10_create_pbi_star_views.sql`** (note `07` builds ~1.47M rows in `fact_inventory_daily`, taking ~15–60 seconds)

### Verify `DF_ERP` and `DF_DW`

- **`05_load_truth_data.sql`:** matches all 33 exact row counts in the [OLTP Data Dictionary](docs/data-model/oltp_data_dictionary.md) (for example `sales_order_line` `733,982`, `inventory_transaction` `649,046`, `shipment` `219,550`).
- **`09_reconciliation_checks.sql`:** every financial `diff = 0.00`, orphan `-1` counts all `0`, 3-way-match exceptions displayed (`MATCHED`, `PRICE_VARIANCE`, `QTY_VARIANCE`, `BOTH_VARIANCE`, `DUPLICATE`), and gross margin `33.9%–46.5%` across every department-year.
- **`10_create_pbi_star_views.sql`:** `43` `rpt.*` views (`8` flat + `35` star-schema/reference), `rpt.vw_dim_date` spanning `2009-01-01` to `2020-12-31` (`4,383` rows).
- Ad-hoc analytical & monitoring queries: [sql/dw/key_business_queries.sql](sql/dw/key_business_queries.sql).

---

## 5. Connect Power BI Desktop to `DF_DW`

Follow the full 6-domain dashboard blueprint in **[Power BI/README.md](Power%20BI/README.md)** (**32 visible pages**, **6 drill-throughs**, **6 custom tooltips**, **51 KPIs**):

1. Open **Power BI Desktop**.
2. Disable automatic relationship guessing: **File -> Options and settings -> Options -> Current File -> Data Load** -> uncheck **"Autodetect new relationships after data is loaded"**.
3. Click **Get Data -> SQL Server** -> Server: `localhost` (or your instance), Database: `DF_DW`, Mode: **`Import`**.
4. Select **only** the star-schema views created by `sql\dw\10_create_pbi_star_views.sql`:
   - `rpt.vw_dim_*` (16 views, including `rpt.vw_dim_component`)
   - `rpt.vw_bom_standard` (1 view)
   - `rpt.vw_fact_*` (18 views)
   *(Do not mix the 8 flat views from `08_create_rpt_views.sql` into the same star schema.)*
5. Wire active and inactive `*:1` single-direction relationships explicitly per [Power BI/README.md Section 4.2.3](Power%20BI/README.md#423-configure-star-schema-relationships-active-vs-inactive-role-playing).

---

## 6. Common SSMS Troubleshooting

| Issue | Cause | Fix |
|---|---|---|
| `Operating system error code 5 (Access is denied)` | SQL Server service account lacks read permission on `data\` | Run `icacls` above as Admin (or Properties -> Security -> grant Read & execute to `NT Service\MSSQLSERVER` / `NT Service\MSSQL$SQLEXPRESS`) |
| `Msg 50001 ... Edit the @repo line` | Placeholder path not replaced in `05_load_truth_data.sql` | Edit the `EDIT THIS` line to your clone folder, or use Option A PowerShell |
| `Msg 50003 Cannot read ... Nothing was changed` | Wrong `@repo` path, data not generated, or no read permission | Fix the path, run `uv run dfgen generate --profile full --out data`, or grant read access as in the first row; nothing was deleted |
| `SSL Provider: The certificate chain was issued by an authority that is not trusted` | `sqlcmd` (ODBC Driver 18) rejects the self-signed certificate | Add `-C`, as in Option A. In SSMS tick **Trust server certificate** on the Connect dialog |
| `Database 'DF_ERP' does not exist` | `sql\dw\` scripts ran before `sql\erp\` | Run `sql\erp\01`–`05` first, then `sql\dw\01`–`10` |
| `Invalid column name` or a missing table after pulling new scripts | Databases built from an older version of the scripts | Drop `DF_DW` and `DF_ERP` in SSMS and run everything again from `sql\erp\01` |

---

## 7. Repository Structure

```text
config/            YAML and CSV inputs (catalogue, BOM, raw materials, suppliers, seasonality, DQ rates)
data/              Generated CSVs (git-ignored except data/manifests/ and data/feature/.gitkeep)
├── raw/extracts/  33 dirty/reference CSVs (order_management latin-1, purchasing_warehouse, accounting, reference)
├── processed/     truth/ (33 clean ERP CSVs + history/), dq_issue_log.csv, manifest.json, validation_report.json
├── feature/       Reserved for Phase 5 AI/ML feature engineering
└── manifests/     Committed DataCo calibration checksum manifest (dataco.json)
docs/              Documentation index (docs/README.md), requirements, models, data dictionaries, plans
notebooks/         DataCo calibration script (reference only)
Power BI/          Master architecture + 6 domain dashboard plans (Executive, Finance, Procurement, Inventory, Supply Chain, Manufacturing)
sql/erp/           SQL Server 2022 scripts to build and load DF_ERP (01 to 05)
sql/dw/            SQL Server 2022 scripts to build, load, verify, and expose DF_DW (01 to 10 + key_business_queries.sql)
src/dfgen/         Deterministic Python generator package
tests/             pytest suite (106 tests)
PHASE_*.md         Historical detailed phase tracking notes (old 9-phase numbering, 0 to 8; see "Phase numbering in older files" in section 1)
PROJECT_PLAN.md    Overall roadmap and team role ownership
pyproject.toml     Python 3.12 package config (uv)
uv.lock            Locked dependency versions
```

---

## 8. Key Documentation and Team Rules

- **[OLTP Data Dictionary (`DF_ERP`)](docs/data-model/oltp_data_dictionary.md)** — all 33 ERP tables, 51 foreign keys, 18 `CHECK` constraints, 12 indexes, and verified row counts.
- **[OLAP Data Dictionary (`DF_DW`)](docs/dimensional/olap_data_dictionary.md)** — 2 `etl.*` tables, 15 conformed dimensions, 18 fact tables, 81 foreign keys, SCD rules, and all 43 `rpt.*` views.
- **[KPI Dictionary (51 KPIs)](docs/requirements/kpi_dictionary.csv)** — exact formulas, grains, and source facts.
- **[Power BI Dashboard Plans](Power%20BI/README.md)** — master star-schema model plus separate plans for Executive, Finance, Procurement, Inventory, Supply Chain, and Manufacturing.
- **[Detailed Execution Plan](docs/phases_1_to_6_implementation_plan.md)** — sprint schedule, literal commands, and exit gates.
- **[docs/README.md](docs/README.md)** — full index including [erp_data_model.md](docs/data-model/erp_data_model.md), [dimensional_model.md](docs/dimensional/dimensional_model.md), [synthetic_data_plan.md](docs/data/synthetic_data_plan.md), and [business_requirements.md](docs/requirements/business_requirements.md).

**Collaboration guidelines:**
- Pull before editing (`git pull`).
- Never commit generated CSVs (`data/raw/`, `data/processed/`, and `data/feature/*` stay local).
- Keep runs deterministic (`uv run pytest`, `uv run ruff check .`, and `uv run dfgen compare`).
- Domain PR reviews go to the matching role (finance lead, procurement lead, or supply chain lead).
