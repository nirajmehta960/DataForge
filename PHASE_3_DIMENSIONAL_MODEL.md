# Phase 3: Dimensional Model

| Status | Owner | Days | Depends on |
|---|---|---|---|
| Not started | Akansha Rawat | D5 | Phase 1 KPI dictionary; Phase 2 ERP model |

Part of the [project plan](PROJECT_PLAN.md).

## Objective

Design the star-schema warehouse `EF_DW` so every KPI in the dictionary can be computed. That covers business processes, fact grains, conformed dimensions, a slowly-changing-dimension (SCD) policy and a source-to-target mapping for every column.

## Who does what

| Niraj (supply chain + platform) | Ishan (finance) | Akansha (procurement) |
|---|---|---|
| Sales, inventory and production facts; item, location, geography, customer, ship-mode, order-profile dimensions | GL, budget and open-items facts; GL-account and cost-center dimensions | Procure-to-pay facts; supplier dimension; bus matrix and warehouse DDL integration |

All three join the D5 morning workshop for the bus matrix and conformed dimensions.

## Timeline

- **D5 (morning, all):** bus matrix + conformed dimensions workshop.
- **D5 (afternoon):** each person designs their domain's star schemas and source-to-target mapping. Akansha integrates the warehouse DDL (**phase exit**).

## Scope and deliverables

- **Method:**
  - Kimball's four steps (business process → grain → dimensions → facts) for each process
  - an enterprise bus matrix (`docs/dimensional/bus_matrix.md`)
  - an SCD policy per attribute (SCD1 overwrites changes, SCD2 keeps history)
  - a source-to-target mapping for every warehouse column (`docs/dimensional/sttm.csv`)
- **Facts:**

| Fact | Grain | Type | Slice | Domain |
|---|---|---|---|---|
| fact_sales_order_line | order line, incl. shipping days, late flag, allocated freight | transaction | A | Niraj |
| fact_purchase_order_line | PO line | transaction | A | Akansha |
| fact_goods_receipt_line | receipt line | transaction | A | Akansha |
| fact_supplier_invoice_line | invoice line + three-way-match status (PO vs receipt vs invoice) | transaction | A | Akansha |
| fact_payment_allocation | payment × invoice | transaction | A | Akansha |
| fact_procure_to_pay | PO line: PO → receipt → invoice → payment dates and lags | accumulating snapshot | A | Akansha |
| fact_inventory_movement | movement | transaction | A | Niraj |
| fact_inventory_daily | item × location × day | periodic snapshot | A | Niraj |
| fact_gl_journal_line | journal line | transaction | A → C | Ishan |
| fact_budget | cost center × GL account × month | periodic | C | Ishan |
| fact_open_items_monthly | open AR/AP item × month-end (aging) | periodic snapshot | C | Ishan |
| fact_production_order | production order: planned vs actual qty, yield, variances | accumulating snapshot | B | Niraj |

- **Conformed dimensions** (shared across facts):

| Dimension | Notes |
|---|---|
| dim_date | Used in several date roles: order, ship, PO, receipt, invoice, payment, posting |
| dim_item | Finished goods, raw materials and merchandise; SCD2 on standard cost, make/buy flag and category |
| dim_customer | SCD1, no PII |
| dim_geography | Market → region → country → state → city; two roles: customer location and ship-to location |
| dim_supplier | SCD2 on tier and payment terms |
| dim_location | Plant and DCs, with capacity |
| dim_ship_mode | |
| dim_gl_account | Statement → class → group → account |
| dim_cost_center | |
| dim_order_profile | "Junk" dimension bundling order status, payment type and delivery status |
| dim_movement_type | |

- **Key conventions:**
  - unknown member key = −1
  - PO, order and invoice numbers stay on the fact rows (no separate dimension)
  - audit columns: batch_id, source_system
- **Physical `EF_DW`:**
  - schemas `stg, dw, rpt, etl, dq`
  - clustered columnstore indexes on the large facts
  - DDL in `sql/dw/`
  - star-schema diagrams (DBML) in `docs/dimensional/`

## Exit criteria

- Every KPI in the dictionary is computable from the bus matrix, checked row by row by each domain expert.
- The source-to-target mapping covers every warehouse column.
- The warehouse DDL deploys cleanly.
- **Gate D5:** design is frozen for Phases 0–3. Any later change goes through a pull request plus an architecture decision record (ADR).

## Detailed plan

_To be written the day before the phase starts (D4)._ The detailed plan will list numbered tasks. Each task names an owner, the files the task creates or changes, the inputs the task needs from earlier tasks, the outputs the task produces, the exact commands to run, and a verification step with the expected result.

## Why (key decisions)

- **Grain discipline**, from the research PDF. Never join facts at different grains and then sum; use conformed dimensions or separately aggregated facts instead.
- **Accumulating snapshots** for procure-to-pay and production orders. They show lifecycle lags (PO → receipt → invoice → payment) that transaction facts alone can't.
- **SCD2 on item standard cost and supplier tier/terms.** History matters for purchase price variance, COGS and supplier analysis over time.
- **A junk dimension for order flags** keeps the sales fact narrow.
- **One date dimension in several roles.** A single `dim_date` serves every date on every fact.

## Verification results

_Filled in at phase end._

| Check | Result | Evidence | Date |
|---|---|---|---|
| | | | |

## Issues and open questions

_Record modeling questions here, and how each was resolved._
