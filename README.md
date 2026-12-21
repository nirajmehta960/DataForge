# DataForge

DataForge is a supply chain, procurement, manufacturing, inventory, sales, and finance data platform built around one fictional US sporting-goods company from **2010-01-01 to 2019-12-31**. Every operational row is generated deterministically in Python (`dfgen`) with no external macro events (no COVID-19, no tariffs, no downloaded price indexes) and no Docker, CI, or SSIS overhead.

---

## 1. Five-Phase Roadmap (How Every Folder Fits Together)

Instead of splitting code into separate phase folders, the repository keeps a clean standard layout (`config/`, `docs/`, `src/`, `sql/`, `data/`, `Power BI/`) and tracks progress across **5 clear phases**:

| # | Phase | What We Build | Where Files Live | Status |
|---|---|---|---|---|
| 1 | **Setup, Requirements & ERP Model (`DF_ERP`)** | Python 3.12 (`uv`), DataCo calibration, business requirements, **51 KPIs**, normalized **32-table OLTP database** (50 FKs, 18 `CHECK`s, 12 indexes) | [pyproject.toml](pyproject.toml), [notebooks/](notebooks/), [docs/requirements/](docs/requirements/), [docs/data-model/](docs/data-model/), [OLTP Data Dictionary](docs/data-model/oltp_data_dictionary.md), `sql/erp/` | Built & verified (pending sign-off) |
| 2 | **Dimensional Model (`DF_DW`) & Synthetic Data** | Star-schema **OLAP warehouse design** (15 conformed dims, 18 fact tables, 81 FKs) and deterministic **`2010–2019`** generator (`dfgen`, seed `20100101`) | [docs/dimensional/](docs/dimensional/), [OLAP Data Dictionary](docs/dimensional/olap_data_dictionary.md), [synthetic_data_plan.md](docs/data/synthetic_data_plan.md), `config/`, `src/dfgen/`, `tests/` | Complete & verified |
| 3 | **Data Warehouse & Power BI Desktop** | Deploy `DF_ERP` -> `DF_DW` on **Windows SQL Server 2022 + SSMS**, reconcile totals, expose **43 `rpt.*` views**, and build **6 Power BI dashboards (32 visible pages)** | `sql/erp/`, `sql/dw/` (`01`–`10` + `key_business_queries.sql`), [Power BI/README.md](Power%20BI/README.md), [phases_1_to_6_implementation_plan.md](docs/phases_1_to_6_implementation_plan.md) | SQL built & audited; Power BI plans ready |
| 4 | **Cloud Migration & Dirty-Extract ETL** | Ingest dirty `data/raw/extracts/` (`DQ01`–`DQ17`) using **Azure Data Factory** orchestration + **Snowflake** warehouse (`stg` -> `dq` -> `dw`), then re-point Power BI | Deferred (uses `data/raw/extracts/` + portable SQL in `sql/dw/`) | Deferred |
| 5 | **AI/ML Analysis & Feature Engineering** | Engineer features in `data/feature/` and train forecasting, late-shipment, supplier-risk, stockout, anomaly, and scrap models | Deferred (reserved folder `data/feature/`) | Deferred |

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
- **`data/processed/truth/`** (~289 MB, **32 clean CSVs** loaded into `DF_ERP`)
- **`data/raw/extracts/`** (~198 MB, **33 dirty/reference CSVs** reserved for Phase 4 ADF + Snowflake ETL)
- **`dfgen validate`:** **8/8 `CRITICAL`** passed; **7/8 `WARNING`** passed (gross margin `33.8%–46.5%`, late share `10.9%`, rejection share `1.65%`, split share `14.1%`, max state gap `0.19%`)
- **`uv run pytest`:** **`83 passed`**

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

# 1. Build and load DF_ERP (OLTP: 32 tables, 50 FKs, 18 CHECKs, 12 indexes)
sqlcmd -S $Server -E -b -i "sql\erp\01_create_database_and_schemas.sql"
sqlcmd -S $Server -E -b -i "sql\erp\02_create_tables.sql"
sqlcmd -S $Server -E -b -i "sql\erp\03_create_foreign_keys_and_indexes.sql"
sqlcmd -S $Server -E -b -i "sql\erp\04_check_constraints.sql"

$LoadSql = "$env:TEMP\05_load_truth_data_local.sql"
(Get-Content "sql\erp\05_load_truth_data.sql") -replace "C:\\PATH_TO_REPO", $Repo | Set-Content $LoadSql -Encoding UTF8
sqlcmd -S $Server -E -b -i $LoadSql
Remove-Item $LoadSql

