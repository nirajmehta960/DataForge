# Phase 4: Synthetic Data Generator (`dfgen`)

| Status | Owner | Days | Depends on |
|---|---|---|---|
| Slices A, C, and B implemented and verified on 2010 to 2019 with synthetic price drift (2026-12-19) | Supply chain lead | D2–D12 | Phase 0 cleansing rules; Phase 1 configs; Phase 2 physical ERP model |

Part of the [project plan](PROJECT_PLAN.md).

## Objective

Build `dfgen`, a deterministic Python generator that writes every record of the project as [synthetic_data_plan.md](docs/data/synthetic_data_plan.md) version 0.3 defines the data: one fictional US company that makes strength equipment and sells fitness and American team-sports products, from 2010-01-01 to 2019-12-31, with no external macro events and offline synthetic price drift.

Each run writes two outputs from one seed:

a. A clean truth dataset: one CSV file per table of [erp_data_model.md](docs/data-model/erp_data_model.md). Tests use the truth dataset to check the ETL result.

b. Dirty monthly source extracts from three imitated operational systems, with a log of every planted data-quality issue. The Phase 5 ETL loads the extracts into `DF_ERP`.

The synthetic data plan states what the data must look like. The phase file states how `dfgen` is built.

## Who does what

| Supply chain lead (supply chain and platform) | Finance lead | Procurement lead |
|---|---|---|
| Framework: command-line tool, configuration, seeds, price book, output writer, manifest, validation framework, CI. Master data; demand; the daily stock simulation; manufacturing (slice B); source extracts and the issue log | Customer invoices and receipts, operating expenses and budgets (slice C); finance validation checks; review of the price index files | Suppliers, supplier items and the sourcing shift; purchase order, goods receipt and supplier invoice rules, including the three-way-match exceptions; supplier payments; the tariff table; procurement validation checks |

## Timeline

| Day | Supply chain lead | Finance lead | Procurement lead |
|---|---|---|---|
| D2 | Phase 0 handover: package skeleton, configuration loading, named random streams, validation framework, CI | Review the price index list | Review the tariff table |
| D5 | Price book; master data; demand (customers, orders, order lines) | | Supplier and supplier item configuration |
| D6 | Daily stock simulation: shipments, backorders, transfers from the plant | | Purchase orders, deliveries, rejections; stand-in contract manufacturer |
| D7 | Slice A integration: truth files, slice A extracts, issue log, manifest, validation passing | Finance validation checks | Procurement validation checks |
| D8 to D10 | | Slice C: customer invoices and receipts, supplier invoices and payments with the procurement lead, operating expenses, budgets | Supplier invoices, three-way-match exceptions, payments |
| D11 | Slice B: bills of materials, production orders, material issues, scrap, pandemic plant rules | | Raw-material purchasing |
| D12 | Slice B integration: stand-in supplier switched off; full run; determinism check; every check in the synthetic data plan section 13 | | |

## Scope and deliverables

### 1. Run the pipeline stages

**Purpose:** fix the order of the stages and what each stage reads and writes.

`dfgen generate` runs the stages below in order. Demand is generated in bulk first, because demand does not depend on stock. Only the stock simulation steps day by day, because shipping, backorders, cancellations and replenishment all depend on the stock of the day before. Money is generated in bulk last, from the finished events.

| # | Stage | Module | Reads | Writes | Style |
|---|---|---|---|---|---|
| a | Load the configuration | `dfgen.config` | Files under `config/` | Validated settings objects | Not applicable |
| b | Build the price book | `dfgen.prices` | Price index files, 2019 price anchors, the tariff table | Monthly list price per item; monthly price per supplier item and raw material, including duty; monthly freight, wage and CPI factors | Bulk (pandas) |
| c | Build the master data | `dfgen.master` | Configuration | `ref.state`, `ref.location`, `ref.product_department`, `ref.item_category`, `ref.item`, `ref.department`, `ref.reason_code`, `ref.service_area`, `ref.freight_rate`, `proc.supplier`, `proc.supplier_item`, `mfg.bom` | Bulk |
| d | Generate demand | `dfgen.demand` | Master data, price book, events | `sales.customer`, `sales.sales_order`, `sales.sales_order_line` with list price, normal discount and ship mode; canceled and suspected-fraud orders marked | Bulk |
| e | Simulate stock day by day | `dfgen.sim` | Demand, master data, price book, events | `sales.shipment`; final order statuses and clearance discounts; `proc.purchase_order`, `proc.purchase_order_line`, `proc.goods_receipt`, `proc.goods_receipt_line`, `inv.stock_transfer`, `mfg.production_order`, `mfg.production_issue`, `inv.inventory_transaction`, `inv.item_location_policy` | Day by day |
| f | Generate money | `dfgen.finance` | Simulation output, price book | `fin.customer_invoice`, `fin.customer_receipt`, `fin.supplier_invoice`, `fin.supplier_invoice_line`, `fin.supplier_payment`, `fin.operating_expense`, `fin.budget` | Bulk |
| g | Write the truth dataset | `dfgen.output` | Every table | `data/generated/truth/<schema>.<table>.csv` | Not applicable |
| h | Write the source extracts | `dfgen.extracts` | Truth tables, `config/dirty_data.yaml` | `data/generated/extracts/<system>/<table>_<yyyy>_<mm>.csv`, `data/generated/dq_issue_log.csv` | Bulk |
| i | Write the manifest | `dfgen.output` | Every written file | `data/generated/manifest.json` | Not applicable |

`dfgen validate` is a separate command that reads the written files and writes `data/generated/validation_report.json` (section 7, "Validate every run").

### 2. Simulate stock day by day

**Purpose:** define the daily loop that turns demand into shipments, purchases, transfers and production.

a. **State.** For every item and site the simulation holds quantity on hand, value on hand (the moving weighted average cost is value divided by quantity), quantity on order, and, for every DC, the waiting orders in order-date order.

b. **Steps of each day, in the order listed:**

| # | Step | What happens |
|---|---|---|
| a | Start of month and quarter | On the first day of a month, every item at a DC with more than 120 days of supply gets the clearance discount for the month (synthetic data plan section 6.8, item d). On the first day of a quarter, reorder points are recalculated (synthetic data plan section 7.2, item a) |
| b | Receive | Supplier deliveries, transfers and production output due today arrive. Each arrival writes one `inv.inventory_transaction` row and updates the moving weighted average cost. Deliveries due at the plant while the plant is closed wait until the plant reopens |
| c | Ship | Each DC works through waiting orders, then the day's new orders, in order-date order. An order ships only when every line is in stock, because an order ships once and complete (erp_data_model.md section 3, rule g) |
| d | Cancel | Orders that have waited more than 21 days are canceled |
| e | Replenish | Every item and site whose stock on hand plus stock on order, minus waiting demand, is below the reorder point raises a purchase order (bought products at a DC, raw materials at the plant), a transfer from the plant (made products at a DC, leaving on Mondays) or a production order (made products at the plant) |
| f | Produce | Production orders whose raw materials are in stock start while the plant is open and within the weekly capacity limit; material issues write `inv.inventory_transaction` rows; output arrives after the production time, with scrap |

c. **Supplier behaviour is drawn when a purchase order is raised**: lead time, late or on time, split deliveries and the rejected share, from the supplier profile and the active events. Drawing every random value of a document at the moment the document is created keeps the random order fixed, so the same seed always gives the same documents.

d. **Pandemic rules** come from `config/events.yaml`: plant closure dates, weekly capacity limits after reopening, extra DC handling and carrier days, and the cancellation of open team-sports purchase order lines. The demand multipliers are applied earlier, in the demand stage.

e. **Reorder settings.** The `inv.item_location_policy` table is written once, at the end of the run, with the values of the last quarter. The quarterly values used inside the simulation are not stored, because the data model keeps one row per item and site.

f. **Speed.** The loop runs over 4,383 days. Inside a day, stock checks use numpy arrays over items and sites, and orders are handled one at a time. The target is a full run in under 10 minutes and under 4 GB of memory on a laptop with 16 GB.

### 3. Keep every run deterministic

**Purpose:** make one seed reproduce identical files on every machine.

a. One root seed comes from `config/dfgen.yaml` or the `--seed` option. Each module draws from a named stream of the module's own, created with `numpy.random.default_rng(numpy.random.SeedSequence(seed, spawn_key=(zlib.crc32(name.encode()),)))`. Because each stream is identified by name, adding a new module never changes the numbers of an existing module.

b. No data file depends on the wall clock, the machine or the iteration order of a Python set. The `created_at` and `modified_at` columns come from simulated dates.

c. Every file is sorted by primary key, amounts are rounded to 2 decimals and quantities to 3, and files are written with a fixed number format and `\n` line endings.

d. The manifest records the seed, the `dfgen` version, the git commit, the event settings, a hash of the configuration, and the row count and SHA-256 checksum of every file. The determinism check compares the file checksums of two runs.

### 4. Commit the price index data

**Purpose:** keep runs offline and reproducible while prices follow published data.

a. The monthly values from 2013-01 to 2025-12 of every index in the synthetic data plan section 6.7 are committed as `config/price_indexes/<series_id>.csv`. The `config/price_indexes.csv` file maps each price group to the series identifier, the publisher and the source URL.

b. The `dfgen prices fetch` command downloads the series from FRED, the public data service of the Federal Reserve Bank of St. Louis, and rewrites the committed files. The command runs only when the team decides to refresh the data, and the change is reviewed in a pull request like any other change.

c. `dfgen generate` never uses the network. When a series file is missing, the run stops with an error that names the missing file.

d. Ocean freight inside import prices follows the producer price index for deep sea freight transportation, because that index covers every month from 2013 and reflects the contract rates a mid-sized importer pays. The container spot rate published by the US Bureau of Transportation Statistics starts only in 2020 and is used for comparison, not as an input.

### 5. Build in slices

**Purpose:** deliver usable data early and protect finance if time runs short.

| # | Slice | Scope | Stand-ins |
|---|---|---|---|
| a | A: Buy, stock, sell | Price book; master data; customers, orders and order lines; the daily stock simulation for the four DCs and the plant's finished-goods stock; purchase orders and deliveries of bought products; transfers from the plant; shipments; inventory movements at moving weighted average cost; extracts and issue log for the slice A tables | Made products are bought from a stand-in contract-manufacturer supplier and delivered to the plant, then transferred to the DCs as in the final design |
| b | C: Money | Customer invoices and receipts, supplier invoices with the three-way-match exceptions, supplier payments, operating expenses by department, budgets; extracts for the finance tables | None |
| c | B: Make | Bills of materials, raw materials and raw-material purchasing, production orders, material issues, yield and scrap, delays with reason codes, plant closure and capacity rules; extracts for the manufacturing tables | The stand-in supplier is switched off, and production replaces the stand-in purchases across the whole history |

Slice B changes purchase spend, cash timing and average costs, so every check is re-run after slice B lands. Each slice adds the extract mappings and data-quality issues of the tables the slice produces.

### 6. Write the configuration files

**Purpose:** keep every business number in reviewed configuration, not in code.

| # | File | Holds |
|---|---|---|
| a | `config/dfgen.yaml` | Seed, start and end dates, baseline volume, growth, noise, segment shares, rates from the synthetic data plan sections 6 to 8, and the run profiles |
| b | `config/events.yaml` | One block per event: on or off, dates, multipliers, plant closure and capacity dates |
| c | `config/dirty_data.yaml` | Rate and switch of each data-quality issue DQ01 to DQ17 |
| d | `config/catalogue.csv` | The 92 products: code, name, category, make or buy, weight, tariff heading, 2019 list price |
| e | `config/raw_material_prices.csv` | The 12 raw materials: unit, 2019 price, supplier country |
| f | `config/bom.csv` | Raw materials per unit of each made product |
| g | `config/suppliers.csv` | About 36 fictional suppliers: name, country, lead time range, on-time rate, payment terms, approval date |
| h | `config/supplier_items.csv` | Which supplier sells which item, preferred flag, price offset |
| i | `config/seasonality.csv` | Monthly index per category |
| j | `config/regional_preference.csv` | Demand multiplier per category and census region |
| k | `config/state.csv` | State code, name, census region, population share, centroid latitude and longitude |
| l | `config/us_city.csv` | Largest cities of every state with one ZIP code each |
| m | `config/dc_location.csv` | Latitude and longitude of the plant and the four DCs |
| n | `config/price_indexes.csv` and `config/price_indexes/` | Index mapping and committed monthly index values (section 4, "Commit the price index data") |
| o | `config/tariffs.csv` | Duty rate by country of origin, tariff heading and date range |
| p | `config/departments.csv`, `config/reason_codes.csv` | Reference codes |

### 7. Validate every run

**Purpose:** prove a run is correct before anyone uses the data.

a. Every check has a severity. A CRITICAL failure means the data is wrong; a WARNING means a calibration target is missed. The JSON report's overall result is CONTINUE (no failures), ALERT (warnings only) or HALT (any critical failure), and `dfgen validate` exits with a non-zero code on HALT.

b. CRITICAL checks: every foreign key resolves; document dates follow the process order (purchase order before receipt before invoice before payment, order before shipment, production start before production output); no stock goes negative on any day; opening stock plus movements equals closing stock in quantity and value for every item, site and month; every inventory movement fills exactly one source key; canceled and suspected-fraud orders have no shipment; two runs with the same seed give identical checksums.

c. WARNING checks: every check in the synthetic data plan section 13 that measures a target, such as balance, population share, exception rates, data-quality issue rates, price ranges, gross margin and the pandemic patterns. Checks that need a period outside the run, such as the pandemic checks in the small profile, report INFO and are skipped.

### 8. Use the commands

| # | Command | What the command does |
|---|---|---|
| a | `uv run dfgen download` | Downloads the DataCo files and writes the manifest (Phase 0) |
| b | `uv run dfgen prices fetch` | Refreshes the committed price index files from FRED |
| c | `uv run dfgen generate --profile full --seed 20140101` | Runs every stage and writes the truth dataset, the extracts, the issue log and the manifest under `data/generated/` |
| d | `uv run dfgen generate --profile small` | Runs 2014-01 to 2015-12 at 500 order lines a month, for tests and CI |
| e | `uv run dfgen validate` | Runs every check on `data/generated/` and writes the JSON report |
| f | `uv run dfgen dw build` | Runs the warehouse procedures in order (Phase 5) |

### 9. Lay out the package

| # | Path | Holds |
|---|---|---|
| a | `src/dfgen/cli.py` | The typer command-line tool |
| b | `src/dfgen/config.py` | Pydantic settings models and loaders |
| c | `src/dfgen/rng.py` | Named random streams |
| d | `src/dfgen/prices.py` | Price book |
| e | `src/dfgen/master/` | Reference, supplier, item and bill of materials tables |
| f | `src/dfgen/demand/` | Customers, orders and order lines |
| g | `src/dfgen/sim/` | Daily stock simulation, procurement, transfers and production |
| h | `src/dfgen/finance/` | Invoices, receipts, payments, expenses and budgets |
| i | `src/dfgen/extracts/` | Source extract writers and data-quality issue planting |
| j | `src/dfgen/output.py` | Truth writer and manifest |
| k | `src/dfgen/validate/` | Checks and the JSON report |
| l | `src/dfgen/download.py` | DataCo download and price index fetch |
| m | `tests/` | Mirrors `src/dfgen/`; uses the small profile and hand-built rows |

### 10. Use the listed libraries

a. pandas and numpy, for tables and random numbers.

b. pydantic and PyYAML, for configuration.

c. typer, for the command-line tool.

d. kaggle, for `dfgen download`.

e. pytest and ruff, for tests and linting.

Supplier names are written by hand in `config/suppliers.csv` instead of generated with Faker, so that no generated name matches a real company by chance.

### 11. Leave the listed choices to the builder

a. Internal data structures of the simulation, as long as the steps in section 2 run in the stated order.

b. Exact distributions inside each stated range, for example how lead times spread between 35 and 60 days.

c. Column order inside extract files, as long as each extract matches the system conventions in the synthetic data plan section 9.2.

### 12. Write keys, history and provenance in the outputs

**Purpose:** fix the columns, identifiers and history that the truth files and the extracts carry, so the ETL result can be compared with the truth.

a. **Columns.** Truth files carry every column of [erp_data_model.md](docs/data-model/erp_data_model.md) version 0.1, plus the four standard columns, under the logical column names. The 14 attribute removals proposed for the data model are not applied until the team decides, so every column is written; dropping a column later changes only the writer. Phase 2 has no physical DDL yet, so the logical model is the contract.

b. **Codes agreed with the synthetic data plan.** `sales.customer.segment` uses CONSUMER, BUSINESS and INSTITUTION (synthetic data plan section 14, row d). Raw materials sit under a RAW_MATERIALS product department with the categories METALS, POLYMERS, COMPONENTS and PACKAGING. Receipt rejections use the reason codes DAMAGED, WRONG_SPEC and LATE_SHIPMENT (erp_data_model.md section 16, rows e and f).

c. **Provenance.** `source_system` names the imitated system that owns the row: OMS (order management system), PWS (purchasing and warehouse system), ACCT (accounting system) or REF (reference data written once). `source_record_id` is the source system's own identifier: the document number for a header (`SO-2016-000123`), the document number and a two-digit line number for a line (`SO-2016-000123-02`), and a running number for a stock movement (`IT-000001234`).

d. **Keys in the extracts.** Extracts carry business keys and source record identifiers, never the surrogate keys of the truth files; `DF_ERP` assigns surrogate keys of its own. Tests join the ETL result to the truth on `source_system` and `source_record_id`. Duplicate removal (DQ01) and late-arriving rows (DQ14) work on the same identifiers.

