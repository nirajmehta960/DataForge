# Phase 2: ERP Data Model (Conceptual → Logical → Physical)

| Status | Owner | Days | Depends on |
|---|---|---|---|
| Not started | Ishan Waghmare | D3–D4 | Phase 1 process maps and KPI dictionary; Phase 0 cleansing rules |

Part of the [project plan](PROJECT_PLAN.md).

## Objective

Design the operational (ERP) database that DataCo and the synthetic data load into. That means a conceptual model, a normalized (3NF) logical model, and a physical SQL Server database `EF_ERP` deployed from version-controlled scripts.

## Who does what

| Niraj (supply chain + platform) | Ishan (finance) | Akansha (procurement) |
|---|---|---|
| `sales`, `inv`, `mfg`, `ref` schemas | `fin` schema; integrates and deploys all DDL | `proc` schema |

All three join the D4 morning workshop for the conceptual and logical model.

## Timeline

- **D3:** draft the conceptual entity list from the process maps.
- **D4 (morning, all):** conceptual + logical model workshop.
- **D4 (afternoon):** each person writes the DDL for their schemas. Ishan integrates and deploys it (**phase exit**).

## Scope and deliverables

- **Conceptual ERD:** entities and relationships only.
- **Logical model (3NF):** attributes, keys, cardinality, and business rules such as:
  - total received ≤ ordered + tolerance
  - invoiced quantity ≤ received quantity
  - total debits = total credits for each journal entry
  - no BOM includes itself, directly or indirectly
  - one active standard cost per item per period
- **Physical model `EF_ERP` (~40 tables):**
  - numbered migration scripts `sql/erp/V001__*.sql`
  - primary key, foreign key, unique and check constraints, with indexes on foreign keys
  - every table carries `source_system` ('DATACO' or 'SYNTH'), `source_record_id`, `created_at` and `modified_at`

| Schema | Representative tables | Origin | Domain |
|---|---|---|---|
| ref | item, item_category, department, location, geography, uom, cost_center, payment_terms, ship_mode, fiscal_period | DataCo + synthetic | Niraj |
| sales | customer (PII removed), sales_order, sales_order_line, shipment | DataCo, normalized | Niraj |
| proc | supplier, supplier_item, purchase_requisition, purchase_order(+_line), goods_receipt(+_line), supplier_invoice(+_line), supplier_payment, payment_allocation | synthetic | Akansha |
| mfg | bom_header, bom_line, work_center, production_order, production_issue, production_receipt | synthetic | Niraj |
| inv | item_standard_cost (dated), inventory_transaction (movement ledger), stock_transfer | synthetic | Niraj |
| fin | gl_account, posting_rule, journal_entry, journal_line, ar_invoice, customer_receipt, expense_document, budget_line | synthetic | Ishan |

- **Diagrams as code:** DBML files rendered in dbdiagram.io. Exported diagrams and a data dictionary go in `docs/data-model/`.

## Exit criteria

- DDL deploys from scratch, without errors, in Docker and on Niraj's PC.
- Conceptual, logical and physical diagrams and the data dictionary are committed.
- Every process-map step from Phase 1 maps to the tables it writes.

## Detailed plan

_To be written before the phase starts (by D3)._ The detailed plan will list numbered tasks. Each task names an owner, the files the task creates or changes, the inputs the task needs from earlier tasks, the outputs the task produces, the exact commands to run, and a verification step with the expected result.

## Why (key decisions)

- **ERP-first.** A real operational database gives the physical model a home and gives SSIS real extraction work, instead of generating warehouse tables directly.
- **Provenance on every row.** `source_system` + `source_record_id` follow the research PDF's integration rule, so every number traces back to DataCo or to the generator.
- **`created_at` / `modified_at` everywhere.** They drive SSIS's incremental extraction (watermarks).
- **PII removed at this layer.** Customer names, email, password and street never enter `EF_ERP`; only the pseudonymous customer id is kept.
- **Numbered scripts.** The same DDL deploys on Docker, Niraj's PC, the Azure VMs and the CI container.

## Verification results

_Filled in at phase end._

| Check | Result | Evidence | Date |
|---|---|---|---|
| | | | |

## Issues and open questions

_Record modeling questions here, and how each was resolved._
