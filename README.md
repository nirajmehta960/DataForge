# DataForge

DataForge is a supply chain, procurement, manufacturing, inventory, sales, and finance data platform built around one fictional US sporting-goods company from **2010-01-01 to 2019-12-31**. The current focus is **Phases 0 through 6**: synthetic data generation (`dfgen`), **SQL Server 2022 + SSMS** on Windows (`DF_ERP` operational database and `DF_DW` star-schema warehouse), and **Power BI Desktop**. Cloud migration (**Azure Data Factory + Snowflake**) and **AI/ML** follow in Phases 7 and 8.

Every operational row is generated deterministically in Python with no external macro events (no COVID-19, no tariffs, no downloaded price indexes) and no Docker or CI setup required.

---

## 1. Prerequisites

| # | Tool | Required for | Where to install |
|---|---|---|---|
| a | Git | Cloning and pulling the repository | https://git-scm.com/ |
| b | `uv` (manages Python 3.12 automatically) | Running `dfgen`, tests, and data generation | https://docs.astral.sh/uv/ |
| c | SQL Server 2022 Developer Edition | Hosting `DF_ERP` and `DF_DW` (Windows) | https://www.microsoft.com/en-us/sql-server/sql-server-downloads |
| d | SQL Server Management Studio (SSMS) | Running `sql/erp/` and `sql/dw/` scripts (Windows) | https://learn.microsoft.com/en-us/ssms/ |
| e | Power BI Desktop | Building dashboards from `rpt.*` views (Windows) | https://powerbi.microsoft.com/desktop/ |

Python 3.12 is pinned in `.python-version` and `pyproject.toml`. Always run Python commands through `uv`.

Install `uv` once on **Windows PowerShell**:

```powershell
powershell -ExecutionPolicy ByPass -c "irm https://astral.sh/uv/install.ps1 | iex"
```

Install `uv` once on **macOS or Linux**:

```bash
curl -LsSf https://astral.sh/uv/install.sh | sh
```

*(Close and reopen your terminal after installing `uv` so it is on your `PATH`.)*

---

## 2. Clone the Repository and Generate the Data

Generated CSV files stay out of git (`.gitignore` excludes `data/raw/`, `data/processed/`, and `data/feature/*`). Because `dfgen` uses a fixed seed (`20100101`), every teammate generates the **exact same files** locally in under one minute.

### Step 1: Clone `DataForge` and sync the Python environment

```bash
git clone https://github.com/nirajmehta960/DataForge.git
cd DataForge
uv sync
```

`uv sync` creates `.venv/`, installs Python 3.12 if needed, and installs locked dependencies from `uv.lock`.

### Step 2: Generate the full 2010–2019 dataset

```bash
uv run dfgen generate --profile full --out data
```

This runs offline in about 45 seconds and creates:

- **`data/raw/extracts/`** (~198 MB, **33 CSV files**, one file per table) — dirty source extracts shaped like three operational systems, plus clean reference files.
- **`data/processed/truth/`** (~289 MB, **32 CSV files** plus `history/`) — clean reference copy loaded into `DF_ERP` (and used to verify ETL cleaning).
- **`data/processed/dq_issue_log.csv`** — log of every planted data-quality defect (`DQ01` to `DQ17`).
- **`data/processed/manifest.json`** — seed, config hash, row counts, and SHA-256 checksums for every file.
- **`data/feature/`** — empty placeholder folder reserved for Phase 8 AI/ML feature engineering.

Optional variants:

```bash
# Quick 2-year sample (2010-2011)
uv run dfgen generate --profile small --out data

# Explicit seed
uv run dfgen generate --profile full --seed 20100101 --out data
```

### Step 3: Validate the generated dataset

```bash
uv run dfgen validate --path data --profile full
```

Expected output:

- All **8 `CRITICAL` checks** pass.
- **7 of 8 `WARNING` checks** pass (gross margins `33.8%–46.5%`, late share `10.9%`, rejection share `1.65%`, split share `14.1%`, max state gap `0.19%`).
- `balance` reports `0` empty months, `1` of `11,040` product-months under 10 lines, and largest product revenue share `4.7%` (overall status prints `ALERT`, never `HALT`).

Validation writes `data/processed/validation_report.json`.

### Step 4: Verify tests and determinism (optional)

```bash
uv run ruff check .
uv run ruff format --check .
uv run pytest
```

Expected result: all checks pass, 47 files formatted, and `83 passed`.

