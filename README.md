# DataForge

DataForge is a supply chain, procurement, manufacturing, inventory, sales, and finance data platform built around one fictional US sporting-goods company from **2010-01-01 to 2019-12-31**. The current focus is **Phases 0 through 6**: synthetic data generation (`dfgen`), **SQL Server 2022 + SSMS** on Windows, a star-schema warehouse (`DF_DW`), and **Power BI Desktop**. Cloud migration (**Azure Data Factory + Snowflake**) and **AI/ML** follow in Phases 7 and 8.

Every operational row is generated deterministically in Python with no external macro events (no COVID-19, no tariffs, no downloaded price indexes) and no Docker or CI setup required.

---

## 1. Prerequisites

| # | Tool | Required for | Where to install |
|---|---|---|---|
| a | Git | Cloning and pulling the repository | https://git-scm.com/ |
| b | `uv` (manages Python 3.12 automatically) | Running `dfgen`, tests, and data generation | https://docs.astral.sh/uv/ |
| c | SQL Server 2022 Developer Edition | Hosting `DF_ERP` and `DF_DW` (Windows) | https://www.microsoft.com/en-us/sql-server/sql-server-downloads |
| d | SQL Server Management Studio (SSMS) | Running `sql/erp/` scripts and loading CSVs (Windows) | https://learn.microsoft.com/en-us/ssms/ |
| e | Power BI Desktop | Building dashboards from `rpt.*` views (Windows) | https://powerbi.microsoft.com/desktop/ |

Python 3.12 is pinned in `.python-version` and `pyproject.toml`. Do not use the system Python directly; always run commands through `uv`.

On Windows PowerShell, install `uv` once with:

```powershell
powershell -ExecutionPolicy ByPass -c "irm https://astral.sh/uv/install.ps1 | iex"
```

On macOS or Linux, install `uv` once with:

```bash
curl -LsSf https://astral.sh/uv/install.sh | sh
```

---

## 2. Quick Start — Clone and Generate the Data

Generated CSV files stay out of git (`.gitignore` excludes `data/raw/`, `data/processed/`, and `data/feature/` content). Because `dfgen` uses a fixed seed (`20100101`), every teammate generates the **exact same files** locally in under one minute.

### Step 1: Clone the repository and sync the Python environment

```bash
git clone https://github.com/nirajmehta960/EnterpriseFlow.git
cd EnterpriseFlow
uv sync
```

`uv sync` creates `.venv/`, installs Python 3.12 if needed, and installs the locked packages from `uv.lock`.

### Step 2: Generate the full 2010–2019 dataset

```bash
uv run dfgen generate --profile full --out data
```

This runs offline in about 45 seconds and writes:

- **`data/raw/extracts/`** (~198 MB, **33 CSV files**, one file per table) — dirty source extracts shaped like three operational systems, plus clean reference files.
- **`data/processed/truth/`** (~289 MB, **32 CSV files** plus `history/`) — clean reference copy used only to verify ETL cleaning.
- **`data/processed/dq_issue_log.csv`** — log of every planted data-quality defect (`DQ01` to `DQ17`).
- **`data/processed/manifest.json`** — seed, config hash, row counts, and SHA-256 checksums for every file.
- **`data/feature/`** — empty placeholder folder reserved for Phase 8 AI/ML feature engineering.

To generate a quick 2-year sample instead (`2010–2011`, runs in a few seconds):

```bash
uv run dfgen generate --profile small --out data
```

To override the random seed or output directory:

```bash
uv run dfgen generate --profile full --seed 20100101 --out data
```

### Step 3: Validate the generated dataset

```bash
uv run dfgen validate --path data --profile full
```

Expected output:

- All **8 `CRITICAL` checks** pass (`foreign_keys`, `process_dates`, `no_negative_stock`, `stock_roll_forward`, `one_source_per_movement`, `blocked_orders_never_ship`, `manufacturing_integrity`, `customer_invoice_reconciliation`).
- **7 of 8 `WARNING` checks** pass (`state_share`, `late_share`, `price_ranges_2019`, `rejection_share`, `split_share`, `supplier_payment_reconciliation`, `gross_margin_range`).
- The single `WARNING` (`balance`) reports `0` empty months, `1` of `11,040` product-months under 10 lines, and largest product revenue share `4.7%`. The overall status prints `ALERT` (never `HALT`).

Validation writes `data/processed/validation_report.json`.

### Step 4: Verify code quality and determinism (optional)

```bash
uv run ruff check .
uv run ruff format --check .
uv run pytest
```

Expected result: all checks pass, 47 files formatted, and `83 passed`.

To prove two runs produce bit-for-bit identical files (replace `/tmp` with a local folder such as `C:\temp` on Windows):

```bash
uv run dfgen generate --profile full --out /tmp/dfgen_check
uv run dfgen compare data/processed/manifest.json /tmp/dfgen_check/processed/manifest.json
```

Expected output: `identical` (exit code `0`).

---

