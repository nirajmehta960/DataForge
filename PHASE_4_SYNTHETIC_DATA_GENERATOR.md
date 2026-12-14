# Phase 4: Synthetic Data Generator (`dfgen`)

| Status | Owner | Days | Depends on |
|---|---|---|---|
| Not started | Supply chain lead | D2–D12 | Phase 0 cleansing rules; Phase 1 configs; Phase 2 physical ERP model |

Part of the [project plan](PROJECT_PLAN.md).

## Objective

Build `dfgen`, a deterministic Python generator. It cleans DataCo's real sales and simulates the company's procurement, inventory, manufacturing and finance operations around them. Every number then reconciles, from supplier PO to GL. The output loads into `DF_ERP`.

## Who does what

| Supply chain lead (supply chain + platform) | Finance lead | Procurement lead |
|---|---|---|
| Framework (CLI, seeds, manifest, validation, load, `dw build`); DataCo normalization; item/location master data; demand; inventory ledger; manufacturing (slice B) | Posting engine; slice C (operating expenses by department, budget, AR and customer receipts, cash); finance validation checks | Procurement module: suppliers and approved lists, reorder-point POs, receipts, invoices, payments, planted anomalies; raw-material POs from MRP (slice B) |

## Timeline

| Day | Supply chain lead | Finance lead | Procurement lead |
|---|---|---|---|
| D2 | `dfgen` skeleton: CLI, config schema, seeded random generator, manifest, validation framework, pytest, CI | | |
| D5 | DataCo normalization module | | |
| D6 | Master data (items, locations, capacity, opening stock); demand; inventory ledger | Posting engine for slice A events | Suppliers + approved lists; reorder-point POs (buy items + stand-in contract manufacturer) |
| D7 | Slice A integration: shipments issue stock; `dfgen load`; validation passing | Finance validation checks (trial balance, subledgers) | Receipts, invoices, payments, planted anomalies |
| D8–D10 | | Slice C: operating expenses by department, AR + customer receipts, budget, cash; validation passing and loaded by D10 | |
| D11 | Slice B: BOM explosion / MRP, production orders, material issues and returns, completions, plant → DC transfers | | Raw-material POs from MRP |
| D12 | Slice B integration: stand-in supplier replaced; full regeneration; determinism check | Production postings (work-in-progress, scrap) | |

## Scope and deliverables

### Slices (built in order A → C → B)

| Order | Slice | Scope | Dashboards it completes |
|---|---|---|---|
| 1 | A: Buy, stock, sell (D6–D7) | DataCo sales for all items; merchandise procure-to-pay; DC inventory at weighted average cost; postings for sales, cost of goods sold (COGS), AR, AP, the goods-received/invoice-received (GR/IR) clearing account, purchase price variance and payments; freight. Until slice B, make items are bought from a stand-in contract-manufacturer supplier at a calibrated purchase price, so stock, AP and cash stay complete and every check passes. | Procurement Analytics; Supply Chain Performance |
| 2 | C: Finance (D8–D10) | Operating expenses by department (payroll is one expense category), monthly departmental budget, AR and customer receipts, cash, AR/AP aging. No month-end close, depreciation or tax. | Financial Performance; Executive Overview (its production measures arrive with B) |
| 3 | B: Make, the inventory-to-operations process (D11–D12) | BOMs, raw materials, MRP, raw-material procure-to-pay (reusing slice A code), production with material issues and returns, yield, scrap, rework and delays, plant → DC transfers, work-in-progress (WIP) and scrap postings. In-house production replaces the stand-in supplier across the whole history. | Inventory Analytics (raw materials, WIP); production side of Operational Efficiency |

Slice B changes procurement spend, cash timing and weighted average costs, so every KPI tie-out is re-run after it lands.

### Stages

Each stage is a module under `src/dfgen/`, driven by files in `config/`. The owner of each stage is in brackets.

