# Phase 2: ERP Data Model (Conceptual → Logical → Physical)

| Status | Owner | Days | Depends on |
|---|---|---|---|
| Logical model v0.2 verified and physical `sql/erp/` DDL scripts written for SSMS (2026-12-19); pending deployment on Windows SQL Server 2022 | Finance lead | D3–D4 | Phase 1 process maps and source mapping |

Part of the [project plan](PROJECT_PLAN.md).

## Objective

Design the operational (ERP) database that DataCo and the synthetic data load into. That means a conceptual model, a normalized (3NF) logical model, and a physical SQL Server database `DF_ERP` deployed from version-controlled scripts. `DF_ERP` holds ERP-style records; it is a database, not an ERP application.

## Who does what

| Supply chain lead (supply chain + platform) | Finance lead | Procurement lead |
|---|---|---|
| `sales`, `inv`, `mfg`, `ref` schemas | `fin` schema; integrates and deploys all DDL | `proc` schema |

All three join the D4 morning workshop for the conceptual and logical model.

## Timeline

- **D3:** draft the conceptual entity list from the process maps.
- **D4 (morning, all):** conceptual + logical model workshop.
- **D4 (afternoon):** each person writes the DDL for their schemas. The finance lead integrates and deploys it (**phase exit**).

## Scope and deliverables

- **Conceptual ERD:** entities and relationships only.
- **Logical model (3NF):** attributes, keys, cardinality, and business rules such as:
  - total received ≤ ordered + tolerance
  - invoiced quantity ≤ received quantity
  - total debits = total credits for each journal entry
  - no BOM includes itself, directly or indirectly
  - one current weighted average cost per item per location, recalculated at every receipt, with its history kept
  - each entity is defined once: a goods receipt, supplier invoice or supplier payment lives only in `proc`, and other schemas reference it
- **Physical model `DF_ERP` (~40 tables):**
  - numbered migration scripts `sql/erp/V001__*.sql`
  - primary key, foreign key, unique and check constraints, with indexes on foreign keys
  - every table carries `source_system` ('DATACO' or 'SYNTH'), `source_record_id`, `created_at` and `modified_at`

| Schema | Representative tables | Origin | Domain |
|---|---|---|---|
| ref | item, item_category, department, location, geography, uom, cost_center, payment_terms, ship_mode, reason_code, fiscal_period | DataCo + synthetic | Supply chain lead |
| sales | customer (PII removed), sales_order, sales_order_line, shipment | DataCo, normalized | Supply chain lead |
| proc | supplier, supplier_item, purchase_requisition, purchase_order(+_line), goods_receipt(+_line), supplier_invoice(+_line), supplier_payment, payment_allocation | synthetic | Procurement lead |
| mfg | bom_header, bom_line, work_center, production_order, production_issue (issues and returns), production_receipt (good, scrap and rework quantities), production_delay | synthetic | Supply chain lead |
| inv | item_cost (moving weighted average per item per location, dated), inventory_transaction (movement ledger), stock_transfer, stock_count, stock_adjustment | synthetic | Supply chain lead |
| fin | gl_account, posting_rule, journal_entry, journal_line, ar_invoice, customer_receipt, expense_document, budget_line | synthetic | Finance lead |

Purchase commitment is not stored: it is derived from open PO lines (ordered value − invoiced value).

- **Diagrams as code:** DBML files rendered in dbdiagram.io. Exported diagrams and an ERP data dictionary go in `docs/data-model/`.

## Exit criteria

- DDL deploys from scratch, without errors, in Docker and on the integration PC.
- Conceptual, logical and physical diagrams and the data dictionary are committed.
- Every process-map step from Phase 1 maps to the tables it writes.

## Detailed plan

_To be written before the phase starts (by D3)._ The detailed plan will list numbered tasks. Each task names an owner, the files the task creates or changes, the inputs the task needs from earlier tasks, the outputs the task produces, the exact commands to run, and a verification step with the expected result.

## Why (key decisions)

- **ERP-first.** A real operational database gives the physical model a home and gives SSIS real extraction work, instead of generating warehouse tables directly.
- **Provenance on every row.** `source_system` + `source_record_id` follow the research PDF's integration rule, so every number traces back to DataCo or to the generator.
- **`created_at` / `modified_at` everywhere.** They drive SSIS's incremental extraction (watermarks).
- **PII removed at this layer.** Customer names, email, password and street never enter `DF_ERP`; only the pseudonymous customer id is kept.
- **Weighted average cost history in `inv.item_cost`.** Every movement is valued at the average in force on its date, so inventory value and COGS can be recomputed and tied out.
- **Derived, not stored, purchase commitments.** A stored commitment could disagree with the PO lines it summarizes.
- **Numbered scripts.** The same DDL deploys on Docker, the integration PC, the Azure VMs and the CI container.

## Verification results

_Filled in at phase end._

| Check | Result | Evidence | Date |
|---|---|---|---|
| | | | |

## Issues and open questions

_Record modeling questions here, and how each was resolved._