```bash
# Confirm two runs produce bit-for-bit identical checksums (use C:\temp on Windows)
uv run dfgen generate --profile full --out /tmp/dfgen_check
uv run dfgen compare data/processed/manifest.json /tmp/dfgen_check/processed/manifest.json
```

Expected output: `identical` (exit code `0`).

---

## 3. Set Up the `DF_ERP` Database in SSMS (Windows)

Follow these steps to create and populate the operational ERP database (**32 tables, 50 foreign keys**).

### Step 1: Connect to SQL Server in SSMS

1. Launch **SQL Server Management Studio (SSMS)**.
2. In the **Connect to Server** dialog:
   - **Server type:** `Database Engine`
   - **Server name:** `localhost` (or `.\SQLEXPRESS` if you installed SQL Server Express, or your named instance)
   - **Authentication:** `Windows Authentication` (or `SQL Server Authentication` if configured)
3. Click **Connect**.

### Step 2: Create `DF_ERP`, schemas, tables, keys, and constraints

In SSMS, open each script with **File -> Open -> File...** and press **`F5`** (Execute) **in this exact order**:

1. **`sql\erp\01_create_database_and_schemas.sql`** — creates the `DF_ERP` database and schemas `ref`, `[proc]`, `inv`, `mfg`, `sales`, `fin`.
2. **`sql\erp\02_create_tables.sql`** — creates all **32** tables (PKs, UKs, and the 4 standard provenance columns).
3. **`sql\erp\03_create_foreign_keys_and_indexes.sql`** — adds all **50** foreign keys and **12** join/date indexes.
4. **`sql\erp\04_check_constraints.sql`** — adds **18** domain `CHECK` constraints for code columns.

All four scripts are idempotent (safe to re-run). In **Object Explorer**, press **`F5`** on **Databases** to confirm **`DF_ERP`** appears.

### Step 3: Load all 32 clean CSVs into `DF_ERP`

1. Open **`sql\erp\05_load_truth_data.sql`** in SSMS.
2. Press **`Ctrl+H`** (Find and Replace):
   - **Find what:** `C:\PATH_TO_REPO`
   - **Replace with:** your full `DataForge` clone path (for example `C:\Users\yourname\DataForge` — **no trailing backslash**).
   - Click **Replace All**.