e. **History of master data.** Truth files hold the values in force on 2025-12-31. The item, supplier and supplier item extracts are written every month as full snapshots, so the ETL sees list price changes, supplier price changes, preferred-supplier changes and supplier status changes, and Phase 5 can build the SCD2 history of `dim_item` and `dim_supplier`. Customers never change, so each customer appears once, in the extract of the month the customer was created. The `data/generated/truth/history/` folder holds the monthly values, for testing the SCD2 result.

f. **Settling three-way-match exceptions (slice C, for finance lead review).** Every supplier invoice is paid as billed by one payment, so quantity and price exceptions become overpayments that the dashboards can show. A duplicate invoice arrives with a new invoice number from the supplier, which keeps the invoice number unique per supplier, and is paid like any other invoice.

## Exit criteria

- **Per slice:** `uv run dfgen validate` reports no CRITICAL failure, and every WARNING is recorded in "Verification results" with the reason.
- **End of phase:**
  - all three slices, the extracts, the issue log and the manifest are produced by one `uv run dfgen generate --profile full` run
  - two runs with the same seed produce identical checksums
  - `uv run pytest` passes in CI
  - a full run finishes in under 10 minutes on a 16 GB laptop
  - the row counts are recorded against the synthetic data plan section 11

## Detailed plan

The detailed plan below covers slice A (buy, stock, sell). The plans for slice C and slice B are added under the same heading when slice A passes the gate in task 17.

**Purpose:**

a. Apply the agreed segment, raw-material category and rejection reason codes to `docs/data-model/erp_data_model.md`.

b. Write the run settings (`config/dfgen.yaml`, `config/events.yaml`, `config/dirty_data.yaml`), the reference content files under `config/`, and the loaders in `src/dfgen/config.py` and `src/dfgen/rng.py`.

c. Add the `dfgen prices fetch` command and commit the price index files under `config/price_indexes/`.

d. Build the price book in `src/dfgen/prices.py`, the table schemas and truth writer in `src/dfgen/schema.py` and `src/dfgen/output.py`, and the master data in `src/dfgen/master/`.

e. Generate customers, orders and order lines in `src/dfgen/demand/`, and simulate stock day by day in `src/dfgen/sim/`: shipments, backorders, purchase orders, receipts, transfers from the plant and the stand-in contract manufacturer.

f. Add `dfgen generate`, `dfgen validate` and `dfgen compare`, the slice A checks in `src/dfgen/validate/`, the slice A source extracts and data-quality issues in `src/dfgen/extracts/`, and the determinism check in CI.

Sections labelled **Task** require action. Every other section is reference.

### 1. Build index

| # | Piece | Location | Task |
|---|---|---|---|
| a | Agreed codes in the data model | `docs/data-model/erp_data_model.md` | Task 3 |
| b | Settings, named random streams, settings files | `src/dfgen/config.py`, `src/dfgen/rng.py`, `config/dfgen.yaml`, `config/events.yaml`, `config/dirty_data.yaml` | Task 4 |
| c | Reference content files and the content loader | `config/*.csv`, `src/dfgen/content.py` | Task 5 |
| d | Price index files and `dfgen prices fetch` | `config/price_indexes/`, `src/dfgen/download.py`, `tests/fixtures/price_indexes/` | Task 6 |
| e | Price book | `src/dfgen/prices.py` | Task 7 |
| f | Table schemas and truth writer | `src/dfgen/schema.py`, `src/dfgen/output.py` | Task 8 |
| g | Master data | `src/dfgen/master/` | Task 9 |
| h | Customers, orders and order lines | `src/dfgen/demand/` | Task 10 |
| i | Stock ledger at moving weighted average cost | `src/dfgen/sim/ledger.py` | Task 11 |
| j | Purchasing and deliveries | `src/dfgen/sim/procurement.py` | Task 12 |
| k | Daily simulation loop | `src/dfgen/sim/engine.py`, `src/dfgen/sim/shipping.py` | Task 13 |
| l | Validation framework and slice A checks | `src/dfgen/validate/` | Task 14 |
| m | Pipeline, commands, manifest, history files, CI determinism check | `src/dfgen/pipeline.py`, `src/dfgen/cli.py`, `.github/workflows/ci.yml` | Task 15 |
| n | Slice A source extracts and data-quality issues | `src/dfgen/extracts/` | Task 16 |

### 2. Shared rules for every slice A task

a. Every module that needs random numbers takes one `numpy.random.Generator` from `Streams.get(name)` (task 4) at the start of the stage and reuses the generator for the whole stage. A stream name is the module path, for example `demand.orders`.

b. Surrogate keys start at 1 and follow creation order. Document numbers follow the patterns `SO-<yyyy>-<6 digits>` (orders), `PO-<yyyy>-<6 digits>`, `GR-<yyyy>-<6 digits>`, `TR-<yyyy>-<6 digits>` and `C<7 digits>` (customers), where `<yyyy>` is the document year and the number runs across the whole history.

c. Every truth table carries the four standard columns. `source_system` is OMS, PWS or REF (task 8 sets the system per table). `source_record_id` follows the design section 12, item c. `created_at` is the simulated date and time the row was created; `modified_at` is the date and time of the last event that changed the row (a status change, a receipt, a cancellation), otherwise equal to `created_at`. Master data rows use `2013-12-31 00:00:00` or the supplier approval date.

d. Tests use the `small` profile and the fixture price index files in `tests/fixtures/price_indexes/`, so tests never need the network or the real index files.

### 3. Task — Apply the agreed codes to the data model

**Purpose:** make `erp_data_model.md` agree with the synthetic data plan before any writer depends on the codes.

| | |
|---|---|
| Owner | Supply chain lead (review: finance lead for item c, procurement lead for items d and e) |
| Files | a. `docs/data-model/erp_data_model.md` (edit) |
| Consumes | a. The synthetic data plan section 14, row d, and the design section 12, item b |
| Produces | a. The segment codes CONSUMER, BUSINESS and INSTITUTION that tasks 9, 10 and 16 write |
| | b. The RAW_MATERIALS product department, the department's four categories and the three rejection reason codes that tasks 5 and 12 write |

#### 3.1 Edit the column descriptions

a. Section 9.1, the `segment` row: replace the description with "Kind of customer: CONSUMER (an individual), BUSINESS (a gym, a corporate wellness program or a sports retailer) or INSTITUTION (a school, a college or a youth sports club). Consumers pay at order; businesses and institutions pay within 30 days." and the example with `BUSINESS`.

b. Section 11.4, the `due_date` row: replace "for CORPORATE and HOME_OFFICE customers" with "for BUSINESS and INSTITUTION customers".

c. Section 16, row d of the open points stays; add a sentence under the table: "Rows e and f were accepted on 2026-12-18: raw materials sit under the RAW_MATERIALS product department with the categories METALS, POLYMERS, COMPONENTS and PACKAGING, and receipt rejections use DAMAGED, WRONG_SPEC and LATE_SHIPMENT."

d. Section 5.3 and section 5.4 examples stay; add RAW_MATERIALS to the description of the `product_department_name` column as an example value.

e. Section 5.7: add the three rejection codes to the description of the `reason_code` column as examples.

#### 3.2 Verification

a. `grep -c "CORPORATE\|HOME_OFFICE" docs/data-model/erp_data_model.md` prints `0`.

b. `grep -c "INSTITUTION" docs/data-model/erp_data_model.md` prints `2` or more.

### 4. Task — Write the settings models, the named random streams and the settings files

**Purpose:** load every business number from reviewed files into validated objects, and give each module a reproducible random stream.

| | |
|---|---|
| Owner | Supply chain lead |
| Files | a. `src/dfgen/rng.py` (new) |
| | b. `src/dfgen/config.py` (new) |
| | c. `config/dfgen.yaml` (new) |
| | d. `config/events.yaml` (new) |
| | e. `config/dirty_data.yaml` (new) |
| | f. `tests/test_rng.py` (new) |
| | g. `tests/test_config.py` (new) |
| Consumes | a. The `dfgen` package and `uv` environment, created in Phase 0 task 2 |
| Produces | a. `Streams(seed).get(name) -> numpy.random.Generator` |
| | b. `load_settings(config_dir: Path, profile: str, seed) -> Settings`, where `seed` is an integer or `None` for the settings-file seed,, and the `Settings`, `Profile`, `DemandSettings`, `FulfilmentSettings`, `ProcurementSettings`, `Events` and `DirtyData` models |

#### 4.1 Write the failing tests

`tests/test_rng.py`:

```python
from dfgen.rng import Streams


def test_same_seed_and_name_give_same_numbers():
    a = Streams(7).get("demand.orders").integers(0, 1_000_000, 5)
    b = Streams(7).get("demand.orders").integers(0, 1_000_000, 5)
    assert a.tolist() == b.tolist()


def test_different_names_give_different_numbers():
    a = Streams(7).get("demand.orders").integers(0, 1_000_000, 5)
    b = Streams(7).get("sim.engine").integers(0, 1_000_000, 5)
    assert a.tolist() != b.tolist()
```

`tests/test_config.py`:

```python
from datetime import date
from pathlib import Path

import pytest

from dfgen.config import load_settings

CONFIG = Path(__file__).parents[1] / "config"


def test_small_profile_loads_with_seed_override():
    settings = load_settings(CONFIG, "small", seed=5)
    assert settings.seed == 5
    assert settings.profile.start_date == date(2014, 1, 1)
    assert settings.profile.end_date == date(2015, 12, 31)


def test_segment_shares_sum_to_one():
    settings = load_settings(CONFIG, "full", seed=None)
    assert sum(s.share for s in settings.demand.segments.values()) == pytest.approx(1.0)


def test_unknown_profile_is_rejected():
    with pytest.raises(KeyError):
        load_settings(CONFIG, "huge", seed=None)


def test_pandemic_lockdown_closes_the_plant():
    events = load_settings(CONFIG, "full", seed=None).events
    assert events.pandemic.plant_closed == (date(2020, 3, 23), date(2020, 5, 3))
```

#### 4.2 Write `src/dfgen/rng.py`

```python
"""Named random streams: one seed, one independent generator per module name."""

import zlib

import numpy as np


class Streams:
    def __init__(self, seed: int) -> None:
        self.seed = seed

    def get(self, name: str) -> np.random.Generator:
        """Return a new generator for the name; call once per stage and reuse the generator."""
        key = (zlib.crc32(name.encode("utf-8")),)
        return np.random.default_rng(np.random.SeedSequence(self.seed, spawn_key=key))
```

#### 4.3 Write `config/dfgen.yaml`

```yaml
# Run settings for dfgen. Every number is from docs/data/synthetic_data_plan.md unless marked "builder call".
seed: 20140101

profiles:
  full:
    start_date: 2014-01-01
    end_date: 2025-12-31
    base_lines_per_month: 5000
  small:
    start_date: 2014-01-01
    end_date: 2015-12-31
    base_lines_per_month: 500

demand:
  annual_growth: 0.04
  noise: 0.08
  item_price_exponent: -0.25       # builder call: item weight inside a category is price to this power
  bulky_price_threshold: 500.0     # builder call: lines of items above this price get a quarter of the units
  canceled_share: 0.02
  fraud_share: 0.01                # share of all orders; drawn from consumer orders only
  consumer_discount_line_share: 0.40
  consumer_discount_rate: [0.05, 0.20]
  volume_discount_rate: [0.05, 0.15]
  ship_mode_shares: {STANDARD_CLASS: 0.60, SECOND_CLASS: 0.19, FIRST_CLASS: 0.15, SAME_DAY: 0.06}
  promised_days: {STANDARD_CLASS: 4, SECOND_CLASS: 2, FIRST_CLASS: 1, SAME_DAY: 0}
  segments:
    CONSUMER:
      share: 0.60
      lines_per_order: [1, 3]
      units_per_line: [1, 2]
      repeat_probability: 0.68     # builder call, tuned to about 80,000 customers in the full profile
      payment_days: 0
      payment_type_shares: {DEBIT: 0.45, PAYMENT: 0.30, TRANSFER: 0.15, CASH: 0.10}
    BUSINESS:
      share: 0.25
      lines_per_order: [2, 6]
      units_per_line: [2, 20]
      repeat_probability: 0.85
      payment_days: 30
      payment_type_shares: {TRANSFER: 1.0}
    INSTITUTION:
      share: 0.15
      lines_per_order: [2, 8]
      units_per_line: [5, 40]
      repeat_probability: 0.85
      payment_days: 30
      payment_type_shares: {TRANSFER: 1.0}

fulfilment:
  backorder_cancel_days: 21
  clearance_days_of_supply: 120
  clearance_rate: [0.25, 0.40]
  rop_history_days: 90
  safety_stock_days: 14
  reorder_quantity_days: 90        # builder call: about four stock turns a year, keeps late_share inside 5 to 12 percent
  opening_stock_days: 45
  transfer_weekday: 0              # Monday
  expedite_cost_rate: [0.08, 0.15]
  expedite_lead_time_factor: 0.75  # builder call
  handling_days: {STANDARD_CLASS: 1, SECOND_CLASS: 1, FIRST_CLASS: 0, SAME_DAY: 0}
  # transit days per distance band: under 500, 500 to 1000, 1000 to 1500, 1500 miles and over
  transit_days:
    STANDARD_CLASS: [2, 3, 3, 3]
    SECOND_CLASS: [1, 1, 1, 1]
    FIRST_CLASS: [1, 1, 1, 1]
    SAME_DAY: [0, 0, 0, 0]
  distance_bands_miles: [0, 500, 1000, 1500]
  normal_late_share: 0.08
  late_extra_days: [1, 3]
  freight_weight_unit_kg: 10.0
  plant_transfer_days: {DC_WEST: 4, DC_CENTRAL: 3, DC_EAST: 1, DC_SOUTHEAST: 2}

procurement:
  split_delivery_share: 0.15
  split_first_share: [0.5, 0.9]
  split_gap_days: [5, 25]
  remainder_cancel_late_days: 30
  rejection_line_share: 0.15
  rejection_rate: [0.05, 0.15]
  late_delay_days: [1, 20]
  stand_in_supplier_code: SUP-CM01
  stand_in_cost_share: 0.48
```

#### 4.4 Write `config/events.yaml`

```yaml
# The four events of synthetic_data_plan.md section 6.6. Set enabled to false to remove an event.
# Consumer groups: STRENGTH, CARDIO, ACCESSORIES, TEAM_SPORTS, SHOES_ACTIVEWEAR, CLEATS_JERSEYS.
# A multiplier is a number, or [start, end] for a straight-line change across the phase.
pandemic:
  enabled: true
  asian_shutdown: [2020-01-27, 2020-03-15]
  asian_shutdown_delay_days: [45, 60]
  plant_closed: [2020-03-23, 2020-05-03]
  cancel_open_po_on: 2020-03-16
  cancel_po_groups: [TEAM_SPORTS, CLEATS_JERSEYS]
  phases:
    - {name: lockdown, start: 2020-03-16, end: 2020-05-03, business: 0.1, institution: 0.1,
       consumer: {STRENGTH: 4.0, CARDIO: 3.0, ACCESSORIES: 3.0, TEAM_SPORTS: 0.2, SHOES_ACTIVEWEAR: 0.5, CLEATS_JERSEYS: 0.2},
       plant_capacity: 0.0, dc_extra_handling_days: 2, carrier_extra_days: 1, asian_extra_lead_days: 30}
    - {name: reopening_may, start: 2020-05-04, end: 2020-05-31, business: 0.4, institution: 0.2,
       consumer: {STRENGTH: 3.5, CARDIO: 2.5, ACCESSORIES: 1.5, TEAM_SPORTS: 0.5, SHOES_ACTIVEWEAR: 1.1, CLEATS_JERSEYS: 0.4},
       plant_capacity: 0.5, dc_extra_handling_days: 0, carrier_extra_days: 0, asian_extra_lead_days: 30}
    - {name: reopening_summer, start: 2020-06-01, end: 2020-08-31, business: 0.4, institution: 0.2,
       consumer: {STRENGTH: 3.5, CARDIO: 2.5, ACCESSORIES: 1.5, TEAM_SPORTS: 0.5, SHOES_ACTIVEWEAR: 1.1, CLEATS_JERSEYS: 0.4},
       plant_capacity: 0.75, dc_extra_handling_days: 0, carrier_extra_days: 0, asian_extra_lead_days: 30}
    - {name: second_half_2020, start: 2020-09-01, end: 2020-12-31, business: 0.6, institution: 0.4,
       consumer: {STRENGTH: 3.0, CARDIO: 2.5, ACCESSORIES: 1.5, TEAM_SPORTS: 0.6, SHOES_ACTIVEWEAR: 1.0, CLEATS_JERSEYS: 1.0},
       plant_capacity: 1.0, dc_extra_handling_days: 0, carrier_extra_days: 0, asian_extra_lead_days: 0}
    - {name: recovery_first_half, start: 2021-01-01, end: 2021-06-30, business: [0.8, 1.0], institution: [0.7, 1.0],
       consumer: {STRENGTH: 1.5, CARDIO: 1.4, ACCESSORIES: 1.2, TEAM_SPORTS: [0.9, 1.0], SHOES_ACTIVEWEAR: 1.0, CLEATS_JERSEYS: [0.9, 1.0]},
       plant_capacity: 1.0, dc_extra_handling_days: 0, carrier_extra_days: 0, asian_extra_lead_days: 0}
    - {name: recovery_second_half, start: 2021-07-01, end: 2021-12-31, business: 1.0, institution: 1.0,
       consumer: {STRENGTH: 1.5, CARDIO: 1.4, ACCESSORIES: 1.2, TEAM_SPORTS: 1.0, SHOES_ACTIVEWEAR: 1.0, CLEATS_JERSEYS: 1.0},
       plant_capacity: 1.0, dc_extra_handling_days: 0, carrier_extra_days: 0, asian_extra_lead_days: 0}
    - {name: fitness_slump, start: 2022-01-01, end: 2022-12-31, business: 1.0, institution: 1.0,
       consumer: {STRENGTH: 0.8, CARDIO: 0.8, ACCESSORIES: 1.0, TEAM_SPORTS: 1.0, SHOES_ACTIVEWEAR: 1.0, CLEATS_JERSEYS: 1.0},
       plant_capacity: 1.0, dc_extra_handling_days: 0, carrier_extra_days: 0, asian_extra_lead_days: 0}

supply_disruption:
  enabled: true
  start: 2021-03-01
  end: 2022-09-30
  asian_lead_time_factor: 2.0
  asian_on_time_rate: 0.55
  us_lead_time_factor: 1.3

inflation:
  enabled: true
  start: 2021-01-01
  end: 2023-12-31

tariffs:
  enabled: true
```