## 3. Create `DF_ERP` and Load the Data in SSMS (Windows)

### Step 1: Create the database, 32 tables, 50 foreign keys, and constraints

1. Open **SSMS** and connect to your local SQL Server 2022 Developer instance (for example `localhost` or `.\SQLEXPRESS`).
2. Open and execute the first four scripts in `sql/erp/` **in order** (press `F5` for each):
   1. `sql/erp/01_create_database_and_schemas.sql` — creates `DF_ERP` and schemas `ref`, `[proc]`, `inv`, `mfg`, `sales`, `fin`.
   2. `sql/erp/02_create_tables.sql` — creates all **32** operational tables (PKs, UKs, and provenance columns).
   3. `sql/erp/03_create_foreign_keys_and_indexes.sql` — creates all **50** foreign keys and **12** indexes.
   4. `sql/erp/04_check_constraints.sql` — creates **18** domain `CHECK` constraints.
3. All four schema scripts are safe to re-run (idempotent).

### Step 2: Load all 32 clean CSVs into `DF_ERP` (`BULK INSERT`)

1. Open `sql/erp/05_load_truth_data.sql` in **SSMS**.
2. Press **`Ctrl+H`** (Find and Replace) and replace every occurrence of:
   - `C:\PATH_TO_REPO`
   - with the full path to your cloned repo (for example `C:\Users\yourname\EnterpriseFlow` — no trailing backslash).
3. Press **`F5`** to run the script. It loads all **32 CSVs** from `data\processed\truth\` in foreign-key-safe order and ends with a `COUNT(*)` verification query across all 32 tables.
4. **Permissions tip (if you see "Access is denied"):** SQL Server's Windows service account needs read access to your `data\processed\truth\` folder. Right-click the `data` folder -> **Properties** -> **Security** -> **Edit** -> add `NT Service\MSSQLSERVER` (or `NT Service\MSSQL$SQLEXPRESS` for Express) with **Read & execute** permission, then re-run `05_load_truth_data.sql`.

### Step 3: Verify loaded row counts

Compare the query output at the bottom of `05_load_truth_data.sql` against these exact counts (seed `20100101`, profile `full`):

| Schema | Expected row counts |
|---|---|
| `ref` | `state` 51, `location` 5, `product_department` 5, `item_category` 16, `item` 104, `department` 6, `reason_code` 5, `service_area` 51, `freight_rate` 16 |
| `proc` | `supplier` 35, `supplier_item` 137, `purchase_order` 9,151, `purchase_order_line` 10,295, `goods_receipt` 10,721, `goods_receipt_line` 11,650 |
| `mfg` | `bom` 86, `production_order` 739, `production_issue` 2,841 |
| `inv` | `item_location_policy` 402, `stock_transfer` 2,926, `inventory_transaction` 670,424 |
| `sales` | `customer` 62,408, `sales_order` 248,812, `sales_order_line` 733,982, `shipment` 224,817 |
| `fin` | `customer_invoice` 224,817, `customer_receipt` 223,748, `supplier_invoice` 10,751, `supplier_invoice_line` 11,690, `supplier_payment` 10,594, `budget` 840, `operating_expense` 2,880 |

### Alternative: Load a single CSV with the SSMS GUI Wizard

Right-click `DF_ERP` -> **Tasks** -> **Import Flat File...** (for UTF-8 CSVs) or **Import Data...** (choose *Flat File Source*, code page `65001` UTF-8 for `purchasing_warehouse/`, `accounting/`, `reference/`, and `truth/`, or code page `1252` / ISO-8859-1 for `order_management/`). Note that `data\raw\extracts\` contains intentionally dirty rows (`DQ01`–`DQ17`) meant for ETL cleaning practice in Phase 5.

### Step 4: Build `DF_DW` and Connect Power BI Desktop

Once `DF_ERP` is loaded, execute the nine scripts in `sql/dw/` **in order** inside SSMS:

1. `sql/dw/01_create_dw_database_and_schemas.sql` — creates `DF_DW`, schemas `dw`, `rpt`, `etl`, and default three-way-match tolerances (`0` units qty, `1%` price).
2. `sql/dw/02_create_dimensions.sql` — creates all **15** conformed dimensions with unknown member `-1`.
3. `sql/dw/03_create_facts.sql` — creates all **18** fact tables covering all **51 KPIs** in `docs/requirements/kpi_dictionary.csv`.
4. `sql/dw/04_load_dimensions.sql` — populates `dim_date` (`2009–2020`), static dims, SCD1 dims, and SCD2 `dim_item` / `dim_supplier`.
5. `sql/dw/05_load_o2c_and_inv_facts.sql` — loads order-to-cash, inventory movements, and stock transfers.
6. `sql/dw/06_load_p2p_and_fin_facts.sql` — loads procure-to-pay (including three-way match), budgets, and operating expenses.
7. `sql/dw/07_load_mfg_and_snapshot_facts.sql` — loads manufacturing, `fact_inventory_daily` (~1.47M rows), and `fact_open_item_monthly` (AP/AR ageing).
8. `sql/dw/08_create_rpt_views.sql` — creates the **8** Power BI–facing `rpt.vw_*` views.
9. `sql/dw/09_reconciliation_checks.sql` — verifies `$0.00` differences between `DF_DW` and `DF_ERP`, `0` orphan `-1` keys, three-way-match counts, and gross margins.

Then open **Power BI Desktop** -> **Get Data** -> **SQL Server** -> connect to `localhost` / `DF_DW` and select only the `rpt.*` views.

---

## 4. Understand the Generated Data Layout

```text
data/
├── raw/
│   └── extracts/
│       ├── order_management/      5 CSVs (ISO-8859-1 / latin-1, MM/DD/YYYY HH:MM)
│       ├── purchasing_warehouse/ 13 CSVs (UTF-8, YYYY-MM-DD)
│       ├── accounting/            7 CSVs (UTF-8, DD-Mon-YYYY, currency text "$14,500.00")
│       └── reference/             8 clean reference CSVs (UTF-8)
├── processed/
│   ├── truth/                    32 clean ERP CSVs + history/ (verify ETL only; never load directly)
│   ├── dq_issue_log.csv          Planted DQ01–DQ17 defect log
│   ├── manifest.json             Row counts and SHA-256 checksums
│   └── validation_report.json    Output of dfgen validate
├── feature/                      Reserved for Phase 8 AI/ML feature engineering
└── manifests/
    └── dataco.json               Committed receipt of the original DataCo calibration dataset