3. Press **`F5`** to run the script. It bulk-loads all **32 CSVs** from `data\processed\truth\` in foreign-key-safe order and ends with a `COUNT(*)` verification query across all 32 tables.
   - *(Note: `05_load_truth_data.sql` is meant for a fresh, empty `DF_ERP`. Do not run it twice without clearing the tables first.)*

### Step 4: Verify `DF_ERP` row counts

Compare the query output at the bottom of `05_load_truth_data.sql` against these exact counts (seed `20100101`, profile `full`):

| Schema | Expected row counts |
|---|---|
| `ref` | `state` 51, `location` 5, `product_department` 5, `item_category` 16, `item` 104, `department` 6, `reason_code` 5, `service_area` 51, `freight_rate` 16 |
| `proc` | `supplier` 35, `supplier_item` 137, `purchase_order` 9,151, `purchase_order_line` 10,295, `goods_receipt` 10,721, `goods_receipt_line` 11,650 |
| `mfg` | `bom` 86, `production_order` 739, `production_issue` 2,841 |
| `inv` | `item_location_policy` 402, `stock_transfer` 2,926, `inventory_transaction` 670,424 |
| `sales` | `customer` 62,408, `sales_order` 248,812, `sales_order_line` 733,982, `shipment` 224,817 |
| `fin` | `customer_invoice` 224,817, `customer_receipt` 223,748, `supplier_invoice` 10,751, `supplier_invoice_line` 11,690, `supplier_payment` 10,594, `budget` 840, `operating_expense` 2,880 |

*(Optional GUI alternative: right-click `DF_ERP` -> **Tasks -> Import Flat File...** to load single CSVs interactively. For `data\raw\extracts\`, `order_management\` uses code page `1252` / ISO-8859-1 and the other folders use `65001` UTF-8. Remember `data\raw\extracts\` contains intentionally dirty rows `DQ01`–`DQ17` for ETL cleaning practice.)*

---

## 4. Set Up the `DF_DW` Star-Schema Warehouse in SSMS (Windows)

Once `DF_ERP` is populated and row counts match Step 4 above, build **`DF_DW`** (**15 conformed dimensions, 18 fact tables, 8 Power BI reporting views**) covering all **51 KPIs** in [docs/requirements/kpi_dictionary.csv](docs/requirements/kpi_dictionary.csv).

Open and execute each script in **`sql\dw\`** **in this exact order** (press **`F5`** for each):

1. **`sql\dw\01_create_dw_database_and_schemas.sql`** — creates `DF_DW`, schemas `dw`, `rpt`, `etl`, `etl.match_tolerance` (default: `0` units quantity tolerance, `1%` price tolerance), and `etl.load_run`.
2. **`sql\dw\02_create_dimensions.sql`** — creates all **15** conformed dimensions and seeds the **`-1` unknown member** row on every dimension.
3. **`sql\dw\03_create_facts.sql`** — creates all **18** fact tables with foreign keys to `dw.dim_*` and covering indexes.
4. **`sql\dw\04_load_dimensions.sql`** — loads `dim_date` (`2009-01-01` to `2020-12-31`), 5 static dimensions, 7 SCD1 dimensions, and SCD2 `dim_item` / `dim_supplier`.
5. **`sql\dw\05_load_o2c_and_inv_facts.sql`** — loads `fact_sales_order_line`, `fact_shipment`, `fact_customer_invoice`, `fact_customer_receipt`, `fact_inventory_movement`, and `fact_stock_transfer`.
6. **`sql\dw\06_load_p2p_and_fin_facts.sql`** — loads `fact_purchase_order`, `fact_purchase_order_line`, `fact_procure_to_pay` (committed spending), `fact_goods_receipt_line`, `fact_supplier_invoice_line` (three-way-match flags), `fact_supplier_payment`, `fact_budget`, and `fact_operating_expense`.
7. **`sql\dw\07_load_mfg_and_snapshot_facts.sql`** — loads `fact_production_order`, `fact_production_issue`, **`fact_inventory_daily`** (~1.47M rows; may take 15–60 seconds), and **`fact_open_item_monthly`** (AP/AR ageing buckets).
8. **`sql\dw\08_create_rpt_views.sql`** — creates the **8** Power BI–facing views under `rpt.*`.
9. **`sql\dw\09_reconciliation_checks.sql`** — runs automated QA comparing `DF_DW` totals directly against `DF_ERP`.

*(All `sql\dw\` scripts are safe to re-run: DDL scripts check existence, dimension loads preserve `-1`, fact loads `TRUNCATE` then reload, and views use `CREATE OR ALTER VIEW`.)*

### Verify `DF_DW` reconciliation output (`09_reconciliation_checks.sql`)

Confirm all four result grids returned by script `09`:

- **Grid 1 (Financial totals vs. `DF_ERP`):** Every row shows `diff = 0.00` (Revenue, COGS, Supplier Spend, Inventory Ending Value on `2019-12-31`, Operating Expenses).
- **Grid 2 (Orphan `-1` keys):** `sol_orphans`, `ship_orphans`, `sil_orphans`, and `inv_orphans` are all **`0`**.
- **Grid 3 (Three-way match):** Shows `MATCHED` alongside `PRICE_VARIANCE`, `QTY_VARIANCE`, `BOTH_VARIANCE`, and `DUPLICATE` invoice lines.
- **Grid 4 (Gross margin %):** Every product department and year sits between **`33.8%` and `46.5%`**.

---

## 5. Connect Power BI Desktop to `DF_DW`

1. Open **Power BI Desktop**.
2. Click **Get Data -> SQL Server**.
3. Enter:
   - **Server:** `localhost` (or your SQL Server instance name)
   - **Database:** `DF_DW`
   - **Data Connectivity mode:** `Import` (recommended for speed across 10 years of data)
4. In the Navigator, select **only** the **8 views in the `rpt` schema**:
   - `rpt.vw_sales_performance`
   - `rpt.vw_shipments_and_otif`
   - `rpt.vw_procurement_p2p`
   - `rpt.vw_three_way_match`
   - `rpt.vw_inventory_daily`
   - `rpt.vw_manufacturing`
   - `rpt.vw_finance_ar_ap_cash`
   - `rpt.vw_budget_vs_actual`
5. Click **Load**.
6. Build DAX measures following [docs/requirements/kpi_dictionary.csv](docs/requirements/kpi_dictionary.csv) — avoid summing semi-additive balances (`closing_value`, `closing_quantity`) across multiple dates, and aggregate separate facts to month before combining (such as Gross Profit and Net Profit).

---

## 6. Common SSMS Troubleshooting

| Issue | Cause | Fix |
|---|---|---|
| `Cannot bulk load ... Operating system error code 5 (Access is denied)` | SQL Server service account lacks read permission on `data\` | Right-click `DataForge\data` -> **Properties -> Security -> Edit** -> add `NT Service\MSSQLSERVER` (or `NT Service\MSSQL$SQLEXPRESS` for Express) with **Read & execute** permission |
| `Cannot find the file 'C:\PATH_TO_REPO\...'` | Placeholder path was not replaced | Press `Ctrl+H` in `05_load_truth_data.sql` and replace `C:\PATH_TO_REPO` with your clone path (no trailing backslash) |
| `Database 'DF_ERP' does not exist` | `sql\dw\` scripts ran before `sql\erp\` | Run `sql\erp\01` through `05` first, then run `sql\dw\01` through `09` |
| `Violation of PRIMARY KEY constraint` in `05_load_truth_data.sql` | Script ran twice against a populated `DF_ERP` | Drop and recreate `DF_ERP`, or delete rows in reverse FK order before reloading |

---

## 7. Data and Repository Structure

```text
data/
├── raw/
│   └── extracts/
│       ├── order_management/      5 CSVs (ISO-8859-1 / latin-1, MM/DD/YYYY HH:MM)
│       ├── purchasing_warehouse/ 13 CSVs (UTF-8, YYYY-MM-DD)
│       ├── accounting/            7 CSVs (UTF-8, DD-Mon-YYYY, currency text "$14,500.00")
│       └── reference/             8 clean reference CSVs (UTF-8)
├── processed/
│   ├── truth/                    32 clean ERP CSVs + history/ (loaded into DF_ERP)
│   ├── dq_issue_log.csv          Planted DQ01-DQ17 defect log
│   ├── manifest.json             Row counts and SHA-256 checksums
│   └── validation_report.json    Output of dfgen validate
├── feature/                      Reserved for Phase 8 AI/ML feature engineering
└── manifests/
    └── dataco.json               Committed receipt of the original DataCo calibration dataset