#### 4.5 Write `config/dirty_data.yaml`

```yaml
# Data-quality issues planted in the source extracts (synthetic_data_plan.md section 10).
# rate is a share of rows; enabled false switches the issue off. Slice A plants the issues marked A.
DQ01: {enabled: true, rate: 0.005}   # A: duplicate rows
DQ02: {enabled: true, rate: 0.01}    # A: missing required values
DQ03: {enabled: true, rate: 0.03}    # A: mixed date formats
DQ04: {enabled: true, rate: 0.04}    # A: state names instead of codes
DQ05: {enabled: true, rate: 0.05}    # A: extra spaces and inconsistent capitals
DQ06: {enabled: true, rate: 1.0}     # A: ZIP codes missing leading zeros
DQ07: {enabled: true, rate: 1.0}     # C: amounts stored as formatted text
DQ08: {enabled: true, rate: 0.001}   # A: price typos
DQ09: {enabled: true, rate: 0.001}   # A: negative quantities
DQ10: {enabled: true, rate: 0.002}   # A: foreign keys that point to nothing
DQ11: {enabled: true, rate: 0.005}   # C: stored totals that disagree with the lines
DQ12: {enabled: true, rate: 0.03}    # A: synonyms for the same code
DQ13: {enabled: true, rate: 0.002}   # A: impossible dates
DQ14: {enabled: true, rate: 0.01}    # A: late-arriving rows
DQ15: {enabled: true, rate: 0.01}    # B: units of measure mixed
DQ16: {enabled: true, rate: 0.005}   # A: near-duplicate customers
DQ17: {enabled: true, rate: 0.10}    # A: item names that differ between systems
```

#### 4.6 Write `src/dfgen/config.py`

```python
"""Settings models and loaders for config/dfgen.yaml, events.yaml and dirty_data.yaml."""

from datetime import date
from pathlib import Path

import yaml
from pydantic import BaseModel, model_validator

Multiplier = float | tuple[float, float]


class Profile(BaseModel):
    start_date: date
    end_date: date
    base_lines_per_month: int


class Segment(BaseModel):
    share: float
    lines_per_order: tuple[int, int]
    units_per_line: tuple[int, int]
    repeat_probability: float
    payment_days: int
    payment_type_shares: dict[str, float]


class DemandSettings(BaseModel):
    annual_growth: float
    noise: float
    item_price_exponent: float
    bulky_price_threshold: float
    canceled_share: float
    fraud_share: float
    consumer_discount_line_share: float
    consumer_discount_rate: tuple[float, float]
    volume_discount_rate: tuple[float, float]
    ship_mode_shares: dict[str, float]
    promised_days: dict[str, int]
    segments: dict[str, Segment]

    @model_validator(mode="after")
    def shares_sum_to_one(self) -> "DemandSettings":
        for name, shares in [
            ("segments", [s.share for s in self.segments.values()]),
            ("ship_mode_shares", list(self.ship_mode_shares.values())),
        ]:
            if abs(sum(shares) - 1.0) > 1e-9:
                raise ValueError(f"{name} must sum to 1")
        return self


class FulfilmentSettings(BaseModel):
    backorder_cancel_days: int
    clearance_days_of_supply: int
    clearance_rate: tuple[float, float]
    rop_history_days: int
    safety_stock_days: int
    reorder_quantity_days: int
    opening_stock_days: int
    transfer_weekday: int
    expedite_cost_rate: tuple[float, float]
    expedite_lead_time_factor: float
    handling_days: dict[str, int]
    transit_days: dict[str, list[int]]
    distance_bands_miles: list[float]
    normal_late_share: float
    late_extra_days: tuple[int, int]
    freight_weight_unit_kg: float
    plant_transfer_days: dict[str, int]


class ProcurementSettings(BaseModel):
    split_delivery_share: float
    split_first_share: tuple[float, float]
    split_gap_days: tuple[int, int]
    remainder_cancel_late_days: int
    rejection_line_share: float
    rejection_rate: tuple[float, float]
    late_delay_days: tuple[int, int]
    stand_in_supplier_code: str
    stand_in_cost_share: float


class PandemicPhase(BaseModel):
    name: str
    start: date
    end: date
    business: Multiplier
    institution: Multiplier
    consumer: dict[str, Multiplier]
    plant_capacity: float
    dc_extra_handling_days: int
    carrier_extra_days: int
    asian_extra_lead_days: int


class Pandemic(BaseModel):
    enabled: bool
    asian_shutdown: tuple[date, date]
    asian_shutdown_delay_days: tuple[int, int]
    plant_closed: tuple[date, date]
    cancel_open_po_on: date
    cancel_po_groups: list[str]
    phases: list[PandemicPhase]


class SupplyDisruption(BaseModel):
    enabled: bool
    start: date
    end: date
    asian_lead_time_factor: float
    asian_on_time_rate: float
    us_lead_time_factor: float


class Inflation(BaseModel):
    enabled: bool
    start: date
    end: date


class Tariffs(BaseModel):
    enabled: bool


class Events(BaseModel):
    pandemic: Pandemic
    supply_disruption: SupplyDisruption
    inflation: Inflation
    tariffs: Tariffs


class DirtyIssue(BaseModel):
    enabled: bool
    rate: float


class Settings(BaseModel):
    seed: int
    profile_name: str
    profile: Profile
    demand: DemandSettings
    fulfilment: FulfilmentSettings
    procurement: ProcurementSettings
    events: Events
    dirty: dict[str, DirtyIssue]


def _read(path: Path) -> dict:
    return yaml.safe_load(path.read_text(encoding="utf-8"))


def load_settings(config_dir: Path, profile: str, seed: int | None) -> Settings:
    """Load and validate the three settings files; raises KeyError for an unknown profile."""
    main = _read(config_dir / "dfgen.yaml")
    return Settings(
        seed=main["seed"] if seed is None else seed,
        profile_name=profile,
        profile=main["profiles"][profile],
        demand=main["demand"],
        fulfilment=main["fulfilment"],
        procurement=main["procurement"],
        events=_read(config_dir / "events.yaml"),
        dirty=_read(config_dir / "dirty_data.yaml"),
    )
```

#### 4.7 Verification

a. `uv run pytest tests/test_rng.py tests/test_config.py` reports `6 passed`.

b. `uv run ruff check src tests` prints `All checks passed!`.

### 5. Task — Write the reference content files and the content loader

**Purpose:** record the catalogue, suppliers, geography, seasonality and tariffs as reviewed, provisional data files, and load the files into tables with checked rules.

| | |
|---|---|
| Owner | Supply chain lead (review: procurement lead for items e, f, g and m; finance lead for item n) |
| Files | a. `config/categories.csv` (new) |
| | b. `config/catalogue.csv` (new) |
| | c. `config/raw_materials.csv` (new) |
| | d. `config/bom.csv` (new) |
| | e. `config/suppliers.csv` (new) |
| | f. `config/supplier_items.csv` (new) |
| | g. `config/tariffs.csv` (new) |
| | h. `config/state.csv` (new) |
| | i. `config/us_city.csv` (new) |
| | j. `config/dc_location.csv` (new) |
| | k. `config/seasonality.csv` (new) |
| | l. `config/regional_preference.csv` and `config/segment_category_mix.csv` (new) |
| | m. `config/departments.csv` and `config/reason_codes.csv` (new) |
| | n. `config/price_indexes.csv` (new) |
| | o. `src/dfgen/content.py` (new) |
| | p. `tests/test_content.py` (new) |
| | q. `tests/conftest.py` (new) |
| Consumes | a. The synthetic data plan sections 4.2, 5, 6.3 to 6.5, 6.7, 6.10 and 7.3 |
| | b. The codes agreed in task 3 |
| Produces | a. `load_content(config_dir: Path) -> Content`, a frozen dataclass with one `pandas.DataFrame` attribute per file, named after the file without the extension |
| | b. The shared session fixtures in `tests/conftest.py`: `small_settings`, `content`, `price_book`, `master`, `demand`, `demand_again`, `result` and `result_again` |

#### 5.1 Write the files

Every file is UTF-8 CSV with a header row. The first line of every file after the header is a data row; the provisional status is recorded in the `status` column of `config/price_indexes.csv` and in the task 5 review, not inside the data files.

| # | File | Columns | Rows and content rules |
|---|---|---|---|
| a | `categories.csv` | `category_name`, `product_department_name`, `event_group` | The 12 categories of the synthetic data plan section 5.1 plus METALS, POLYMERS, COMPONENTS and PACKAGING under RAW_MATERIALS. `event_group` is one of the consumer groups in `config/events.yaml`, or RAW for raw materials. The 2019 price ranges sit in `catalogue.csv`, because one category mixes products priced per pound (plates) with products priced each (barbells) |
| b | `catalogue.csv` | `item_code`, `item_name`, `category_name`, `make_buy_flag`, `weight_kg`, `tariff_group`, `list_price_2019`, `cost_share_2019`, `price_unit`, `price_min_2019`, `price_max_2019` | 92 rows, `item_code` `FG-0001` upward. Product counts per category and 2019 price ranges from the synthetic data plan section 5.1. `list_price_2019` is the price of one unit. `price_unit` is `LB` for dumbbells, kettlebells and plates, whose section 5.1 range is per pound of weight, and `EA` otherwise; `price_min_2019` and `price_max_2019` hold the section 5.1 range that applies to the product. `tariff_group` is `301_LIST3`, `301_LIST4A` or `NONE`, decided per product tariff heading. `cost_share_2019` is the landed cost as a share of the list price: 0.45 to 0.60 for imported products, 0.55 to 0.65 for US products, and the stand-in share for made products |
| c | `raw_materials.csv` | `item_code`, `item_name`, `category_name`, `unit_of_measure`, `price_2019`, `tariff_group` | The 12 raw materials of the synthetic data plan section 5.2, `item_code` `RM-0001` upward, with the 2019 price at the middle of the stated range |
| d | `bom.csv` | `finished_item_code`, `component_item_code`, `quantity_per_unit` | Three to six raw materials per made product; the four examples of the synthetic data plan section 5.2 appear exactly. Used in slice B; written now so made-product weights and costs agree |
| e | `suppliers.csv` | `supplier_code`, `supplier_name`, `classification`, `country_code`, `payment_terms_days`, `lead_time_min`, `lead_time_max`, `on_time_rate`, `active_from`, `active_to`, `price_index_code` | About 36 fictional suppliers matching the synthetic data plan section 7.3, item a, plus `SUP-CM01`, the stand-in contract manufacturer (US, 21 to 35 days). Names are invented and checked by search against real company names before review. `active_to` is empty for suppliers active at the end |
| f | `supplier_items.csv` | `supplier_code`, `item_code`, `preferred_from`, `preferred_to`, `price_offset` | Every bought product has at least one row; cardio and team-sports products have two suppliers. The China to Vietnam and Indonesia shift (synthetic data plan section 6.10, item b) is written as staggered `preferred_to` dates on Chinese rows and matching `preferred_from` dates on new rows, so the Chinese share of Asian product purchases falls from about 75 percent in 2018 to about 40 percent in 2025. `price_offset` is between -0.03 and 0.03. Every made product has a `SUP-CM01` row |
| g | `tariffs.csv` | `country_code`, `tariff_group`, `start_date`, `end_date`, `rate`, `source` | Dated rate steps for Section 301 lists 3 and 4A on CN goods from 2018 and 2019, and the 2025 duties per country as a few dated steps, each row naming the Federal Register or USTR notice in `source` |
| h | `state.csv` | `state_code`, `state_name`, `region`, `population_2020`, `latitude`, `longitude` | 50 states plus DC; regions NORTHEAST, MIDWEST, SOUTH, WEST from the census regions; population from the 2020 census; the coordinates of the population center |
| i | `us_city.csv` | `state_code`, `city`, `postal_code`, `population` | Three to six of the largest cities of every state, one five-digit ZIP code each, kept as text so leading zeros survive |
| j | `dc_location.csv` | `location_code`, `location_name`, `location_type`, `state_code`, `latitude`, `longitude` | PLANT in Ohio and the four DCs of the synthetic data plan section 4.2 |
| k | `seasonality.csv` | `category_name`, `m01` to `m12` | One row per sellable category; values inside the ranges of the synthetic data plan section 6.3; the twelve values of a row average 1.0 |
| l | `regional_preference.csv` | `category_name`, `NORTHEAST`, `MIDWEST`, `SOUTH`, `WEST` | Football 1.3 in SOUTH, Basketball 1.2 in MIDWEST, Baseball and Softball 1.2 in SOUTH and WEST, 1.0 everywhere else |
| m | `segment_category_mix.csv` | `category_name`, `CONSUMER`, `BUSINESS`, `INSTITUTION` | Share of each segment's order lines by category; each segment column sums to 1. Institutions buy mostly team sports and jerseys; businesses mostly strength and cardio (synthetic data plan section 6.4, item b) |
| n | `departments.csv` | `department_name` | The six departments of the synthetic data plan section 4.1, item e |
| o | `reason_codes.csv` | `reason_code`, `description`, `reason_category` | MATERIAL_SHORTAGE and EQUIPMENT_ISSUE (PRODUCTION_DELAY); DAMAGED, WRONG_SPEC and LATE_SHIPMENT (RECEIPT_REJECTION) |
| p | `price_indexes.csv` | `index_code`, `series_id`, `publisher`, `url`, `status` | One row per index of the synthetic data plan section 6.7, `index_code` from the list in section 5.2 below. `status` is `verified` once the series identifier is confirmed on FRED, otherwise `provisional` |

#### 5.2 Use the listed index codes

| # | `index_code` | Index (synthetic data plan section 6.7) | Used by |
|---|---|---|---|
| a | `CPI_SPORTS` | CPI-U, sporting goods | List prices of fitness and team-sports products |
| b | `CPI_FOOTWEAR` | CPI-U, footwear | List prices of footwear |
| c | `CPI_APPAREL` | CPI-U, apparel | List prices of activewear and jerseys |
| d | `PPI_SPORTS` | PPI, sporting and athletic goods manufacturing, `PCU339920339920` | US product suppliers |
| e | `IMP_CHINA` | Import price index, imports from China | Asian product suppliers |
| f | `PPI_STEEL` | PPI, steel mill products | Steel raw materials |
| g | `PPI_FOUNDRY` | PPI, iron foundries | Cast iron castings |
| h | `RUBBER` | Global price of natural rubber | Natural rubber compound |
| i | `PPI_PLASTICS` | PPI, plastics materials and resins | Urethane, foam, vinyl, powder coat |
| j | `PPI_FASTENERS` | PPI, bolts, nuts, screws, rivets and washers | Bearings and hardware kits |
| k | `PPI_BOXES` | PPI, corrugated and solid fiber boxes | Packaging boxes |
| l | `PPI_OCEAN` | PPI, deep sea freight transportation | Ocean freight inside import prices |
| m | `PPI_TRUCK` | PPI, long distance truckload, `PCU484121484121` | Outbound freight rates |
| n | `WAGE_MFG` | Average hourly earnings, manufacturing | Salaries and conversion cost |
| o | `CPI_ALL` | CPI-U, all items | Other operating expenses |

The `price_index_code` column of `suppliers.csv` holds `PPI_SPORTS` for US product suppliers, `IMP_CHINA` for Asian product suppliers and the raw-material index for raw-material suppliers.

#### 5.3 Write the failing tests

`tests/test_content.py`:

```python
def test_catalogue_has_92_products_in_12_categories(content):
    assert len(content.catalogue) == 92
    assert content.catalogue["category_name"].nunique() == 12


def test_every_category_of_the_catalogue_is_known(content):
    assert set(content.catalogue["category_name"]) <= set(content.categories["category_name"])


def test_states_cover_50_states_and_dc(content):
    assert len(content.state) == 51
    assert set(content.us_city["state_code"]) == set(content.state["state_code"])


def test_zip_codes_keep_leading_zeros(content):
    assert content.us_city["postal_code"].str.len().eq(5).all()


def test_seasonality_rows_average_one(content):
    months = [f"m{m:02d}" for m in range(1, 13)]
    assert content.seasonality[months].mean(axis=1).round(2).eq(1.0).all()


def test_segment_mix_columns_sum_to_one(content):
    sums = content.segment_category_mix[["CONSUMER", "BUSINESS", "INSTITUTION"]].sum()
    assert sums.round(6).eq(1.0).all()


def test_every_bought_product_has_a_preferred_supplier_on_every_day(content):
    bought = content.catalogue.loc[content.catalogue["make_buy_flag"].eq("BUY"), "item_code"]
    rows = content.supplier_items
    for day in ["2014-01-01", "2019-06-30", "2025-12-31"]:
        open_rows = rows[(rows["preferred_from"] <= day) & (rows["preferred_to"].fillna("9999") >= day)]
        assert set(bought) <= set(open_rows["item_code"]), day


def test_every_made_product_has_three_to_six_components(content):
    made = content.catalogue.loc[content.catalogue["make_buy_flag"].eq("MAKE"), "item_code"]
    counts = content.bom.groupby("finished_item_code").size().reindex(made).fillna(0)
    assert counts.between(3, 6).all()
```