```

Snapshot tables (`item.csv`, `supplier.csv`, `supplier_item.csv` under `purchasing_warehouse/`) include a `snapshot_month` column for SCD Type 2 tracking. `sales_order_line.csv` and `inventory_transaction.csv` include a `batch_month` column so late-arriving rows (`DQ14`) remain visible.

---

## 5. Understand the Repository Structure

```text
config/            YAML and CSV inputs (catalogue, BOM, raw materials, suppliers, seasonality, DQ rates)
data/              raw/, processed/, feature/ (gitignored) and manifests/ (committed)
docs/              Central documentation index (docs/README.md), plans, models, requirements
notebooks/         DataCo calibration script (reference only)
sql/erp/           SQL Server 2022 DDL scripts (run 01 to 04 in SSMS)
src/dfgen/         Deterministic Python generator (config, prices, master, demand, sim, finance, extracts, validate)
tests/             pytest suite (83 tests)
PHASE_*.md         Phase-by-phase tracking files (Phases 0 to 8)
PROJECT_PLAN.md    Overall roadmap and team role ownership
pyproject.toml     Package metadata and tool configuration
uv.lock            Locked Python dependency versions
```

---

## 6. Key Documentation

Start at **[docs/README.md](docs/README.md)** for the full index. The most important documents are:

- [docs/phases_0_to_4_plan.md](docs/phases_0_to_4_plan.md) — consolidated status, verified counts, and gate checklist for Phases 0 to 4.
- [docs/data/synthetic_data_plan.md](docs/data/synthetic_data_plan.md) — specification of the 2010–2019 synthetic data, pricing drift, and `DQ01`–`DQ17`.
- [docs/data-model/erp_data_model.md](docs/data-model/erp_data_model.md) — all 32 `DF_ERP` tables, 50 foreign keys, and business rules.
- [docs/dimensional/dimensional_model.md](docs/dimensional/dimensional_model.md) — `DF_DW` star schema, 10 conformed dimensions, 15 fact tables, and 8 `rpt.*` Power BI views.
- [docs/requirements/kpi_dictionary.csv](docs/requirements/kpi_dictionary.csv) — KPI definitions (note: DataCo origin notes are queued for cleanup).
- [docs/requirements/business_requirements.md](docs/requirements/business_requirements.md) and [docs/requirements/data_dictionary_and_source_mapping.md](docs/requirements/data_dictionary_and_source_mapping.md).

---

## 7. Team Collaboration Rules

- **Pull before editing:** Run `git pull` before starting work on shared docs or code.
- **Never commit data files:** `data/raw/`, `data/processed/`, and `data/feature/` contents stay local. Regenerate them anytime with `uv run dfgen generate --profile full --out data`.
- **Keep runs deterministic:** Any change to `src/dfgen/` or `config/` must keep `uv run pytest`, `uv run ruff check .`, and `uv run dfgen compare` passing.
- **DataCo calibration (optional):** DataCo raw files are no longer stored locally. The committed calibration record lives in `data/manifests/dataco.json` and `docs/data/dataco_calibration_profile.md`. Only run `uv run dfgen download` (requires Kaggle credentials in your home folder) if you ever need to re-inspect the original DataCo CSVs.
- **Domain reviews:** Pull requests affecting finance, procurement, or supply chain logic are reviewed by the matching domain lead role (finance lead, procurement lead, or supply chain lead).