```

```text
config/            YAML and CSV inputs (catalogue, BOM, raw materials, suppliers, seasonality, DQ rates)
docs/              Central documentation index (docs/README.md), plans, models, requirements
notebooks/         DataCo calibration script (reference only)
sql/erp/           SQL Server 2022 scripts to build and load DF_ERP (01 to 05)
sql/dw/            SQL Server 2022 scripts to build, load, and verify DF_DW (01 to 09)
src/dfgen/         Deterministic Python generator package
tests/             pytest suite (83 tests)
PHASE_*.md         Phase-by-phase tracking files (Phases 0 to 8)
PROJECT_PLAN.md    Overall roadmap and team role ownership
pyproject.toml     Package metadata and tool configuration
uv.lock            Locked Python dependency versions
```

Snapshot tables (`item.csv`, `supplier.csv`, `supplier_item.csv` under `purchasing_warehouse/`) include a `snapshot_month` column for SCD Type 2 tracking. `sales_order_line.csv` and `inventory_transaction.csv` include a `batch_month` column so late-arriving rows (`DQ14`) remain visible.

---

## 8. Key Documentation and Team Rules

Start at **[docs/README.md](docs/README.md)** for the full index:

- [docs/phases_0_to_4_plan.md](docs/phases_0_to_4_plan.md) — consolidated status, verified counts, and gate checklist for Phases 0 to 4.
- [docs/data/synthetic_data_plan.md](docs/data/synthetic_data_plan.md) — 2010–2019 synthetic data design, pricing drift, and `DQ01`–`DQ17`.
- [docs/data-model/erp_data_model.md](docs/data-model/erp_data_model.md) — all 32 `DF_ERP` tables, 50 foreign keys, and business rules.
- [docs/dimensional/dimensional_model.md](docs/dimensional/dimensional_model.md) — `DF_DW` star schema, 15 conformed dimensions, 18 fact tables, and 8 `rpt.*` views.
- [docs/requirements/kpi_dictionary.csv](docs/requirements/kpi_dictionary.csv) — all 51 KPI definitions aligned to `DF_DW`.
- [docs/requirements/business_requirements.md](docs/requirements/business_requirements.md) and [docs/requirements/data_dictionary_and_source_mapping.md](docs/requirements/data_dictionary_and_source_mapping.md).

**Collaboration guidelines:**

- Pull before editing (`git pull`).
- Never commit generated CSVs (`data/raw/`, `data/processed/`, and `data/feature/*` stay local).
- Keep runs deterministic (`uv run pytest`, `uv run ruff check .`, and `uv run dfgen compare`).
- Pull requests affecting finance, procurement, or supply chain logic are reviewed by the matching domain lead role (finance lead, procurement lead, or supply chain lead).