`tests/conftest.py` holds the fixtures every later task uses. Each fixture imports the module under test inside the function, so the file collects before the later modules exist:

```python
"""Shared fixtures: the small profile with fixture price indexes, built once per session."""

from pathlib import Path

import pytest

ROOT = Path(__file__).parents[1]
CONFIG = ROOT / "config"
FIXTURE_INDEXES = Path(__file__).parent / "fixtures" / "price_indexes"


@pytest.fixture(scope="session")
def small_settings():
    from dfgen.config import load_settings

    return load_settings(CONFIG, "small", seed=1)


@pytest.fixture(scope="session")
def content():
    from dfgen.content import load_content

    return load_content(CONFIG)


@pytest.fixture(scope="session")
def price_book(small_settings, content):
    from dfgen.prices import build_price_book, load_indexes

    codes = content.price_indexes["index_code"].tolist()
    return build_price_book(small_settings, content, load_indexes(FIXTURE_INDEXES, codes))


@pytest.fixture(scope="session")
def master(small_settings, content, price_book):
    from dfgen.master import build_master

    return build_master(small_settings, content, price_book)


def _demand(settings, content, master, prices):
    from dfgen.demand import generate_demand
    from dfgen.rng import Streams

    return generate_demand(settings, content, master, prices, Streams(settings.seed))


@pytest.fixture(scope="session")
def demand(small_settings, content, master, price_book):
    return _demand(small_settings, content, master, price_book)


@pytest.fixture(scope="session")
def demand_again(small_settings, content, master, price_book):
    return _demand(small_settings, content, master, price_book)


def _simulate(settings, master, prices, demand):
    from dfgen.rng import Streams
    from dfgen.sim.engine import simulate

    return simulate(settings, master, prices, demand, Streams(settings.seed))


@pytest.fixture(scope="session")
def result(small_settings, master, price_book, demand):
    return _simulate(small_settings, master, price_book, demand)


@pytest.fixture(scope="session")
def result_again(small_settings, master, price_book, demand):
    return _simulate(small_settings, master, price_book, demand)
```

#### 5.4 Write `src/dfgen/content.py`

`load_content(config_dir: Path) -> Content` reads each file of the table in section 5.1 with `pandas.read_csv(path, dtype=str, keep_default_na=False)`, converts the numeric columns named in the table to float, turns empty strings in date columns into missing values, and returns the frozen dataclass `Content` with one attribute per file: `categories`, `catalogue`, `raw_materials`, `bom`, `suppliers`, `supplier_items`, `tariffs`, `state`, `us_city`, `dc_location`, `seasonality`, `regional_preference`, `segment_category_mix`, `departments`, `reason_codes`, `price_indexes`. Dates stay as ISO text so that string comparison orders the dates.

#### 5.5 Verification

a. `uv run pytest tests/test_content.py` reports `8 passed`.

b. `uv run python -c "from pathlib import Path; from dfgen.content import load_content; c = load_content(Path('config')); print(c.catalogue.groupby('category_name').size().to_string())"` prints the twelve categories with the counts of the synthetic data plan section 5.1.

### 6. Task — Add `dfgen prices fetch` and the price index files

**Purpose:** download the published monthly index values once into committed files, and give tests small fixture files.

| | |
|---|---|
| Owner | Supply chain lead (review: finance lead) |
| Files | a. `src/dfgen/download.py` (edit: add `fetch_fred_series` and `fetch_price_indexes`) |
| | b. `src/dfgen/cli.py` (edit: add the `prices` command group with the `fetch` command) |
| | c. `tests/test_prices_fetch.py` (new) |
| | d. `tests/fixtures/price_indexes/<index_code>.csv` (new, 15 files) |
| | e. `config/price_indexes/<index_code>.csv` (generated by the command, committed) |
| Consumes | a. `config/price_indexes.csv`, written in task 5 |
| | b. The `app` typer object, created in Phase 0 task 2 |
| Produces | a. One file per index with the columns `month` (`YYYY-MM`) and `value`, from 2013-01 to 2025-12 |

#### 6.1 Write the failing test

`tests/test_prices_fetch.py`:

```python
import pandas as pd

from dfgen import download

CSV = "observation_date,PCU339920339920\n2013-01-01,100.0\n2013-02-01,101.5\n2026-01-01,130.0\n"


def test_fetch_writes_monthly_values_inside_the_window(tmp_path):
    index_map = pd.DataFrame(
        {"index_code": ["PPI_SPORTS"], "series_id": ["PCU339920339920"]}
    )
    download.fetch_price_indexes(index_map, tmp_path, get=lambda url: CSV)
    written = pd.read_csv(tmp_path / "PPI_SPORTS.csv", dtype=str)
    assert written.to_dict("records") == [
        {"month": "2013-01", "value": "100.0"},
        {"month": "2013-02", "value": "101.5"},
    ]
```

#### 6.2 Write the fetch functions

Add to `src/dfgen/download.py`:

a. `FRED_CSV_URL = "https://fred.stlouisfed.org/graph/fredgraph.csv?id={series_id}"`.

b. `http_get(url: str) -> str`, using `urllib.request.urlopen` with a 60-second timeout and the header `User-Agent: dfgen`, returning the body decoded as UTF-8.

c. `fetch_price_indexes(index_map: pandas.DataFrame, out_dir: Path, get: Callable[[str], str] = http_get) -> list[Path]`: for every row, downloads the FRED CSV, keeps observations from `2013-01-01` to `2025-12-01`, writes `out_dir/<index_code>.csv` with the columns `month` (`YYYY-MM`) and `value` (as published), and returns the written paths. A series with a gap inside the window raises `ValueError` naming the `index_code`.

#### 6.3 Add the command

Add a `prices` typer group to `src/dfgen/cli.py` with the command `fetch(config_dir: Path = Path("config"))`, which reads `config/price_indexes.csv` with `pandas.read_csv(..., dtype=str)`, calls `fetch_price_indexes` with `config_dir / "price_indexes"`, and prints one line per written file.

#### 6.4 Write the fixture files

Write the 15 files under `tests/fixtures/price_indexes/`, one per `index_code`, with 156 rows from 2013-01 to 2025-12. Every fixture value is `100.0` except `PPI_STEEL`, which rises in steps of 1.0 a month from 100.0, so tests can check that a moving index moves a price.

#### 6.5 Run the fetch on a machine with access to FRED

```bash
uv run dfgen prices fetch
```

The run happens on the supply chain lead's machine. Each `provisional` row of `config/price_indexes.csv` whose series fails to download is corrected (series identifier looked up on the FRED site) and rerun, and the row's `status` becomes `verified`.

#### 6.6 Verification

a. `uv run pytest tests/test_prices_fetch.py` reports `1 passed`.

b. `ls config/price_indexes | wc -l` prints `15` after the fetch.

c. `uv run python -c "import pandas as pd; d = pd.read_csv('config/price_indexes/PPI_SPORTS.csv'); print(len(d), d.month.min(), d.month.max())"` prints `156 2013-01 2025-12`.

### 7. Task — Build the price book

**Purpose:** turn the 2019 anchors, the index files and the tariff table into monthly prices for every item and supplier item.

| | |
|---|---|
| Owner | Supply chain lead (review: finance lead and procurement lead) |
| Files | a. `src/dfgen/prices.py` (new) |
| | b. `tests/test_prices.py` (new) |
| Consumes | a. `Settings` from task 4 |
| | b. `Content` from task 5 |
| | c. The index files from task 6 |
| Produces | a. `load_indexes(index_dir: Path, codes: list[str]) -> dict[str, pandas.Series]`, each series indexed by `pandas.Period` months |
| | b. `build_price_book(settings: Settings, content: Content, indexes: dict[str, pandas.Series]) -> PriceBook` |
| | c. The frozen dataclass `PriceBook` with `months: pandas.PeriodIndex`, `list_price: pandas.DataFrame` (rows `item_code`, columns months), `supplier_price: pandas.DataFrame` (rows `(supplier_code, item_code)`, columns months), and the series `freight_factor`, `wage_factor` and `cpi_factor` indexed by month |

#### 7.1 Apply the price rules

a. **Index ratio.** For an index series `s`, `ratio(s) = s / s[2019 months].mean()`.

b. **Inflation off.** When `settings.events.inflation.enabled` is false, `flatten(s)` replaces the values from the event start to the event end with the value of the month before the start grown at the average monthly growth of 2014-01 to 2019-12, and scales every later value by the ratio of the new to the old value at the event end, so the series continues without a jump.

c. **List price.** For months January to June of year Y, the ratio is the mean ratio of July to December of year Y minus 1 of the category's selling index (`CPI_SPORTS`, `CPI_FOOTWEAR` or `CPI_APPAREL`, by product department); for July to December, the mean ratio of January to June of year Y. `list_price = retail(list_price_2019 * ratio)`, where `retail(p)` is `floor(p) + 0.99` for `p >= 10`, otherwise `p` rounded to 2 decimals.

d. **Duty.** `duty(country, tariff_group, month)` is the sum of the `rate` values of the `tariffs.csv` rows for the country whose `tariff_group` is the item's group or `ALL` and whose dates contain the first day of the month, otherwise 0. A product price changes quarterly through its index ratio, but the duty applies from the month the duty starts. When `settings.events.tariffs.enabled` is false, duty is always 0.

e. **Product supplier price.** Prices change quarterly, using the mean ratio of the previous quarter. For a US supplier: `cost * ratio(PPI_SPORTS) * (1 + offset)`. For a foreign supplier: `cost * (0.9 * ratio(IMP_CHINA) * (1 + duty) + 0.1 * ratio(PPI_OCEAN)) * (1 + offset)`, where 0.1 is the ocean freight share of the 2019 landed cost (builder call). `cost = list_price_2019 * cost_share_2019`.

f. **Raw-material price.** Prices change monthly: `price_2019 * ratio(index of the supplier, previous month) * (1 + duty)` for US suppliers, and the same with the 0.9 and 0.1 split of item e for foreign suppliers.

g. **Stand-in contract manufacturer.** The `SUP-CM01` price of a made product follows item e as a US supplier, with `cost = list_price_2019 * settings.procurement.stand_in_cost_share`.

h. **Factors.** `freight_factor = ratio(PPI_TRUCK)`, `wage_factor = ratio(WAGE_MFG)`, `cpi_factor = ratio(CPI_ALL)`, each by month.

i. Every price is rounded to 2 decimals for products and to 4 decimals for raw materials.

#### 7.2 Write the failing tests

`tests/test_prices.py` uses the `price_book` and `content` fixtures of `tests/conftest.py`; every fixture index is flat at 100.0 except `PPI_STEEL`:

```python
import pandas as pd


def test_flat_index_keeps_the_2019_list_price(price_book, content):
    item = content.catalogue.iloc[0]
    got = price_book.list_price.loc[item["item_code"], pd.Period("2019-07", "M")]
    assert abs(got - item["list_price_2019"]) < 1.0


def test_list_price_changes_only_in_january_and_july(price_book):
    row = price_book.list_price.iloc[0]
    changes = row[row.diff().fillna(0) != 0].index
    assert all(m.month in (1, 7) for m in changes)


def test_moving_steel_index_raises_steel_raw_material_price(price_book, content):
    rm = content.raw_materials
    steel = rm.loc[rm["item_name"].eq("Steel bar"), "item_code"].iloc[0]
    rows = price_book.supplier_price.xs(steel, level="item_code")
    assert rows.iloc[0][pd.Period("2025-12", "M")] > rows.iloc[0][pd.Period("2014-01", "M")]


def test_chinese_product_carries_duty_from_2019(price_book, content):
    cn = content.suppliers.loc[content.suppliers["country_code"].eq("CN"), "supplier_code"]
    prices = price_book.supplier_price
    rows = prices.loc[prices.index.get_level_values("supplier_code").isin(cn)]
    assert (rows[pd.Period("2019-10", "M")] > rows[pd.Period("2017-10", "M")]).any()
```

#### 7.3 Write `src/dfgen/prices.py`

Implement `load_indexes` and `build_price_book` with the signatures in the metadata table and the rules in section 7.1. Use one `pandas.PeriodIndex` from 2014-01 to 2025-12 for every price frame, whatever the profile, so later stages index prices by month without a profile check.

#### 7.4 Verification

a. `uv run pytest tests/test_prices.py` reports `4 passed`.

b. After task 6 step 6.5, `uv run python -c "from pathlib import Path; from dfgen.config import load_settings; from dfgen.content import load_content; from dfgen.prices import build_price_book, load_indexes; c = load_content(Path('config')); s = load_settings(Path('config'), 'full', None); b = build_price_book(s, c, load_indexes(Path('config/price_indexes'), c.price_indexes.index_code.tolist())); print(b.list_price.iloc[:3, ::24])"` prints three products with prices for every second January that rise over time.

### 8. Task — Define the table schemas and write the truth writer

**Purpose:** fix the columns, types, keys and source system of every slice A table in one place, and write each table to a deterministic CSV file.

| | |
|---|---|
| Owner | Supply chain lead |
| Files | a. `src/dfgen/schema.py` (new) |
| | b. `src/dfgen/output.py` (new) |
| | c. `tests/test_output.py` (new) |
| Consumes | a. The column lists of `docs/data-model/erp_data_model.md` sections 5 to 10, with the codes from task 3 |
| | b. `file_record(path)` from Phase 0 task 3 |
| Produces | a. `TABLES: dict[str, Table]` and `FOREIGN_KEYS: list[ForeignKey]` in `src/dfgen/schema.py` |
| | b. `write_table(df: pandas.DataFrame, name: str, out_dir: Path) -> Path` and `write_manifest(out_dir: Path, info: dict, files: list[Path]) -> dict` in `src/dfgen/output.py` |

#### 8.1 Write `src/dfgen/schema.py`