1. **Clean DataCo** into normalized sales tables [supply chain lead]:
   - read as latin-1
   - drop names, email, password and street
   - translate Spanish country names to English + ISO codes (`config/country_map.csv`)
   - drop duplicate columns
2. **Master data:**
   - items with make/buy flags; locations, DC capacity, item pallet factors; opening balances at 2014-12-31 [supply chain lead]
   - suppliers and approved-supplier lists: tiers, lead-time distributions, on-time and quality profiles, price drift [procurement lead]
   - chart of accounts, posting rules and departments (cost centers) [finance lead]
   - BOMs from templates; purchase prices calibrated so rolled-up BOM cost or purchase price ≈ DataCo's implied unit cost (median per product); freight rate card; reason codes [supply chain lead]
3. **Demand** [supply chain lead]: weekly demand per item × DC, taken from DataCo's order lines.
4. **Planning:**
   - reorder-point POs per DC for buy items (and, until slice B, make items from the stand-in supplier) [procurement lead]
   - production orders covering forecast + safety stock (make-to-stock), and MRP exploding BOMs into requisitions [supply chain lead]
   - raw-material POs with minimum order quantities, lot sizing and supplier splits [procurement lead]
5. **Execution, in date order:**
   - receipts: lead time drawn from the supplier's distribution; some late, partial (several receipts per PO) or rejected, with accepted, damaged and rejected quantities [procurement lead]
   - supplier invoices, with price and quantity variances [procurement lead]
   - payments: on terms, with early-payment discounts and some late payments [procurement lead]
   - production: material issue → unused material returned → completion (good, scrap and rework quantities) → transfer to DCs; some orders delayed, each with a reason code (material shortage among them) [supply chain lead]
   - DataCo shipments issue stock from the DCs [supply chain lead]
   - inter-DC transfers, some with a delivery discrepancy; cycle counts whose differences post as stock adjustments with a reason code [supply chain lead]
   - a shipment that would push stock below zero triggers an expedited transfer or PO instead; its cost is logged and it counts toward the stockout KPIs
   - operating expenses by department, monthly [finance lead]
6. **Inventory ledger** [supply chain lead]: every movement becomes an `inventory_transaction` row. Receipts (purchase, production, transfer in) recalculate the moving weighted average cost per item × location; issues, shipments and transfers out are valued at the current average.
7. **Posting engine** [finance lead]: each event type produces journal lines via `posting_rules.csv`:

   | Event | GL accounts |
   |---|---|
   | Sale | AR, revenue, discount |
   | Shipment | COGS against inventory, at weighted average cost |
   | Goods receipt | inventory against GR/IR, at PO price |
   | Supplier invoice | GR/IR against AP; invoice-vs-PO price difference to purchase price variance (PPV) |
   | Payment | AP against cash; early-payment discount |
   | Material issue and return | WIP against raw-material inventory |
   | Production completion | finished-goods inventory against WIP; scrap cost to scrap expense |
   | Stock adjustment | inventory against inventory-adjustment expense |
   | Customer receipt | cash against AR |
   | Freight | freight expense against AP |
   | Operating expense | expense by department against cash or AP |

   Budgets are not posted; they are stored as `fin.budget_line` rows and compared with posted actuals.

8. **Planted anomalies** [procurement lead]: duplicate invoices, overbilling, quantity mismatches, POs raised after the invoice, and late payments. A ground-truth label file records each one. The three-way-match dashboard uses them now, and anomaly-detection ML can use them later.
9. **Output** [supply chain lead]: one CSV per ERP table plus a run manifest (seed, config hash, git SHA, row counts, sha256).
   - Documents are insert-only; a document's status is derived from later events.
   - Master-data changes (supplier tier and payment-term changes, supplier price changes) are written to a dated change log.
