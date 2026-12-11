# Phase 4: Synthetic Data Generator (`efgen`)

| Status | Owner | Days | Depends on |
|---|---|---|---|
| Not started | Niraj Mehta | D2–D12 | Phase 0 cleansing rules; Phase 1 configs; Phase 2 physical ERP model |

Part of the [project plan](PROJECT_PLAN.md).

## Objective

Build `efgen`, a deterministic Python generator. It cleans DataCo's real sales and simulates the company's procurement, inventory, manufacturing and finance operations around them. Every number then reconciles, from supplier PO to GL. The output loads into `EF_ERP`.

## Who does what

| Niraj (supply chain + platform) | Ishan (finance) | Akansha (procurement) |
|---|---|---|
| Framework (CLI, seeds, manifest, validation, load, `dw build`); DataCo normalization; item/location master data; demand; inventory ledger; manufacturing (slice B) | Posting engine; slice C (operating expenses, payroll, depreciation, budget, AR and receipts, cash, close); finance validation checks | Procurement module: suppliers and approved lists, reorder-point POs, receipts, invoices, payments, planted anomalies; raw-material POs from MRP (slice B) |

## Timeline

| Day | Niraj | Ishan | Akansha |
|---|---|---|---|
| D2 | `efgen` skeleton: CLI, config schema, seeded random generator, manifest, validation framework, pytest, CI | | |
| D5 | DataCo normalization module | | |
| D6 | Master data (items, locations, capacity, opening stock); demand; inventory ledger | Posting engine for slice A events | Suppliers + approved lists; reorder-point POs (buy items + stand-in contract manufacturer) |
| D7 | Slice A integration: shipments issue stock; `efgen load`; validation passing | Finance validation checks (trial balance, subledgers) | Receipts, invoices, payments, planted anomalies |
| D8–D10 | | Slice C: operating expenses, payroll, depreciation, AR + customer receipts, budget, cash, month-end close; validation passing and loaded by D10 | |
| D11 | Slice B: BOM explosion / MRP, production orders, material issues, completions, plant → DC transfers | | Raw-material POs from MRP |
| D12 | Slice B integration: stand-in supplier replaced; full regeneration; determinism check | Production postings (work-in-progress, variances) | |

## Scope and deliverables

### Slices (built in order A → C → B)

| Order | Slice | Scope | Dashboards it completes |
|---|---|---|---|
| 1 | A: Buy, stock, sell (D6–D7) | DataCo sales for all items; merchandise procure-to-pay; DC inventory; postings for sales, cost of goods sold (COGS), AR, AP, the goods-received/invoice-received (GR/IR) clearing account, and payments; freight. Until slice B, make items are bought from a stand-in contract-manufacturer supplier at standard cost, so stock, AP and cash stay complete and every check passes. | Procurement Analytics; Supply Chain Performance |
| 2 | C: Record to report (D8–D10) | Operating expenses, payroll, depreciation, budget, cash, month-end close, AR/AP aging | Financial Performance; Executive Overview (its production measures arrive with B) |
| 3 | B: Plan to produce (D11–D12) | BOMs, raw materials, MRP, raw-material procure-to-pay (reusing slice A code), production, plant → DC transfers, work-in-progress (WIP) and variance postings. In-house production replaces the stand-in supplier across the whole history. | Inventory Analytics (raw materials, WIP); production side of Operational Efficiency |

Slice B changes procurement spend, cash timing and cost variances, so every KPI tie-out is re-run after it lands.

### Stages

Each stage is a module under `src/efgen/`, driven by files in `config/`. The owner of each stage is in brackets.

1. **Clean DataCo** into normalized sales tables [Niraj]:
   - read as latin-1
   - drop names, email, password and street
   - translate Spanish country names to English + ISO codes (`config/country_map.csv`)
   - drop duplicate columns
2. **Master data:**
   - items with make/buy flags; locations, DC capacity, item pallet factors; opening balances at 2014-12-31 [Niraj]
   - suppliers and approved-supplier lists: tiers, lead-time distributions, on-time and quality profiles, price drift [Akansha]
   - chart of accounts and posting rules [Ishan]
   - BOMs from templates; standard costs calibrated so rolled-up BOM cost or purchase price ≈ DataCo's implied unit cost (median per product); freight rate card [Niraj]
3. **Demand** [Niraj]: weekly demand per item × DC, taken from DataCo's order lines.
4. **Planning:**
   - reorder-point POs per DC for buy items (and, until slice B, make items from the stand-in supplier) [Akansha]
   - production orders covering forecast + safety stock, and MRP exploding BOMs into requisitions [Niraj]
   - raw-material POs with minimum order quantities, lot sizing and supplier splits [Akansha]