# 2. Build, load, verify, and expose DF_DW (OLAP: 15 dims, 18 facts, 43 rpt.* views)
sqlcmd -S $Server -E -b -i "sql\dw\01_create_dw_database_and_schemas.sql"
sqlcmd -S $Server -E -b -i "sql\dw\02_create_dimensions.sql"
sqlcmd -S $Server -E -b -i "sql\dw\03_create_facts.sql"
sqlcmd -S $Server -E -b -i "sql\dw\04_load_dimensions.sql"
sqlcmd -S $Server -E -b -i "sql\dw\05_load_o2c_and_inv_facts.sql"
sqlcmd -S $Server -E -b -i "sql\dw\06_load_p2p_and_fin_facts.sql"
sqlcmd -S $Server -E -b -i "sql\dw\07_load_mfg_and_snapshot_facts.sql"
sqlcmd -S $Server -E -b -i "sql\dw\08_create_rpt_views.sql"
sqlcmd -S $Server -E -b -i "sql\dw\09_reconciliation_checks.sql"
sqlcmd -S $Server -E -b -i "sql\dw\10_create_pbi_star_views.sql"
```

*(If `sqlcmd` v18+ reports an SSL certificate error, add `-C` to each line. For SQL Server Authentication, replace `-E` with `-U your_user -P your_password`.)*

### Option B: Step-by-Step SSMS GUI

Connect to `localhost` (or `.\SQLEXPRESS`), open each script with **File -> Open -> File...**, and press **`F5`** in order:

1. **`sql\erp\01_create_database_and_schemas.sql`** -> **`04_check_constraints.sql`** (idempotent DDL, FKs, indexes, `CHECK`s)
2. **`sql\erp\05_load_truth_data.sql`** — press **`Ctrl+H`**, replace `C:\PATH_TO_REPO` with your clone folder (no trailing `\`), then press **`F5`**
3. **`sql\dw\01_create_dw_database_and_schemas.sql`** -> **`10_create_pbi_star_views.sql`** (note `07` builds ~1.47M rows in `fact_inventory_daily`, taking ~15–60 seconds)

### Verify `DF_ERP` and `DF_DW`

- **`05_load_truth_data.sql`:** matches all 32 exact row counts in the [OLTP Data Dictionary](docs/data-model/oltp_data_dictionary.md) (for example `sales_order_line` `733,982`, `inventory_transaction` `670,424`, `shipment` `224,817`).
- **`09_reconciliation_checks.sql`:** every financial `diff = 0.00`, orphan `-1` counts all `0`, 3-way-match exceptions displayed (`MATCHED`, `PRICE_VARIANCE`, `QTY_VARIANCE`, `BOTH_VARIANCE`, `DUPLICATE`), and gross margin `33.8%–46.5%` across every department-year.
- **`10_create_pbi_star_views.sql`:** `43` `rpt.*` views (`8` flat + `35` star-schema/reference), `rpt.vw_dim_date` spanning `2009-01-01` to `2020-12-31` (`4,383` rows).
- Ad-hoc analytical & monitoring queries: [sql/dw/key_business_queries.sql](sql/dw/key_business_queries.sql).

---

## 5. Connect Power BI Desktop to `DF_DW`

Follow the full 6-domain dashboard blueprint in **[Power BI/README.md](Power%20BI/README.md)** (**32 visible pages**, **7 drill-throughs**, **6 custom tooltips**, **51 KPIs**):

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
| `Cannot find the file 'C:\PATH_TO_REPO\...'` | Placeholder path not replaced | Use Option A PowerShell, or `Ctrl+H` in SSMS to replace `C:\PATH_TO_REPO` with your clone path (no trailing `\`) |
| `Database 'DF_ERP' does not exist` | `sql\dw\` scripts ran before `sql\erp\` | Run `sql\erp\01`–`05` first, then `sql\dw\01`–`10` |
| `Violation of PRIMARY KEY constraint` | `05_load_truth_data.sql` ran twice | Drop and recreate `DF_ERP`, or clear tables in reverse FK order before reloading |

---

## 7. Repository Structure

```text
config/            YAML and CSV inputs (catalogue, BOM, raw materials, suppliers, seasonality, DQ rates)
data/              Generated CSVs (git-ignored except data/manifests/ and data/feature/.gitkeep)
├── raw/extracts/  33 dirty/reference CSVs (order_management latin-1, purchasing_warehouse, accounting, reference)
├── processed/     truth/ (32 clean ERP CSVs + history/), dq_issue_log.csv, manifest.json, validation_report.json
├── feature/       Reserved for Phase 5 AI/ML feature engineering
└── manifests/     Committed DataCo calibration checksum manifest (dataco.json)
docs/              Documentation index (docs/README.md), requirements, models, data dictionaries, plans
notebooks/         DataCo calibration script (reference only)
Power BI/          Master architecture + 6 domain dashboard plans (Executive, Finance, Procurement, Inventory, Supply Chain, Manufacturing)
sql/erp/           SQL Server 2022 scripts to build and load DF_ERP (01 to 05)
sql/dw/            SQL Server 2022 scripts to build, load, verify, and expose DF_DW (01 to 10 + key_business_queries.sql)
src/dfgen/         Deterministic Python generator package
tests/             pytest suite (83 tests)
PHASE_*.md         Historical detailed phase tracking notes (Phases 0 to 8)
PROJECT_PLAN.md    Overall roadmap and team role ownership
pyproject.toml     Python 3.12 package config (uv)
uv.lock            Locked dependency versions
```

---

## 8. Key Documentation and Team Rules

- **[OLTP Data Dictionary (`DF_ERP`)](docs/data-model/oltp_data_dictionary.md)** — all 32 ERP tables, 50 foreign keys, 18 `CHECK` constraints, 12 indexes, and verified row counts.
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