10. **`dfgen load --as-of <date>`** [supply chain lead]: bulk-loads (bcp) all rows up to a simulated date and applies any master-data changes that have come due as UPDATEs. Advancing the date month by month exercises incremental ETL, late-arriving facts and SCD2.
11. **`dfgen validate`** [framework: supply chain lead; finance checks: finance lead; procurement checks: procurement lead]: every check has a severity (INFO, WARNING or CRITICAL), and each run writes a JSON report that decides whether to continue, alert or halt. Checks:
    - foreign-key integrity
    - date order: requisition < PO < receipt < invoice < payment, and production completion < shipment
    - no negative stock
    - inventory roll-forward: opening + receipts − issues = closing, in quantity and in value
    - trial balance = 0 in every period
    - AP, AR and inventory subledgers equal their GL control accounts
    - plausibility ranges, e.g. supplier on-time rate, and invoice exception rate ≈ the configured rate
    - determinism: the same seed gives identical checksums

### Commands

| Command | What it does |
|---|---|
| `dfgen download` | DataCo files + manifest (Phase 0) |
| `dfgen generate` | Runs every stage and writes the CSVs + run manifest |
| `dfgen validate` | Runs every check; writes a JSON report |
| `dfgen load --as-of <date>` | Loads `DF_ERP` up to a simulated date |
| `dfgen dw build` | Runs the warehouse procedures in order (Phase 5) |

### Libraries

- pandas
- numpy: `default_rng`, with one root seed spawning a child seed per module
- Faker, seeded, for supplier names
- pydantic, for config validation
- typer, for the CLI
- pyodbc
- pytest

### Conventions

The validation, synthetic-data, configuration and test conventions in [PROJECT_PLAN.md §10](PROJECT_PLAN.md#10-engineering-conventions) apply to all `dfgen` code.

## Exit criteria

- **Per slice:** `dfgen validate` reports no CRITICAL failures, and the data is loaded into `DF_ERP` with row counts matching the manifest.
- **End of phase:**
  - all three slices pass
  - two runs with the same seed produce identical checksums
  - `uv run pytest` passes in CI

## Detailed plan

_To be written before the phase starts (by D2)._ The detailed plan will list numbered tasks. Each task names an owner, the files the task creates or changes, the inputs the task needs from earlier tasks, the outputs the task produces, the exact commands to run, and a verification step with the expected result.

## Why (key decisions)

- **Demand-driven simulation.** Supply is generated backward from DataCo's real demand. It's the only method where inventory never goes negative, AP ties to the GL and a PO always comes before the production that used it. Filling each table independently with Faker, or using synthesizers trained on tiny samples, breaks those links.
- **Generated, not adopted.** External synthetic procurement datasets share neither DataCo's products nor its dates, so every procure-to-pay, inventory, manufacturing and finance record is generated here. DataSF purchasing data stays out of the integrated model.
- **Deterministic.** One seed reproduces the exact same data, so bugs are reproducible and CI can verify the output.
- **Moving weighted average cost.** Each receipt recalculates the average per item × location. Receipts post at PO price, and the invoice-vs-PO price difference posts to a PPV account rather than back into inventory: a documented simplification that keeps the inventory subledger equal to its control account.
- **The GL is the profit source of truth.** Purchase prices are calibrated to DataCo's implied unit cost, and DataCo's own profit columns are compared with GL gross profit; the gap is explained by cost timing under weighted average cost.
- **A light ledger.** Every event posts, and the trial balance and subledger checks run, but there is no month-end close, depreciation or tax.
- **Slices A → C → B** (team order). Finance comes before manufacturing, so the finance + procurement core is protected if time runs short.
- **Stand-in contract manufacturer until slice B.** It keeps every check passing in slices A and C without waiting for manufacturing.
- **Insert-only documents + a master-data change log.** This gives SSIS realistic incremental loads and SCD2 changes to detect.

## Verification results

_Filled in at the end of each slice and at phase end._

| Check | Slice | Result | Evidence | Date |
|---|---|---|---|---|
| | | | | |

## Issues and known data-quality behaviors

_Record generator issues here, and the synthetic-data assumptions reviewers should know about._