```python
"""Columns, types, keys and owning source system of every truth table (erp_data_model.md)."""

from dataclasses import dataclass

STANDARD = [
    ("source_system", "text"),
    ("source_record_id", "text"),
    ("created_at", "datetime"),
    ("modified_at", "datetime"),
]


@dataclass(frozen=True)
class Table:
    system: str
    columns: list[tuple[str, str]]

    @property
    def names(self) -> list[str]:
        return [c for c, _ in self.columns] + [c for c, _ in STANDARD]


@dataclass(frozen=True)
class ForeignKey:
    table: str
    column: str
    ref_table: str
    ref_column: str


# Kinds: int, dec2 (money), dec3 (quantity), dec4 (unit cost), date, datetime, text, flag.
TABLES: dict[str, Table] = {
    "ref.state": Table("REF", [("state_code", "text"), ("state_name", "text"), ("region", "text")]),
    "ref.location": Table("REF", [
        ("location_id", "int"), ("location_code", "text"), ("location_name", "text"),
        ("location_type", "text"), ("state_code", "text")]),
    "ref.product_department": Table("PWS", [
        ("product_department_id", "int"), ("product_department_name", "text")]),
    "ref.item_category": Table("PWS", [
        ("category_id", "int"), ("category_name", "text"), ("product_department_id", "int")]),
    "ref.item": Table("PWS", [
        ("item_id", "int"), ("item_code", "text"), ("item_name", "text"), ("category_id", "int"),
        ("item_type", "text"), ("make_buy_flag", "text"), ("unit_of_measure", "text"),
        ("list_price", "dec2"), ("is_active", "flag")]),
    "ref.department": Table("REF", [("department_id", "int"), ("department_name", "text")]),
    "ref.reason_code": Table("REF", [
        ("reason_code", "text"), ("description", "text"), ("reason_category", "text")]),
    "ref.service_area": Table("REF", [
        ("state_code", "text"), ("location_id", "int"), ("distance_miles", "dec2")]),
    "ref.freight_rate": Table("REF", [
        ("freight_rate_id", "int"), ("ship_mode", "text"), ("min_distance_miles", "dec2"),
        ("max_distance_miles", "dec2"), ("cost_per_unit", "dec2")]),
    "proc.supplier": Table("PWS", [
        ("supplier_id", "int"), ("supplier_code", "text"), ("supplier_name", "text"),
        ("classification", "text"), ("country_code", "text"), ("payment_terms_days", "int"),
        ("status", "text")]),
    "proc.supplier_item": Table("PWS", [
        ("supplier_id", "int"), ("item_id", "int"), ("unit_price", "dec4"),
        ("lead_time_days", "int"), ("is_preferred", "flag")]),
    "proc.purchase_order": Table("PWS", [
        ("po_id", "int"), ("po_number", "text"), ("supplier_id", "int"), ("location_id", "int"),
        ("po_date", "date"), ("expected_delivery_date", "date"), ("status", "text"),
        ("is_expedited", "flag"), ("expedite_cost", "dec2")]),
    "proc.purchase_order_line": Table("PWS", [
        ("po_line_id", "int"), ("po_id", "int"), ("line_number", "int"), ("item_id", "int"),
        ("ordered_quantity", "dec3"), ("unit_price", "dec4"), ("canceled_quantity", "dec3")]),
    "proc.goods_receipt": Table("PWS", [
        ("receipt_id", "int"), ("receipt_number", "text"), ("po_id", "int"),
        ("location_id", "int"), ("receipt_date", "date")]),
    "proc.goods_receipt_line": Table("PWS", [
        ("receipt_line_id", "int"), ("receipt_id", "int"), ("po_line_id", "int"),
        ("received_quantity", "dec3"), ("accepted_quantity", "dec3"),
        ("rejected_quantity", "dec3"), ("rejection_reason_code", "text")]),
    "inv.item_location_policy": Table("PWS", [
        ("item_id", "int"), ("location_id", "int"), ("reorder_point", "dec3"),
        ("reorder_quantity", "dec3")]),
    "inv.stock_transfer": Table("PWS", [
        ("transfer_id", "int"), ("transfer_number", "text"), ("item_id", "int"),
        ("from_location_id", "int"), ("to_location_id", "int"), ("ship_date", "date"),
        ("receipt_date", "date"), ("quantity", "dec3"), ("is_expedited", "flag"),
        ("expedite_cost", "dec2")]),
    "inv.inventory_transaction": Table("PWS", [
        ("transaction_id", "int"), ("item_id", "int"), ("location_id", "int"),
        ("transaction_date", "date"), ("transaction_type", "text"), ("quantity", "dec3"),
        ("unit_cost", "dec4"), ("value", "dec2"), ("average_cost_after", "dec4"),
        ("receipt_line_id", "int"), ("production_issue_id", "int"),
        ("production_order_id", "int"), ("transfer_id", "int"), ("order_line_id", "int")]),
    "sales.customer": Table("OMS", [
        ("customer_id", "int"), ("customer_code", "text"), ("segment", "text"), ("city", "text"),
        ("state_code", "text"), ("postal_code", "text")]),
    "sales.sales_order": Table("OMS", [
        ("order_id", "int"), ("order_number", "text"), ("customer_id", "int"),
        ("order_datetime", "datetime"), ("order_status", "text"), ("payment_type", "text")]),
    "sales.sales_order_line": Table("OMS", [
        ("order_line_id", "int"), ("order_id", "int"), ("item_id", "int"), ("quantity", "dec3"),
        ("unit_price", "dec2"), ("discount_amount", "dec2"), ("net_amount", "dec2")]),
    "sales.shipment": Table("OMS", [
        ("shipment_id", "int"), ("order_id", "int"), ("ship_from_location_id", "int"),
        ("ship_datetime", "datetime"), ("ship_mode", "text"), ("scheduled_ship_days", "int"),
        ("actual_ship_days", "int"), ("delivery_status", "text"), ("freight_cost", "dec2")]),
}

FOREIGN_KEYS: list[ForeignKey] = [
    ForeignKey("ref.location", "state_code", "ref.state", "state_code"),
    ForeignKey("ref.item_category", "product_department_id", "ref.product_department",
               "product_department_id"),
    ForeignKey("ref.item", "category_id", "ref.item_category", "category_id"),
    ForeignKey("ref.service_area", "state_code", "ref.state", "state_code"),
    ForeignKey("ref.service_area", "location_id", "ref.location", "location_id"),
    ForeignKey("proc.supplier_item", "supplier_id", "proc.supplier", "supplier_id"),
    ForeignKey("proc.supplier_item", "item_id", "ref.item", "item_id"),
    ForeignKey("proc.purchase_order", "supplier_id", "proc.supplier", "supplier_id"),
    ForeignKey("proc.purchase_order", "location_id", "ref.location", "location_id"),
    ForeignKey("proc.purchase_order_line", "po_id", "proc.purchase_order", "po_id"),
    ForeignKey("proc.purchase_order_line", "item_id", "ref.item", "item_id"),
    ForeignKey("proc.goods_receipt", "po_id", "proc.purchase_order", "po_id"),
    ForeignKey("proc.goods_receipt", "location_id", "ref.location", "location_id"),
    ForeignKey("proc.goods_receipt_line", "receipt_id", "proc.goods_receipt", "receipt_id"),
    ForeignKey("proc.goods_receipt_line", "po_line_id", "proc.purchase_order_line",
               "po_line_id"),
    ForeignKey("proc.goods_receipt_line", "rejection_reason_code", "ref.reason_code",
               "reason_code"),
    ForeignKey("inv.item_location_policy", "item_id", "ref.item", "item_id"),
    ForeignKey("inv.item_location_policy", "location_id", "ref.location", "location_id"),
    ForeignKey("inv.stock_transfer", "item_id", "ref.item", "item_id"),
    ForeignKey("inv.stock_transfer", "from_location_id", "ref.location", "location_id"),
    ForeignKey("inv.stock_transfer", "to_location_id", "ref.location", "location_id"),
    ForeignKey("inv.inventory_transaction", "item_id", "ref.item", "item_id"),
    ForeignKey("inv.inventory_transaction", "location_id", "ref.location", "location_id"),
    ForeignKey("inv.inventory_transaction", "receipt_line_id", "proc.goods_receipt_line",
               "receipt_line_id"),
    ForeignKey("inv.inventory_transaction", "transfer_id", "inv.stock_transfer", "transfer_id"),
    ForeignKey("inv.inventory_transaction", "order_line_id", "sales.sales_order_line",
               "order_line_id"),
    ForeignKey("sales.customer", "state_code", "ref.state", "state_code"),
    ForeignKey("sales.sales_order", "customer_id", "sales.customer", "customer_id"),
    ForeignKey("sales.sales_order_line", "order_id", "sales.sales_order", "order_id"),
    ForeignKey("sales.sales_order_line", "item_id", "ref.item", "item_id"),
    ForeignKey("sales.shipment", "order_id", "sales.sales_order", "order_id"),
    ForeignKey("sales.shipment", "ship_from_location_id", "ref.location", "location_id"),
]
```

#### 8.2 Write the failing tests

`tests/test_output.py`:

```python
import json

import pandas as pd
import pytest

from dfgen.output import write_manifest, write_table

STD = {
    "source_system": ["REF"],
    "source_record_id": ["DC"],
    "created_at": [pd.Timestamp("2013-12-31")],
    "modified_at": [pd.Timestamp("2013-12-31")],
}


def test_write_table_formats_by_kind_and_sorts(tmp_path):
    df = pd.DataFrame({
        "state_code": ["OH", "CA"], "state_name": ["Ohio", "California"],
        "region": ["MIDWEST", "WEST"], **{k: v * 2 for k, v in STD.items()},
    })
    path = write_table(df, "ref.state", tmp_path)
    lines = path.read_text().splitlines()
    assert path.name == "ref.state.csv"
    assert lines[1].startswith("CA,California,WEST,REF,DC,2013-12-31 00:00:00")


def test_write_table_rejects_missing_columns(tmp_path):
    with pytest.raises(ValueError, match="region"):
        write_table(pd.DataFrame({"state_code": ["OH"], "state_name": ["Ohio"]}), "ref.state",
                    tmp_path)


def test_money_has_two_decimals_and_empty_keys_stay_empty(tmp_path):
    df = pd.DataFrame({
        "freight_rate_id": [1], "ship_mode": ["SAME_DAY"], "min_distance_miles": [1500],
        "max_distance_miles": [None], "cost_per_unit": [12.5], **STD,
    })
    line = write_table(df, "ref.freight_rate", tmp_path).read_text().splitlines()[1]
    assert line.startswith("1,SAME_DAY,1500.00,,12.50,")


def test_manifest_lists_checksums(tmp_path):
    f = tmp_path / "a.csv"
    f.write_text("x\n1\n")
    manifest = write_manifest(tmp_path, {"seed": 1}, [f])
    assert manifest["files"][0]["rows"] == 1
    assert json.loads((tmp_path / "manifest.json").read_text())["seed"] == 1
```

#### 8.3 Write `src/dfgen/output.py`

a. `write_table(df, name, out_dir)` raises `ValueError` naming every missing or extra column against `TABLES[name].names`, orders the columns as the schema lists them, sorts rows by the first schema column, formats each column by kind (`int` as a whole number, `dec2`, `dec3` and `dec4` with that many decimals, `date` as `YYYY-MM-DD`, `datetime` as `YYYY-MM-DD HH:MM:SS`, `flag` as `1` or `0`, missing values as empty), and writes `out_dir/<name>.csv` in UTF-8 with `\n` line endings through `DataFrame.to_csv(path, index=False, lineterminator="\n")` on the formatted text frame.

b. `write_manifest(out_dir, info, files)` writes `out_dir/manifest.json` holding every key of `info` plus `files`, the list of `file_record(path)` results with each `name` replaced by the path relative to `out_dir`, sorted by name. The manifest is written with `json.dumps(..., indent=2, sort_keys=True)`.

#### 8.4 Verification

a. `uv run pytest tests/test_output.py` reports `4 passed`.

### 9. Task — Build the master data

**Purpose:** produce every reference, item, supplier and service-area table, and the master-data history used by the monthly snapshots.

| | |
|---|---|
| Owner | Supply chain lead (review: procurement lead for `proc.supplier` and `proc.supplier_item`) |
| Files | a. `src/dfgen/master/__init__.py` (new) |
| | b. `src/dfgen/master/reference.py` (new) |
| | c. `src/dfgen/master/geography.py` (new) |
| | d. `src/dfgen/master/suppliers.py` (new) |
| | e. `tests/master/test_master.py` (new) |
| Consumes | a. `Settings` from task 4, `Content` from task 5, `PriceBook` from task 7 |
| | b. `TABLES` from task 8 |
| Produces | a. `build_master(settings: Settings, content: Content, prices: PriceBook) -> MasterData` |
| | b. The frozen dataclass `MasterData` with `tables: dict[str, pandas.DataFrame]` (every `ref.*`, `proc.supplier` and `proc.supplier_item` table, standard columns included), `item_index: dict[str, int]` (item code to `item_id`), `location_index: dict[str, int]`, `dc_for_state: dict[str, int]` (state code to DC `location_id`), `distance: dict[str, float]` (state code to miles), `preferred: pandas.DataFrame` (columns `item_id`, `location_kind`, `supplier_id`, `from_date`, `to_date`) `history: dict[str, pandas.DataFrame]` (monthly values of item list price, supplier item price and preference, supplier status) and `supplier_terms: pandas.DataFrame` (`supplier_id`, `supplier_code`, `country_code`, `lead_time_min`, `lead_time_max`, `on_time_rate`, used by purchasing in task 12) and `items: pandas.DataFrame` (`item_id`, `item_code`, `make_buy_flag`, `category_name`, `event_group`, `weight_kg`, `list_price_2019` per product, used by the simulation in task 13) |

#### 9.1 Apply the master data rules

a. `ref.location` gives the plant `location_id` 1 and the DCs 2 to 5 in the order of `dc_location.csv`.

b. `ref.item` holds the 92 products and the 12 raw materials. `item_type` is FINISHED_GOOD for made products, MERCHANDISE for bought products and RAW_MATERIAL for raw materials. `unit_of_measure` is EA for products. `list_price` is the price book value for the last month of the run; empty for raw materials.

c. `ref.service_area` gives every state the DC with the shortest great-circle distance (haversine, earth radius 3,958.8 miles) from the state's population center; `distance_miles` is that distance rounded to 2 decimals.

d. `ref.freight_rate` has four distance bands (from `distance_bands_miles`) for each of the four ship modes. The 2019 base cost per unit is 4.00, 5.50, 7.00 and 8.50 US dollars for STANDARD_CLASS by band (builder call), times 1.5 for SECOND_CLASS, 2.2 for FIRST_CLASS and 3.5 for SAME_DAY. The table holds the rates in force in the last month of the run: the base cost times `freight_factor`.

e. `proc.supplier.status` is INACTIVE when `active_to` is before the end of the run. `proc.supplier_item.unit_price` is the price book value for the last month; `lead_time_days` is the middle of the supplier's range; `is_preferred` is true when the preference dates contain the last day of the run.

f. `preferred` lists, per item and date range, the supplier used for replenishment: for bought products at DCs, from `supplier_items.csv`; for made products at the plant, `SUP-CM01` (slice A); for raw materials, the US supplier with the earliest `preferred_from`.

g. `history` holds one row per month of the run for: `ref.item` (`item_code`, `month`, `list_price`), `proc.supplier_item` (`supplier_code`, `item_code`, `month`, `unit_price`, `is_preferred`) and `proc.supplier` (`supplier_code`, `month`, `status`).

#### 9.2 Write the failing tests

`tests/master/test_master.py` uses the `master` fixture of `tests/conftest.py`:

```python
def test_every_state_has_one_serving_dc(master):
    area = master.tables["ref.service_area"]
    assert len(area) == 51
    assert set(area["location_id"]) <= {2, 3, 4, 5}


def test_california_is_served_by_dc_west(master):
    assert master.dc_for_state["CA"] == master.location_index["DC_WEST"]


def test_item_table_holds_products_and_raw_materials(master):
    items = master.tables["ref.item"]
    assert len(items) == 104
    assert items.loc[items["item_type"].eq("RAW_MATERIAL"), "list_price"].isna().all()


def test_every_table_has_the_schema_columns(master):
    from dfgen.schema import TABLES
    for name, df in master.tables.items():
        assert list(df.columns) == TABLES[name].names, name


def test_history_has_one_row_per_item_and_month(master):
    months = 24
    assert len(master.history["ref.item"]) == 92 * months
```

#### 9.3 Write the modules

`reference.py` builds the `ref.*` tables except service area and freight rate; `geography.py` builds `ref.service_area`, `ref.freight_rate`, `dc_for_state` and `distance`; `suppliers.py` builds `proc.supplier`, `proc.supplier_item`, `preferred` and the supplier history; `master/__init__.py` holds `MasterData` and `build_master`.

#### 9.4 Verification

a. `uv run pytest tests/master` reports `5 passed`.

### 10. Task — Generate customers, orders and order lines

**Purpose:** generate balanced, seasonal, event-shaped demand for every day of the run, before any stock exists.

| | |
|---|---|
| Owner | Supply chain lead |
| Files | a. `src/dfgen/demand/__init__.py` (new) |
| | b. `src/dfgen/demand/volume.py` (new) |
| | c. `src/dfgen/demand/orders.py` (new) |
| | d. `tests/demand/test_demand.py` (new) |
| Consumes | a. `Settings` from task 4, `Content` from task 5, `PriceBook` from task 7, `MasterData` from task 9 |
| | b. `Streams` from task 4, streams `demand.volume` and `demand.orders` |
| Produces | a. `generate_demand(settings, content, master, prices, streams) -> Demand` |
| | b. The frozen dataclass `Demand` with `customers` (the `sales.customer` columns plus standard columns), `orders` (`order_id`, `order_number`, `customer_id`, `order_datetime`, `segment`, `state_code`, `location_id`, `ship_mode`, `payment_type`, `outcome`), and `lines` (`order_line_id`, `order_id`, `line_number`, `item_id`, `quantity`, `unit_price`, `discount_amount`, `net_amount`) |

#### 10.1 Apply the demand rules

a. **Daily volume.** Expected lines on day `d` for segment `s` and category `c` = `base_lines_per_month / days_in_month * (1 + annual_growth) ** (months_since_start / 12) * line_share_s * mix(c, s) * seasonality(c, month) * noise(c, month) * pandemic(d, s, c)`, where `line_share_s = share_s * mean_lines_per_order(s) / sum_s(share_s * mean_lines_per_order(s))`, so that the segment shares hold for orders, as the synthetic data plan section 6.4 states. `noise` is drawn once per category and month, uniform between `1 - noise` and `1 + noise`. `pandemic` is 1.0 when the event is off or outside every phase; inside a phase, the business or institution multiplier for the business and institution segments, and the consumer multiplier of the category's event group for consumers, with `[start, end]` multipliers interpolated in a straight line over the phase days.

b. **Orders.** For each day and segment, the number of orders is drawn from a Poisson distribution with mean `sum_c lines(d, s, c) / mean_lines_per_order(s)`. Each order draws a state by population share, a line count uniform in the segment range, and items without repetition with probability proportional to `lines(d, s, c) * regional_preference(c, region) * item_weight`, where `item_weight` is `list_price_2019 ** item_price_exponent` normalized inside the category.

c. **Customers.** With the segment's `repeat_probability`, and when the segment already has customers in the state, the order goes to an existing customer of that segment and state, chosen uniformly; otherwise a new customer is created, with a city drawn from `us_city.csv` by city population inside the state. `customer_code` is `C` and seven digits.

d. **Order fields.** `order_datetime` is the day plus a uniform time between 06:00 and 23:59. `location_id` is the DC serving the state. `ship_mode` and `payment_type` are drawn from the configured shares. `outcome` is CANCELED with probability `canceled_share`, SUSPECTED_FRAUD for consumer orders with probability `fraud_share / share_CONSUMER`, otherwise OPEN.

e. **Lines.** `quantity` is uniform in the segment range; for items whose 2019 list price is above `bulky_price_threshold`, the quantity is divided by 4 and rounded up. `unit_price` is the list price of the order month. Consumers get a discount on `consumer_discount_line_share` of lines at a whole-percent rate inside `consumer_discount_rate`; businesses and institutions get one whole-percent rate inside `volume_discount_rate` on every line of an order. `discount_amount = round(quantity * unit_price * rate, 2)` and `net_amount = round(quantity * unit_price - discount_amount, 2)`. The simulation may replace the discount with a clearance discount (task 13).