5. **Execution, in date order:**
   - receipts: lead time drawn from the supplier's distribution; some late, partial or rejected [Akansha]
   - supplier invoices, with price and quantity variances [Akansha]
   - payments: on terms, with early-payment discounts and some late payments [Akansha]
   - production: material issue → completion (with yield and scrap) → transfer to DCs [Niraj]
   - DataCo shipments issue stock from the DCs; cycle counts [Niraj]
   - a shipment that would push stock below zero triggers an expedited transfer or PO instead; its cost is logged and it counts toward the stockout KPIs
6. **Inventory ledger** [Niraj]: every movement becomes an `inventory_transaction` row at standard cost.
7. **Posting engine** [Ishan]: each event type produces journal lines via `posting_rules.csv`:

   | Event | GL accounts |
   |---|---|
   | Sale | AR, revenue, discount; COGS against inventory |
   | Goods receipt | inventory against GR/IR |
   | Supplier invoice | GR/IR against AP; purchase price variance (PPV) |
   | Payment | AP against cash; early-payment discount |
   | Production | WIP; cost variances |
   | Customer receipt | cash against AR |
   | Freight | freight expense |
   | Slice C | operating-expense accruals, payroll, depreciation, budget |

8. **Planted anomalies** [Akansha]: duplicate invoices, overbilling, quantity mismatches, POs raised after the invoice, and late payments. A ground-truth label file records each one. The three-way-match dashboard uses them now, and anomaly-detection ML can use them later.
9. **Output** [Niraj]: one CSV per ERP table plus a run manifest (seed, config hash, git SHA, row counts, sha256).
   - Documents are insert-only; a document's status is derived from later events.
   - Master-data changes (supplier tier changes, yearly standard-cost revisions) are written to a dated change log.
10. **`efgen load --as-of <date>`** [Niraj]: bulk-loads (bcp) all rows up to a simulated date and applies any master-data changes that have come due as UPDATEs. Advancing the date month by month exercises incremental ETL, late-arriving facts and SCD2.
11. **`efgen validate`** [framework: Niraj; finance checks: Ishan; procurement checks: Akansha]: every check has a severity (INFO, WARNING or CRITICAL), and each run writes a JSON report that decides whether to continue, alert or halt. Checks:
    - foreign-key integrity
    - date order: requisition < PO < receipt < invoice < payment, and production completion < shipment
    - no negative stock
    - inventory roll-forward: opening + receipts − issues = closing
    - trial balance = 0 in every period
    - AP, AR and inventory subledgers equal their GL control accounts
    - plausibility ranges, e.g. supplier on-time rate, and invoice exception rate ≈ the configured rate
    - determinism: the same seed gives identical checksums

### Commands

| Command | What it does |
|---|---|
| `efgen download` | DataCo files + manifest (Phase 0) |
| `efgen generate` | Runs every stage and writes the CSVs + run manifest |
| `efgen validate` | Runs every check; writes a JSON report |
| `efgen load --as-of <date>` | Loads `EF_ERP` up to a simulated date |
| `efgen dw build` | Runs the warehouse procedures in order (Phase 5) |

### Libraries

- pandas
- numpy: `default_rng`, with one root seed spawning a child seed per module
- Faker, seeded, for supplier names
- pydantic, for config validation
- typer, for the CLI
- pyodbc
- pytest

### Conventions

The validation, synthetic-data, configuration and test conventions in [PROJECT_PLAN.md §10](PROJECT_PLAN.md#10-engineering-conventions) apply to all `efgen` code.

## Exit criteria

- **Per slice:** `efgen validate` reports no CRITICAL failures, and the data is loaded into `EF_ERP` with row counts matching the manifest.
- **End of phase:**
  - all three slices pass
  - two runs with the same seed produce identical checksums
  - `uv run pytest` passes in CI

## Detailed plan

_To be written before the phase starts (by D2)._ The detailed plan will list numbered tasks. Each task names an owner, the files the task creates or changes, the inputs the task needs from earlier tasks, the outputs the task produces, the exact commands to run, and a verification step with the expected result.

## Why (key decisions)

- **Demand-driven simulation.** Supply is generated backward from DataCo's real demand. It's the only method where inventory never goes negative, AP ties to the GL and a PO always comes before the production that used it. Filling each table independently with Faker, or using synthesizers trained on tiny samples, breaks those links.
- **Deterministic.** One seed reproduces the exact same data, so bugs are reproducible and CI can verify the output.
- **The GL is the profit source of truth.** Standard costs are calibrated to DataCo's implied unit cost, and DataCo's own profit columns are reconciled against the GL.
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