f. Days are drawn in date order and orders numbered in creation order, so `order_id` follows `order_datetime` within a day.

#### 10.2 Write the failing tests

`tests/demand/test_demand.py` uses the `demand` and `demand_again` fixtures of `tests/conftest.py`:

```python
def test_volume_is_close_to_the_configured_base(demand):
    month = demand.orders.set_index("order_id")["order_datetime"].dt.to_period("M")
    per_month = demand.lines["order_id"].map(month).value_counts()
    assert 400 < per_month.mean() < 650


def test_segments_follow_configured_shares(demand):
    shares = demand.orders["segment"].value_counts(normalize=True)
    assert abs(shares["CONSUMER"] - 0.60) < 0.04


def test_fraud_is_consumer_only(demand):
    fraud = demand.orders[demand.orders["outcome"].eq("SUSPECTED_FRAUD")]
    assert fraud["segment"].eq("CONSUMER").all()


def test_net_amount_is_price_times_quantity_minus_discount(demand):
    lines = demand.lines
    expected = (lines["quantity"] * lines["unit_price"] - lines["discount_amount"]).round(2)
    assert (lines["net_amount"] - expected).abs().max() < 0.005


def test_same_seed_gives_identical_demand(demand, demand_again):
    assert demand.lines.equals(demand_again.lines)
```

#### 10.3 Write the modules

`volume.py` holds `daily_expected_lines(settings, content, master, streams) -> numpy.ndarray` (days by segments by categories) and `pandemic_multiplier(events, day, segment, event_group) -> float`. `orders.py` holds the order, customer and line draws. `demand/__init__.py` holds `Demand` and `generate_demand`.

#### 10.4 Verification

a. `uv run pytest tests/demand` reports `5 passed`.

### 11. Task — Write the stock ledger

**Purpose:** record every stock movement at moving weighted average cost and refuse any movement that would make stock negative.

| | |
|---|---|
| Owner | Supply chain lead |
| Files | a. `src/dfgen/sim/__init__.py` (new, empty) |
| | b. `src/dfgen/sim/ledger.py` (new) |
| | c. `tests/sim/test_ledger.py` (new) |
| Consumes | a. The `inv.inventory_transaction` columns in `TABLES`, from task 8 |
| Produces | a. The class `StockLedger(n_items: int, n_locations: int)` with `on_hand(item_id, location_id) -> float`, `average_cost(item_id, location_id) -> float`, `receive(...)`, `issue(...) -> float` and `to_frame() -> pandas.DataFrame` |

#### 11.1 Write the failing tests

`tests/sim/test_ledger.py`:

```python
from datetime import date

import pytest

from dfgen.sim.ledger import StockLedger

D = date(2014, 1, 2)


def test_receipts_recalculate_the_average_cost():
    ledger = StockLedger(n_items=1, n_locations=1)
    ledger.receive(1, 1, 10, 5.0, D, "OPENING_BALANCE", None, None)
    ledger.receive(1, 1, 10, 7.0, D, "PURCHASE_RECEIPT", "receipt_line_id", 1)
    assert ledger.average_cost(1, 1) == pytest.approx(6.0)


def test_issue_uses_the_current_average_and_is_negative():
    ledger = StockLedger(1, 1)
    ledger.receive(1, 1, 10, 6.0, D, "OPENING_BALANCE", None, None)
    value = ledger.issue(1, 1, 4, D, "SALES_SHIPMENT", "order_line_id", 9)
    row = ledger.to_frame().iloc[-1]
    assert value == pytest.approx(24.0)
    assert row["quantity"] == -4 and row["value"] == pytest.approx(-24.0)
    assert row["order_line_id"] == 9 and row["average_cost_after"] == pytest.approx(6.0)


def test_issue_beyond_stock_is_refused():
    ledger = StockLedger(1, 1)
    with pytest.raises(ValueError, match="negative"):
        ledger.issue(1, 1, 1, D, "SALES_SHIPMENT", "order_line_id", 1)
```

#### 11.2 Write `src/dfgen/sim/ledger.py`

a. Quantities and values live in two numpy float arrays of shape `(n_items + 1, n_locations + 1)`, indexed by `item_id` and `location_id` directly.

b. `receive(item_id, location_id, quantity, unit_cost, day, transaction_type, source_column, source_id)` adds quantity and `quantity * unit_cost` rounded to cents (every movement value is posted in cents, so the stored movements sum exactly to the stock value), then appends one row with `average_cost_after = value / quantity` of the site.

c. `issue(item_id, location_id, quantity, day, transaction_type, source_column, source_id) -> float` raises `ValueError` with the message "stock would go negative for item <item_id> at location <location_id>" when `quantity` exceeds on-hand by more than 1e-9, values the movement at the current average cost rounded to cents, appends one row with negative quantity and value, and returns the positive value issued. When the issue empties the site, the remaining value is cleared to 0, so rounding never leaves value without quantity.

d. Rows are appended to plain Python lists, one list per column, and `to_frame()` builds the DataFrame once; `transaction_id` is the row position plus 1. The source columns not named by `source_column` are empty.

#### 11.3 Verification

a. `uv run pytest tests/sim/test_ledger.py` reports `3 passed`.

### 12. Task — Write purchasing and deliveries

**Purpose:** create purchase orders and draw each supplier's delivery behaviour at the moment the order is placed.

| | |
|---|---|
| Owner | Supply chain lead (review: procurement lead) |
| Files | a. `src/dfgen/sim/procurement.py` (new) |
| | b. `tests/sim/test_procurement.py` (new) |
| Consumes | a. `Settings`, `MasterData` (task 9), `PriceBook` (task 7) |
| | b. Stream `sim.procurement` from `Streams` (task 4) |
| Produces | a. The class `Purchasing(settings, master, prices, rng)` |
| | b. `Purchasing.place(day: date, location_id: int, supplier_id: int, lines: list[tuple[int, float]], expedited: bool) -> int` returning the `po_id` |
| | c. `Purchasing.due(day: date) -> list[Delivery]` and `Purchasing.receive(day: date, deliveries: list[Delivery]) -> list[tuple[int, int, float, float]]` returning `(receipt_line_id, item_id, accepted_quantity, unit_price)` per line |
| | d. `Purchasing.cancel_open_lines(day: date, item_ids: set[int], shipped_before: date, supplier_ids=None) -> None`, where `supplier_ids` is an optional set of `supplier_id` values that limits the cancellation, and `Purchasing.on_order(item_id: int, location_id: int) -> float`, the ordered quantity not yet received or canceled |
| | e. `Purchasing.frames() -> dict[str, pandas.DataFrame]` with the four `proc.*` document tables, standard columns included |
| | f. The dataclass `Delivery(due_date, po_id, po_line_id, item_id, quantity, rejected, reason)` |

#### 12.1 Apply the purchasing rules

a. **One order per supplier, site and day.** All lines raised on one day for the same supplier and site go on one purchase order, numbered in creation order.

b. **Lead time.** Nominal lead time is uniform between the supplier's `lead_time_min` and `lead_time_max`. Inside the `supply_disruption` dates, the nominal lead time is multiplied by `asian_lead_time_factor` for Asian suppliers and `us_lead_time_factor` for US suppliers; inside a pandemic phase, Asian suppliers add `asian_extra_lead_days`. Expedited orders multiply the lead time by `expedite_lead_time_factor` and carry `expedite_cost` = a uniform rate inside `expedite_cost_rate` times the order value. `expected_delivery_date` = order date plus the nominal lead time.

c. **Late delivery.** The delivery is late with probability `1 - on_time_rate` (`asian_on_time_rate` inside the disruption dates for Asian suppliers), by a uniform number of days inside `late_delay_days`. Asian deliveries due inside `asian_shutdown` move later by a uniform number of days inside `asian_shutdown_delay_days`.

d. **Split delivery.** With probability `split_delivery_share`, a line arrives in two deliveries: a uniform share inside `split_first_share` first, the remainder a uniform number of days inside `split_gap_days` later. A remainder due more than `remainder_cancel_late_days` after the expected date is canceled instead: the line's `canceled_quantity` is set and no second delivery is scheduled.

e. **Rejection.** With probability `rejection_line_share`, a delivery has a uniform share inside `rejection_rate` of the delivered quantity rejected, rounded up to a whole unit, with a reason drawn from DAMAGED, WRONG_SPEC and LATE_SHIPMENT. Rejected units never enter stock and are not reordered by the delivery.

f. **Receipt.** `receive` creates one `proc.goods_receipt` per purchase order and day and one line per delivery, and returns the accepted quantity at the line's purchase order price, which the engine passes to the ledger.

g. **Status.** A purchase order is CLOSED when every line is received or canceled, PARTIALLY_RECEIVED when some quantity is received, OPEN otherwise, and CANCELED when every line is canceled before any receipt. `modified_at` is the date of the last receipt or cancellation.

h. **Pandemic cancellation.** `cancel_open_lines` cancels the unreceived quantity of open lines for the given items whose first delivery is due after `shipped_before`, which leaves goods already in transit to arrive.

#### 12.2 Write the failing tests

`tests/sim/test_procurement.py`:

```python
from datetime import date, timedelta

import pytest

from dfgen.rng import Streams
from dfgen.sim.procurement import Purchasing


def _dc_rows(master):
    return master.preferred[master.preferred["location_kind"].eq("DC")]


@pytest.fixture
def purchasing(small_settings, master, price_book):
    return Purchasing(small_settings, master, price_book, Streams(1).get("sim.procurement"))


@pytest.fixture(scope="module")
def purchasing_run(small_settings, master, price_book):
    buyer = Purchasing(small_settings, master, price_book, Streams(1).get("sim.procurement"))
    rows = _dc_rows(master).head(20)
    start = date(2014, 1, 1)
    for k in range(200):
        row = rows.iloc[k % len(rows)]
        buyer.place(start + timedelta(days=k), 2, int(row.supplier_id), [(int(row.item_id), 50.0)], False)
    day = start
    while day <= date(2015, 12, 31):
        buyer.receive(day, buyer.due(day))
        day += timedelta(days=1)
    return buyer.frames()


def test_lines_for_one_supplier_and_day_share_one_order(purchasing, master):
    row = _dc_rows(master).iloc[0]
    day = date(2014, 1, 6)
    first = purchasing.place(day, 2, int(row.supplier_id), [(int(row.item_id), 10.0)], False)
    second = purchasing.place(day, 2, int(row.supplier_id), [(int(row.item_id), 5.0)], False)
    assert first == second


def test_every_ordered_unit_is_received_rejected_or_canceled(purchasing_run):
    lines = purchasing_run["proc.purchase_order_line"]
    received = purchasing_run["proc.goods_receipt_line"].groupby("po_line_id")["received_quantity"].sum()
    settled = received.reindex(lines["po_line_id"]).fillna(0).to_numpy() + lines["canceled_quantity"].to_numpy()
    assert (abs(settled - lines["ordered_quantity"].to_numpy()) < 1e-6).all()


def test_accepted_plus_rejected_equals_received(purchasing_run):
    r = purchasing_run["proc.goods_receipt_line"]
    assert ((r["accepted_quantity"] + r["rejected_quantity"] - r["received_quantity"]).abs() < 1e-9).all()


def test_receipt_never_precedes_the_order(purchasing_run):
    po = purchasing_run["proc.purchase_order"].set_index("po_id")
    gr = purchasing_run["proc.goods_receipt"]
    assert (gr["receipt_date"].to_numpy() >= po.loc[gr["po_id"], "po_date"].to_numpy()).all()
```


#### 12.3 Verification

a. `uv run pytest tests/sim/test_procurement.py` reports `4 passed`.

### 13. Task — Write the daily simulation loop

**Purpose:** turn demand into shipments, backorders, cancellations, purchase orders, transfers and stock movements, one day at a time.

| | |
|---|---|
| Owner | Supply chain lead |
| Files | a. `src/dfgen/sim/shipping.py` (new) |
| | b. `src/dfgen/sim/engine.py` (new) |
| | c. `tests/sim/test_engine.py` (new) |
| Consumes | a. `Demand` (task 10), `MasterData` (task 9), `PriceBook` (task 7), `Settings` (task 4) |
| | b. `StockLedger` (task 11) and `Purchasing` (task 12) |
| | c. Streams `sim.engine` and `sim.shipping` |
| Produces | a. `simulate(settings, master, prices, demand, streams) -> SimResult` |
| | b. The frozen dataclass `SimResult` with `tables: dict[str, pandas.DataFrame]` (`sales.shipment`, `proc.*` documents, `inv.stock_transfer`, `inv.inventory_transaction`, `inv.item_location_policy`, all with standard columns), `order_status: pandas.Series` (indexed by `order_id`) and `line_discount: pandas.DataFrame` (`order_line_id`, `discount_amount`, `net_amount` for lines that received a clearance discount) |

#### 13.1 Run each day in the listed order

a. **First day of a month:** for every item at every DC, days of supply = on-hand divided by the average daily demand of the last `rop_history_days` days; above `clearance_days_of_supply`, every line of that item at that DC in orders placed that month gets a clearance rate drawn once per item, DC and month inside `clearance_rate`, replacing the normal discount.

b. **First day of a quarter:** the planning rate is the average daily demand of the last `rop_history_days` days; from the second year on, the rate is multiplied by last year's ratio of the demand of the coming 90 days to the demand of the trailing 90 days, capped between 0.5 and 2.5, so that normal seasons are planned for while a shock that last year did not have still overwhelms the plan. Reorder point = planning rate times the replenishment lead time, plus `safety_stock_days` of the planning rate; reorder quantity = `reorder_quantity_days` of demand, rounded up to a whole unit. The replenishment lead time is the preferred supplier's middle lead time for bought products and raw materials, and 7 days plus the plant transfer days for made products at a DC. Demand counts every OPEN order line, shipped or waiting. The first quarter uses the demand of the run's first 90 days.

c. **Receive:** call `Purchasing.due(day)`. Deliveries to the plant inside `plant_closed` are held and arrive on the day after the closure ends. Accepted quantities go to `StockLedger.receive` as PURCHASE_RECEIPT at the purchase order price; transfers due today arrive as TRANSFER_IN at the unit cost of the matching TRANSFER_OUT.

d. **Ship:** an order joins the queue of the order's DC on the order day plus `handling_days` of the ship mode plus `dc_extra_handling_days` of the active pandemic phase. Each DC works through the DC's queue in order-date order; an order ships when every line is on hand, issuing each line as SALES_SHIPMENT. The shipment's `ship_datetime` is the day at 14:00 plus a uniform 0 to 240 minutes; `actual_ship_days` = days from the order date to the ship date plus transit days (`transit_days` of the mode and distance band) plus `carrier_extra_days`, plus `late_extra_days` with probability `normal_late_share`. `delivery_status` is LATE, ON_TIME or ADVANCE against `scheduled_ship_days` (the promised days of the mode). `freight_cost` = sum over lines of quantity times freight units (`weight_kg` divided by `freight_weight_unit_kg`, rounded up, at least 1) times the freight rate of the mode and band times `freight_factor` of the month.

e. **Cancel:** OPEN orders still waiting `backorder_cancel_days` days after the order date are canceled.

f. **Replenish:** for every item and site whose on-hand plus on-order (purchase orders and transfers in transit) minus waiting demand is below the reorder point, the order quantity is the larger of the reorder quantity and the shortfall to the reorder point: bought products at a DC raise a purchase order to the preferred supplier for the reorder quantity; made products at a DC raise a transfer from the plant on the `transfer_weekday`, or on any day when the item is short at the DC (expedited, with `expedite_cost`), limited to plant on-hand; made products at the plant raise a purchase order to `SUP-CM01` (slice A). A purchase order raised while the item is short at the DC is expedited. An item is short at a DC when the quantity of the item in queued orders already past their ready day exceeds the DC's on-hand quantity, which is the backorder of the synthetic data plan section 7.2, item d. Orders still inside their handling days do not count, so a normal reorder is never expedited.

g. **Pandemic plant rules for the stand-in supplier in slice A:** no `SUP-CM01` purchase order is placed inside `plant_closed`, and in a phase with `plant_capacity` below 1.0 the weekly `SUP-CM01` order quantity is capped at that share of the average weekly quantity of 2019. On `cancel_open_po_on`, open lines for items in `cancel_po_groups` are canceled with `shipped_before` = that date plus 30 days for Asian suppliers and 3 days for US suppliers.

#### 13.2 Apply the opening and closing rules

a. Opening stock on the day before the run starts: `opening_stock_days` of first-quarter demand for every product at every DC, and the same for made products at the plant, valued at the first month's preferred supplier price, written as OPENING_BALANCE rows.

b. At the end of the run, orders neither shipped nor canceled get an open status drawn from PENDING, PENDING_PAYMENT, PROCESSING, ON_HOLD and PAYMENT_REVIEW. Shipped consumer orders are COMPLETE; shipped business and institution orders are CLOSED. Orders with outcome CANCELED or SUSPECTED_FRAUD keep that status and never ship.

c. `inv.item_location_policy` is written with the reorder point and reorder quantity of the last quarter.

#### 13.3 Write the failing tests

`tests/sim/test_engine.py` uses the `result`, `result_again` and `demand` fixtures of `tests/conftest.py`:

```python
def test_stock_never_goes_negative(result):
    tx = result.tables["inv.inventory_transaction"].sort_values("transaction_id")
    running = tx.groupby(["item_id", "location_id"])["quantity"].cumsum()
    assert running.min() > -1e-6


def test_canceled_and_fraud_orders_never_ship(result, demand):
    blocked = demand.orders.loc[demand.orders["outcome"].ne("OPEN"), "order_id"]
    assert not result.tables["sales.shipment"]["order_id"].isin(blocked).any()


def test_every_shipped_line_has_one_shipment_movement(result, demand):
    shipped = demand.lines[demand.lines["order_id"].isin(result.tables["sales.shipment"]["order_id"])]
    moves = result.tables["inv.inventory_transaction"]
    sales = moves[moves["transaction_type"].eq("SALES_SHIPMENT")]
    assert sorted(sales["order_line_id"]) == sorted(shipped["order_line_id"])


def test_backorders_cancel_after_21_days(result, demand):
    canceled = result.order_status[result.order_status.eq("CANCELED")].index
    shipped = set(result.tables["sales.shipment"]["order_id"])
    assert not shipped.intersection(canceled)


def test_late_share_is_near_the_normal_rate(result):
    late = result.tables["sales.shipment"]["delivery_status"].eq("LATE").mean()
    assert 0.04 < late < 0.20


def test_simulation_is_deterministic(result, result_again):
    a = result.tables["inv.inventory_transaction"]
    b = result_again.tables["inv.inventory_transaction"]
    assert a.equals(b)


def test_few_purchase_orders_are_expedited(result):
    # Small-profile bound; the full profile expedites about 9 percent.
    pos = result.tables["proc.purchase_order"]
    assert pos["is_expedited"].mean() <= 0.40


def test_transfers_leave_on_the_transfer_weekday_unless_expedited(result, small_settings):
    transfers = result.tables["inv.stock_transfer"]
    weekday = small_settings.fulfilment.transfer_weekday
    off_day = transfers[[d.weekday() != weekday for d in transfers["ship_date"]]]
    assert off_day["is_expedited"].all()
    assert len(off_day) / len(transfers) <= 0.50
```

#### 13.4 Write the modules

`shipping.py` holds the queue per DC, `ready_day(order, phase) -> date`, `transit_days(mode, miles) -> int` and `freight_cost(lines, mode, miles, month) -> float`. `engine.py` holds the state, the steps of section 13.1 and `simulate`. Inside a day, reorder checks run over numpy arrays of items and sites; orders are handled one at a time.

#### 13.5 Verification

a. `uv run pytest tests/sim/test_engine.py` reports no failure; the as-built file holds 11 tests.

b. `uv run pytest tests/sim` finishes in under 3 minutes.

### 14. Task — Write the validation framework and the slice A checks

**Purpose:** check a written run and report CONTINUE, ALERT or HALT.

| | |
|---|---|
| Owner | Supply chain lead (review: procurement lead for checks k and l) |
| Files | a. `src/dfgen/validate/__init__.py` (new) |
| | b. `src/dfgen/validate/framework.py` (new) |
| | c. `src/dfgen/validate/checks.py` (new) |
| | d. `tests/validate/test_validate.py` (new) |
| Consumes | a. Truth files written by `write_table` (task 8), `TABLES` and `FOREIGN_KEYS` (task 8) |
| | b. `Settings` (task 4) for targets and the run period |
| Produces | a. `run_validation(run_dir: Path, settings: Settings) -> dict`, which writes `run_dir/validation_report.json` |
| | b. `compare_manifests(a: Path, b: Path) -> list[str]`, returning the names of files whose checksums differ |

#### 14.1 Write `src/dfgen/validate/framework.py`

```python
"""Checks with a severity, and a JSON report whose result is CONTINUE, ALERT or HALT."""

import json
from collections.abc import Callable
from dataclasses import dataclass
from pathlib import Path

SEVERITIES = ("INFO", "WARNING", "CRITICAL")


@dataclass(frozen=True)
class Outcome:
    passed: bool
    detail: str
    skipped: bool = False


@dataclass(frozen=True)
class Check:
    name: str
    severity: str
    run: Callable[..., Outcome]


def overall(results: list[dict]) -> str:
    failed = [r for r in results if not r["passed"] and not r["skipped"]]
    if any(r["severity"] == "CRITICAL" for r in failed):
        return "HALT"
    if any(r["severity"] == "WARNING" for r in failed):
        return "ALERT"
    return "CONTINUE"


def run_checks(checks: list[Check], context: dict, report_path: Path) -> dict:
    results = []
    for check in checks:
        outcome = check.run(context)
        results.append({
            "name": check.name,
            "severity": "INFO" if outcome.skipped else check.severity,
            "passed": outcome.passed,
            "skipped": outcome.skipped,
            "detail": outcome.detail,
        })
    report = {"result": overall(results), "checks": results}
    report_path.write_text(json.dumps(report, indent=2) + "\n")
    return report
```

#### 14.2 Write the slice A checks in `src/dfgen/validate/checks.py`

| # | Check name | Severity | Passes when |
|---|---|---|---|
| a | `foreign_keys` | CRITICAL | Every non-empty value of every `FOREIGN_KEYS` column exists in the referenced column |
| b | `process_dates` | CRITICAL | Receipt date is on or after the purchase order date; ship date is on or after the order date; transfer receipt is on or after transfer ship date |
| c | `no_negative_stock` | CRITICAL | The running sum of `quantity` by item and site, in `transaction_id` order, never falls below -0.000001 |
| d | `stock_roll_forward` | CRITICAL | For every item, site and month, opening plus movements equals closing in quantity, and the last `average_cost_after` times closing quantity equals the running value within 0.01 per unit |
| e | `one_source_per_movement` | CRITICAL | Each movement fills exactly the source column of the movement's type; OPENING_BALANCE fills none |
| f | `blocked_orders_never_ship` | CRITICAL | No CANCELED or SUSPECTED_FRAUD order has a shipment |
| g | `balance` | WARNING | Every month has orders; outside 2020-03 to 2021-06 every product has at least 10 lines a month; no product exceeds 5 percent of revenue. Skipped in the small profile |
| h | `state_share` | WARNING | Each state's share of orders is within one percentage point of the state's population share |
| i | `late_share` | WARNING | Late shipments in 2014 to 2019 are between 5 and 12 percent |
| j | `price_ranges_2019` | WARNING | Every product's average 2019 list price, divided by the weight in pounds when `price_unit` is `LB`, is inside the product's `price_min_2019` and `price_max_2019` range in `config/catalogue.csv` (task 5) |
| k | `rejection_share` | WARNING | Rejected units are between 1 and 3 percent of received units |
| l | `split_share` | WARNING | Purchase order lines with two or more receipts are between 10 and 20 percent |
| m | `pandemic_patterns` | WARNING | With `pandemic` on: consumer strength order lines April to December 2020 at least 2.5 times the same months of 2019 (the consumer multipliers of the pandemic phases are the boom; business demand falls); shipped revenue in 2020 Q2 30 to 50 percent below 2019 Q2; at least 15 percent of strength orders placed April to June 2020 canceled. Skipped when the run ends before 2021 |


#### 14.3 Write the failing tests

`tests/validate/test_validate.py`:

```python
from dfgen.validate.framework import overall


def r(severity, passed, skipped=False):
    return {"severity": severity, "passed": passed, "skipped": skipped}


def test_critical_failure_halts():
    assert overall([r("CRITICAL", False), r("WARNING", True)]) == "HALT"


def test_warning_failure_alerts():
    assert overall([r("CRITICAL", True), r("WARNING", False)]) == "ALERT"


def test_skipped_checks_do_not_fail_the_run():
    assert overall([r("INFO", False, skipped=True)]) == "CONTINUE"


def test_negative_stock_is_caught(tmp_run_with_negative_stock, small_settings):
    from dfgen.validate import run_validation
    report = run_validation(tmp_run_with_negative_stock, small_settings)
    failed = {c["name"] for c in report["checks"] if not c["passed"]}
    assert "no_negative_stock" in failed and report["result"] == "HALT"
```

The fixture goes in the same file:

```python
import pandas as pd
import pytest

from dfgen.schema import TABLES

STD = ["PWS", "IT", "2014-01-01 00:00:00", "2014-01-01 00:00:00"]


@pytest.fixture
def tmp_run_with_negative_stock(tmp_path):
    truth = tmp_path / "truth"
    truth.mkdir()
    for name, table in TABLES.items():
        pd.DataFrame(columns=table.names).to_csv(truth / f"{name}.csv", index=False)
    rows = [
        [1, 1, 2, "2014-01-01", "OPENING_BALANCE", 1, 5.0, 5.0, 5.0, None, None, None, None, None, *STD],
        [2, 1, 2, "2014-01-02", "SALES_SHIPMENT", -2, 5.0, -10.0, 5.0, None, None, None, None, 1, *STD],
    ]
    columns = TABLES["inv.inventory_transaction"].names
    pd.DataFrame(rows, columns=columns).to_csv(truth / "inv.inventory_transaction.csv", index=False)
    return tmp_path
```

#### 14.4 Verification

a. `uv run pytest tests/validate` reports `4 passed`.

### 15. Task — Wire the pipeline, the commands, the history files and the CI determinism check

**Purpose:** run every slice A stage from one command, write the truth and history files and the manifest, and prove determinism in CI.

| | |
|---|---|
| Owner | Supply chain lead |
| Files | a. `src/dfgen/pipeline.py` (new) |
| | b. `src/dfgen/cli.py` (edit: add `generate`, `validate` and `compare`) |
| | c. `tests/test_pipeline.py` (new) |
| | d. `.github/workflows/ci.yml` (edit: add the determinism step) |
| Consumes | a. `load_settings` (task 4), `load_content` (task 5), `load_indexes` and `build_price_book` (task 7), `build_master` (task 9), `generate_demand` (task 10), `simulate` (task 13), `write_table` and `write_manifest` (task 8), `run_validation` and `compare_manifests` (task 14), `write_extracts` (task 16) |
| Produces | a. `run(config_dir: Path, out_dir: Path, profile: str, seed, index_dir: Path) -> dict`, where `seed` is an integer or `None` for the settings-file seed,, returning the manifest |
| | b. The commands `dfgen generate`, `dfgen validate` and `dfgen compare` |

#### 15.1 Write `src/dfgen/pipeline.py`

`run` loads the settings and content, builds the price book from `index_dir`, builds the master data, generates demand, simulates, applies `SimResult.line_discount` and `SimResult.order_status` to the demand tables to form `sales.sales_order` and `sales.sales_order_line` with standard columns, writes every truth table to `out_dir/truth/`, writes `master.history` to `out_dir/truth/history/<table>.csv`, calls `write_extracts` (task 16) for `out_dir/extracts/` and `out_dir/dq_issue_log.csv`, and writes `out_dir/manifest.json` with the keys `seed`, `profile`, `dfgen_version`, `git_commit` (from `git rev-parse HEAD`, or `unknown`), `events` (each event's `enabled` value), `config_hash` (SHA-256 of the sorted contents of every file under `config/`, index files included) and `files`. `out_dir` is emptied of earlier `truth/`, `extracts/` and manifest files before writing.

#### 15.2 Add the commands to `src/dfgen/cli.py`

a. `generate(profile: str = "full", seed: int | None = None, out: Path = Path("data/generated"), config_dir: Path = Path("config"), index_dir: Path | None = None)`; `index_dir` defaults to `config_dir / "price_indexes"`. Prints the row count per truth table.

b. `validate(path: Path = Path("data/generated"), profile: str = "full", config_dir: Path = Path("config"))`; prints each failed check and the overall result, and exits with code 1 on HALT.

c. `compare(first: Path, second: Path)`; prints the differing files and exits with code 1 when any file differs.

#### 15.3 Write the failing test

`tests/test_pipeline.py`:

```python
from pathlib import Path

from dfgen.pipeline import run
from dfgen.validate import compare_manifests

ROOT = Path(__file__).parents[1]
FIXTURES = Path(__file__).parent / "fixtures" / "price_indexes"


def test_two_small_runs_with_one_seed_are_identical(tmp_path):
    a = run(ROOT / "config", tmp_path / "a", "small", 3, FIXTURES)
    run(ROOT / "config", tmp_path / "b", "small", 3, FIXTURES)
    assert a["files"]
    assert compare_manifests(tmp_path / "a" / "manifest.json", tmp_path / "b" / "manifest.json") == []


def test_truth_has_every_slice_a_table(tmp_path):
    run(ROOT / "config", tmp_path, "small", 3, FIXTURES)
    names = {p.name for p in (tmp_path / "truth").glob("*.csv")}
    assert {"sales.sales_order.csv", "proc.purchase_order.csv", "inv.inventory_transaction.csv"} <= names
```

#### 15.4 Add the determinism step to CI

Append to the `python` job of `.github/workflows/ci.yml`:

```yaml
      - name: Determinism check
        run: |
          uv run dfgen generate --profile small --seed 11 --out /tmp/run_a --index-dir tests/fixtures/price_indexes
          uv run dfgen generate --profile small --seed 11 --out /tmp/run_b --index-dir tests/fixtures/price_indexes
          uv run dfgen compare /tmp/run_a/manifest.json /tmp/run_b/manifest.json
          uv run dfgen validate --path /tmp/run_a --profile small
```

#### 15.5 Verification

a. `uv run pytest tests/test_pipeline.py` reports `2 passed`.

b. `uv run dfgen generate --profile small --out data/generated` prints one row count per truth table.

c. `uv run dfgen validate --path data/generated --profile small` prints `CONTINUE` or `ALERT`.

### 16. Task — Write the slice A source extracts and data-quality issues

**Purpose:** write the order management and purchasing and warehouse extracts with the slice A data-quality issues, and log every planted issue.

| | |
|---|---|
| Owner | Supply chain lead (review: procurement lead for the purchasing and warehouse extracts) |
| Files | a. `src/dfgen/extracts/__init__.py` (new) |
| | b. `src/dfgen/extracts/mapping.py` (new) |
| | c. `src/dfgen/extracts/issues.py` (new) |
| | d. `src/dfgen/extracts/writer.py` (new) |
| | e. `tests/extracts/test_extracts.py` (new) |
| Consumes | a. The truth tables and `master.history` assembled in `run` (task 15) |
| | b. `Settings.dirty` (task 4) and stream `extracts.issues` |
| Produces | a. `write_extracts(truth: dict[str, pandas.DataFrame], history: dict[str, pandas.DataFrame], settings: Settings, streams: Streams, out_dir: Path) -> pandas.DataFrame`, which returns the issue log after writing the files |

#### 16.1 Map the truth tables to the extracts

Every extract carries business keys, never truth surrogate keys, and a `record_id` column holding the truth `source_record_id` (design section 12). Transaction extracts are written per month of the row's date as `<system>/<table>_<yyyy>_<mm>.csv`; master snapshots are written every month from the history files.

| # | System folder | File stem | Columns | Month taken from |
|---|---|---|---|---|
| a | `order_management` | `customer` | `record_id`, `customer_code`, `segment`, `city`, `state`, `zip`, `created` | `created_at` |
| b | `order_management` | `item` | `item_code`, `item_name`, `list_price` | Monthly snapshot |
| c | `order_management` | `sales_order` | `record_id`, `order_number`, `customer_code`, `order_datetime`, `order_status`, `payment_type` | `order_datetime` |
| d | `order_management` | `sales_order_line` | `record_id`, `order_number`, `line_number`, `item_code`, `quantity`, `unit_price`, `discount_amount`, `net_amount` | Order date |
| e | `order_management` | `shipment` | `record_id`, `order_number`, `ship_from`, `ship_datetime`, `ship_mode`, `scheduled_ship_days`, `actual_ship_days`, `delivery_status`, `freight_cost` | `ship_datetime` |
| f | `purchasing_warehouse` | `item` | `item_code`, `item_name`, `category_name`, `product_department_name`, `item_type`, `make_buy_flag`, `unit_of_measure`, `list_price`, `is_active` | Monthly snapshot |
| g | `purchasing_warehouse` | `supplier` | `supplier_code`, `supplier_name`, `classification`, `country_code`, `payment_terms_days`, `status` | Monthly snapshot |
| h | `purchasing_warehouse` | `supplier_item` | `supplier_code`, `item_code`, `unit_price`, `lead_time_days`, `is_preferred` | Monthly snapshot |
| i | `purchasing_warehouse` | `purchase_order` | `record_id`, `po_number`, `supplier_code`, `location_code`, `po_date`, `expected_delivery_date`, `status`, `is_expedited`, `expedite_cost` | `po_date` |
| j | `purchasing_warehouse` | `purchase_order_line` | `record_id`, `po_number`, `line_number`, `item_code`, `ordered_quantity`, `unit_price`, `canceled_quantity` | `po_date` |
| k | `purchasing_warehouse` | `goods_receipt` | `record_id`, `receipt_number`, `po_number`, `location_code`, `receipt_date` | `receipt_date` |
| l | `purchasing_warehouse` | `goods_receipt_line` | `record_id`, `receipt_number`, `po_number`, `po_line_number`, `received_quantity`, `accepted_quantity`, `rejected_quantity`, `rejection_reason_code` | `receipt_date` |
| m | `purchasing_warehouse` | `stock_transfer` | `record_id`, `transfer_number`, `item_code`, `from_location_code`, `to_location_code`, `ship_date`, `receipt_date`, `quantity`, `is_expedited`, `expedite_cost` | `ship_date` |
| n | `purchasing_warehouse` | `inventory_transaction` | `record_id`, `item_code`, `location_code`, `transaction_date`, `transaction_type`, `quantity`, `unit_cost`, `value`, `average_cost_after`, `source_record_id` (of the causing receipt line, transfer or order line) | `transaction_date` |
| o | `purchasing_warehouse` | `item_location_policy` | `item_code`, `location_code`, `reorder_point`, `reorder_quantity` | Written once, no month |
| p | `reference` | one file per `ref.*` table except `ref.item` | The truth columns with codes in place of surrogate keys (`location_code` for `location_id`, `product_department_name` for `product_department_id`) | Written once |

Order management files are written in ISO-8859-1 with `MM/DD/YYYY HH:MM` dates and the `zip` column as a number; purchasing and warehouse files in UTF-8 with `YYYY-MM-DD` dates; reference files clean, in UTF-8.

#### 16.2 Plant the slice A issues

Each issue is a function `plant_dqNN(frames: dict[str, pandas.DataFrame], rate: float, rng: numpy.random.Generator, log: list[dict]) -> None` in `issues.py`, applied in code order before the files are written, with DQ01 last so that every duplicate is an exact copy of the final row. A planter skips any cell (file, record, column) that an earlier issue already changed, so every logged `original_value` is the clean value and every cell carries at most one issue. Each planted change appends one log row: `issue_code`, `file_stem`, `record_id`, `column`, `original_value`, `dirty_value`.

| # | Code | Planted on | Change |
|---|---|---|---|
| a | DQ01 | `sales_order_line`, `inventory_transaction` | Copy the chosen rows; the copy sits next to the original |
| b | DQ02 | `customer.city`, `purchase_order.expected_delivery_date`, `shipment.ship_mode` | Empty the value |
| c | DQ03 | Every order management date column | Write the chosen row's date as `YYYY-MM-DD HH:MM` |
| d | DQ04 | `customer.state` | Replace the code with the state name in one of four spellings: lower case, title case, an abbreviation such as `Calif.`, or upper case |
| e | DQ05 | One text column per chosen row, any extract | Add leading or trailing spaces, or change the case |
| f | DQ06 | `customer.zip` | Every ZIP code starting with 0 loses the leading zeros, because the column is written as a number |
| g | DQ08 | `sales_order_line.unit_price` | Multiply by 10 or 100 |
| h | DQ09 | `sales_order_line.quantity`, `goods_receipt_line.received_quantity` | Negate the value |
| i | DQ10 | `sales_order.customer_code` | Replace with a code that exists in no customer file |
| j | DQ12 | `shipment.ship_mode`, `sales_order.order_status` | Replace with a synonym from a fixed list, for example `Std Class`, `STANDARD`, `Complete`, `complete` |
| k | DQ13 | `shipment.ship_datetime` | Set before the order date, or set the year to 2052 |
| l | DQ14 | `sales_order_line`, `inventory_transaction` | Move the row into the next month's file |
| m | DQ16 | `customer` | Copy the chosen customer with a new code from `C9000000` upward and the city with one letter changed or dropped; half of the customer's later orders use the new code |
| n | DQ17 | `order_management/item` | For the chosen items, write `item_name` abbreviated (for example `Dumbbell` becomes `DB`, `Adjustable` becomes `Adj.`; a name without a listed word has its longest word cut to four letters and a period) in every monthly snapshot |

DQ02 to DQ05, DQ08, DQ09, DQ10, DQ12 and DQ13 choose rows independently with probability `rate`; DQ01, DQ14 and DQ16 choose rows with probability `rate` among eligible rows; DQ06 applies to every eligible row.

#### 16.3 Write the failing tests

`tests/extracts/test_extracts.py`:

```python
import shutil
from pathlib import Path

import pandas as pd
import pytest
import yaml

from dfgen.pipeline import run

ROOT = Path(__file__).parents[2]
CONFIG = ROOT / "config"
FIXTURE_INDEXES = ROOT / "tests" / "fixtures" / "price_indexes"


@pytest.fixture(scope="module")
def run_dir(tmp_path_factory):
    out = tmp_path_factory.mktemp("run")
    run(CONFIG, out, "small", 5, FIXTURE_INDEXES)
    return out


@pytest.fixture(scope="module")
def issue_log(run_dir):
    return pd.read_csv(run_dir / "dq_issue_log.csv", dtype=str)


def test_every_logged_record_exists_in_its_file(run_dir, issue_log):
    for row in issue_log.groupby("issue_code").head(5).itertuples():
        files = (run_dir / "extracts").rglob(f"{row.file_stem}*.csv")
        text = "".join(f.read_text(encoding="latin-1") for f in files)
        assert str(row.record_id) in text, row.issue_code


def test_price_typos_are_near_the_configured_rate(run_dir, issue_log, small_settings):
    lines = len(pd.read_csv(run_dir / "truth" / "sales.sales_order_line.csv"))
    planted = issue_log["issue_code"].eq("DQ08").sum()
    expected = lines * small_settings.dirty["DQ08"].rate
    assert abs(planted - expected) <= max(5, 0.5 * expected)


def test_order_management_files_are_latin1_with_us_dates(run_dir):
    path = run_dir / "extracts" / "order_management" / "sales_order_2014_01.csv"
    rows = path.read_bytes().decode("latin-1").splitlines()[1:]
    us_dates = sum(1 for r in rows if r.split(",")[3][2:3] == "/")
    assert us_dates / len(rows) > 0.9


def test_switching_an_issue_off_plants_none(tmp_path):
    config = tmp_path / "config"
    shutil.copytree(CONFIG, config)
    dirty = yaml.safe_load((config / "dirty_data.yaml").read_text())
    dirty["DQ04"]["enabled"] = False
    (config / "dirty_data.yaml").write_text(yaml.safe_dump(dirty))
    run(config, tmp_path / "out", "small", 5, FIXTURE_INDEXES)
    log = pd.read_csv(tmp_path / "out" / "dq_issue_log.csv", dtype=str)
    assert not log["issue_code"].eq("DQ04").any()


def test_quantities_keep_three_decimals():
    from dfgen.extracts.mapping import qty

    values = pd.Series([1792.249, 1_000_000.0, 12.0, 0.125, None])
    assert qty(values).tolist() == ["1792.249", "1000000", "12", "0.125", ""]


def test_no_cell_carries_two_logged_issues(issue_log):
    cells = issue_log[issue_log["column"].notna() & issue_log["column"].ne("file_month")]
    assert not cells.duplicated(["file_stem", "record_id", "column"]).any()


def test_duplicate_rows_are_identical_copies(run_dir):
    for system, stem, encoding in [
        ("order_management", "sales_order_line", "latin-1"),
        ("purchasing_warehouse", "inventory_transaction", "utf-8"),
    ]:
        files = sorted((run_dir / "extracts" / system).glob(f"{stem}_*.csv"))
        df = pd.concat(pd.read_csv(f, dtype=str, encoding=encoding) for f in files)
        dupes = df[df["record_id"].duplicated(keep=False)]
        assert len(dupes) > 0
        assert len(dupes.drop_duplicates()) == dupes["record_id"].nunique()
```

#### 16.4 Verification

a. `uv run pytest tests/extracts` reports no failure; the as-built file holds 10 tests.

b. `uv run dfgen generate --profile small --out data/generated` writes `data/generated/dq_issue_log.csv`, and `ls data/generated/extracts` lists `order_management`, `purchasing_warehouse` and `reference`.

### 17. Task — Slice A gate

**Purpose:** run every slice A exit criterion on the full profile.

| | |
|---|---|
| Owner | Supply chain lead |
| Files | a. `PHASE_4_SYNTHETIC_DATA_GENERATOR.md` (edit: "Verification results" and "Issues and known data-quality behaviors") |
| | b. `docs/data/synthetic_data_plan.md` (edit: section 11 volumes, if the measured volumes differ by more than 20 percent) |
| Consumes | a. Every file produced by task 3 to task 16 |
| | b. The real index files under `config/price_indexes/`, fetched in task 6 step 6.5 |
| Produces | a. The slice A verification record |

#### 17.1 Run the checks

```bash
uv sync --locked
uv run ruff check .
uv run ruff format --check .
uv run pytest
time uv run dfgen generate --profile full --out data/generated
uv run dfgen validate --path data/generated --profile full
uv run dfgen generate --profile full --out /tmp/dfgen_second
uv run dfgen compare data/generated/manifest.json /tmp/dfgen_second/manifest.json
```

#### 17.2 Record the results

Record each check in "Verification results" with the slice `A`, the row count of every truth table against the synthetic data plan section 11, every WARNING with the reason, and the run time and peak memory (from `/usr/bin/time -l` on macOS).

#### 17.3 Verification

a. `uv run pytest` reports no failures.

b. `uv run dfgen validate --path data/generated --profile full` prints `CONTINUE` or `ALERT`, never `HALT`.

c. `uv run dfgen compare` prints no differing file and exits with code 0.

d. The full run finishes in under 10 minutes.

### 18. Excluded from slice A

| # | Item | Where the item goes |
|---|---|---|
| a | Customer invoices and receipts, supplier invoices with three-way-match exceptions, supplier payments, operating expenses and budgets, and the accounting extracts with DQ07 and DQ11 | Slice C |
| b | Bills of materials in `mfg.bom`, raw-material purchasing, production orders and issues, scrap, plant capacity for production, DQ15 | Slice B |
| c | Order status history: each order appears once, in the month of the order date, with the final status | Not planned; Phase 5 loads final statuses |
| d | The mapping from the source extracts to `DF_ERP` in `docs/requirements/data_dictionary_and_source_mapping.md` | Written with slice C, when every extract exists |
| e | The business requirements changes of the synthetic data plan section 14, row b | Written at the Phase 4 gate |

## Why (key decisions)

a. **A hybrid generator, chosen from three approaches.**
   - A fully bulk pandas pipeline is the fastest to run but cannot model stock that never goes negative, backorders that cancel after 21 days or a sold-out pandemic, because backorders, cancellations and stockouts each depend on the stock of the day before.
   - A full day-by-day simulation of every record is the most literal but is slow in Python at about 900,000 order lines, hard to test, and ties every module into one loop.
   - The hybrid generates demand and money in bulk and simulates only stock day by day. Each stage is a separate module with separate tests, and only the stage that must be sequential is sequential. The team chose the hybrid on 2026-12-18.

b. **Demand first, supply backward.** Supply is generated from demand, so stock never goes negative, a purchase order always comes before the receipt, and the raw materials always arrive before the production that uses them.

c. **Generated, not adopted.** No external synthetic dataset shares the company's products, sites or dates, so every record is generated. DataCo supplies calibration figures only.

d. **Named random streams.** One seed reproduces the data exactly, so bugs can be reproduced and CI can check the output; naming each stream keeps a new module from changing existing numbers.

e. **Committed index data.** A generator that downloads data at run time would change output whenever a publisher revises a value, and would fail without a network. Committed files make the inputs part of the reviewed code.

f. **Moving weighted average cost.** Each receipt recalculates the average per item and site. Receipts are valued at the purchase order price; an invoice price above the purchase order price is a three-way-match exception and does not change the stock value.

g. **No general ledger.** The business requirements moved the general ledger to future scope. Finance figures come from invoices, receipts, payments, expenses and budgets.

h. **Files, not a database.** `dfgen` writes files and the Phase 5 ETL loads `DF_ERP` from the extracts, so the ETL has real cleaning work and the truth dataset can measure the cleaning.

i. **Slices A, C, B with a stand-in contract manufacturer.** Finance comes before manufacturing, so the finance and procurement core is protected if time runs short, and the stand-in supplier keeps every check passing before manufacturing exists.

j. **No price response in demand.** A clearance discount lowers the price of the affected lines but does not create extra orders. The simplification keeps demand independent of stock, which is what allows demand to be generated in bulk.

## Verification results

_Filled in at the end of each slice and at phase end._

On 2026-12-19 the generator was simplified to the 2010 to 2019 pre-COVID scope with no macro events and offline synthetic price drift ([synthetic_data_plan.md](docs/data/synthetic_data_plan.md) version 0.3), and slices C (finance) and B (manufacturing) were implemented alongside slice A. The rows below record the full 32-table run in `data/generated/` (491 MB).

| # | Check | Slice | Result | Evidence | Date |
|---|---|---|---|---|---|
| a | `uv run ruff check .`, `uv run ruff format --check .` | A, C, B | Passed | All 47 Python files clean | 2026-12-19 |
| b | `uv run pytest` | A, C, B | Passed | 82 passed in 10.11 seconds | 2026-12-19 |
| c | `dfgen generate --profile full` output size and time | A, C, B | Passed | About 42 seconds, 491 MB total in `data/generated/` | 2026-12-19 |
| d | `dfgen validate --path data/generated --profile full` | A, C, B | ALERT | 8 of 8 CRITICAL passed; 7 of 8 WARNING passed (gross margins 33.8 to 46.5 percent, late share 10.9 percent, rejection share 1.65 percent, split share 14.1 percent, max state gap 0.19 percentage points); `balance` reported 0 empty months, 1 product-month under 10 lines out of 11,040, and max product revenue share 4.7 percent | 2026-12-19 |
| e | `dfgen compare` on two full runs with seed `20100101` | A, C, B | Passed | `identical` on final code (2026-12-19), exit code 0 | 2026-12-19 |
| f | Stand-in contract manufacturer `SUP-CM01` | B | Removed | Replaced by real `mfg.bom`, `mfg.production_order`, and `mfg.production_issue`; 35 real suppliers remain | 2026-12-19 |

Measured row counts of the full 2010 to 2019 run (`data/generated/truth/`):

| # | Table | Rows |
|---|---|---|
| a | `sales.customer` | 62,408 |
| b | `sales.sales_order` | 248,812 |
| c | `sales.sales_order_line` | 733,982 |
| d | `sales.shipment` | 224,817 |
| e | `proc.supplier` / `proc.supplier_item` | 35 / 137 |
| f | `proc.purchase_order` / `proc.purchase_order_line` | 9,151 / 10,295 |
| g | `proc.goods_receipt` / `proc.goods_receipt_line` | 10,721 / 11,650 |
| h | `mfg.bom` / `mfg.production_order` / `mfg.production_issue` | 86 / 739 / 2,841 |
| i | `inv.stock_transfer` / `inv.item_location_policy` | 2,926 / 402 |
| j | `inv.inventory_transaction` | 670,424 |
| k | `fin.customer_invoice` / `fin.customer_receipt` | 224,817 / 223,748 |
| l | `fin.supplier_invoice` / `fin.supplier_invoice_line` / `fin.supplier_payment` | 10,751 / 11,690 / 10,594 |
| m | `fin.budget` / `fin.operating_expense` | 840 / 2,880 |

## Issues and known data-quality behaviors

_Record generator issues here, and the synthetic-data assumptions reviewers should know about._

a. **The pandemic targets of the synthetic data plan section 6.9 do not follow from the plan's own multipliers.** Businesses and institutions order 2 to 40 units a line against 1 to 2 for consumers, so consumers bring about 6 percent of revenue. With business demand at 0.1 to 0.6 in 2020, strength units fall even while consumer strength lines rise 3.5 times, so DC stock never sells out: the rehearsal shows shipped revenue in 2020 Q2 69 percent below 2019 Q2 (target 30 to 50 percent) and 2.3 percent of strength orders placed April to June 2020 canceled (target at least 15 percent). Closing the gap needs a team decision, for example a separate business multiplier for strength and cardio, since sports retailers sold home fitness equipment in 2020, or larger consumer quantities. Until then `pandemic_patterns` reports a WARNING.

b. **The small profile is late on about 18 percent of shipments.** At one tenth of the full volume, a single institution line of 40 units can exceed a DC's whole stock of an item, so backorders are more frequent than in the full profile (11.5 percent late in 2014 to 2019). For the same reason the small profile expedites about 25 percent of purchase orders against about 9 percent in the full profile. The CI determinism step therefore ends with ALERT, which does not fail the job.

c. **Reorder points follow last year's seasons.** From the second year on, the planning rate is the trailing 90-day demand times last year's ratio of the coming 90 days to the trailing 90 days (task 13, section 13.1, item b). Without the seasonal ratio, every baseball and football season started with a stockout, and 15 percent of shipments were late in normal years.

d. **Stock values are posted in cents.** Every movement value is rounded to cents when the movement is recorded, so the movements of an item and site sum exactly to the stock value. Rounding only when writing the files made single-unit issues drift by up to 0.60 US dollars from the average cost times quantity.

e. **The content files are provisional.** The supplier names have not yet been searched against real company names, the price index series identifiers other than `PPI_SPORTS` are unverified until the fetch in task 6, and the tariff rows cite their notices as "verify against the Federal Register". The procurement lead and the finance lead review the files listed in task 5.


f. **Expediting follows real shortages, and the reorder quantity is 90 days.** The whole-work review found that an order counted as a backorder from the moment the order was placed, so 90 percent of purchase orders and 95 percent of transfers were expedited, transfers left on any weekday, and foreign lead times averaged 34 days against 35 to 60. Expediting now needs a real shortage (task 13, section 13.1, item f): 9 percent of purchase orders are expedited, 3 percent of transfers leave on a day other than Monday, and foreign orders average 45 days. With the honest lead times, the 60-day reorder quantity left 12.9 percent of shipments late in 2014 to 2019, so `reorder_quantity_days` became 90, about four stock turns a year, which is common for a sporting-goods distributor. The remaining backorders cluster at the start of the baseball season in February and the football season in August, because reorder points are recalculated only once a quarter.

g. **Planted issues never stack.** DQ01 duplicates rows after every other issue, so each copy is identical to the row the copy duplicates, and a planter leaves alone any cell an earlier issue changed (task 16, section 16.2). The ETL can therefore remove a duplicate without losing a logged issue, and every `original_value` in `dq_issue_log.csv` is the clean value.