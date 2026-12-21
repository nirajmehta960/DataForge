# Phase 1: Requirements

| Status | Owner | Days | Depends on |
|---|---|---|---|
| Docs synced to 2010–2019 synthetic-extract scope (2026-12-19), pending team sign-off | Procurement lead | D1–D4 | Phase 0 DataCo calibration profile |

Part of the [project plan](PROJECT_PLAN.md).

## Objective

Define the fictional company, its three core processes and every KPI the dashboards will show. All later phases then build to one agreed contract: the KPI dictionary.

## Who does what

| Supply chain lead (supply chain + platform) | Finance lead | Procurement lead |
|---|---|---|
| Inventory-to-operations and order-to-cash process maps; supply-chain and inventory KPIs; make/buy list (with the procurement lead); BOM templates; reason codes | Finance personas and KPIs; chart of accounts; posting rules; revenue-recognition, AR and budget rules | Business requirements update; scenario doc; procure-to-pay process map; procurement persona and KPIs; supplier profiles, payment terms, three-way-match tolerances; traceability matrix |

## Timeline

- **D1:** the procurement lead starts the business requirements update.
- **D2:**
  - Procurement lead: business requirements + scenario doc, procure-to-pay map, procurement KPIs.
  - Finance lead: finance personas and KPIs, budget rules.
- **D3:**
  - Supply chain lead: inventory-to-operations and order-to-cash maps, supply-chain and inventory KPIs, make/buy list.
  - Finance lead: chart of accounts, posting rules, revenue-recognition and AR rules.
  - Procurement lead: supplier profiles, payment terms, match tolerances, traceability matrix.
  - **End of D3: all three sign off the KPI dictionary.**
- **D4:** configs finalized (**phase exit**). The supply chain lead writes the BOM templates and the reason codes.

## Scope and deliverables

Documents go in `docs/requirements/`; configs go in `config/`.

- **Business requirements** ([docs/requirements/business_requirements.md](docs/requirements/business_requirements.md)): problem, objectives, scope, success criteria and functional requirements. It serves as the project charter, and gains a RACI chart (who is responsible, accountable, consulted, informed) in this phase.
- **Scenario document:**
  - company profile: a sporting-goods manufacturer-distributor with 1 plant and 5 regional distribution centers (DCs), one per DataCo market, and a fictional company name
  - make/buy list (`config/item_classification.csv`): first assigned by category rule, then reviewed by hand
  - supplier tiers and payment terms
  - revenue recognition, e.g. recognized at shipment; CANCELED / SUSPECTED_FRAUD orders don't recognize revenue
  - AR rule, e.g. Consumer customers pay at order; Corporate and Home Office customers buy on credit terms
  - budget rule: monthly budgets by department
  - a map of which data is real (DataCo) and which is synthetic
- **Personas and business questions:** CFO/Controller, Procurement Manager, Inventory/Warehouse Manager, Production Manager, Supply Chain/Logistics Manager, CEO.
- **Process maps (draw.io):** procure-to-pay, inventory-to-operations, order-to-cash. Each step is annotated with the ERP tables it writes and the GL postings it triggers.
- **KPI dictionary** (`kpi_dictionary.csv`): every KPI in [PROJECT_PLAN.md Appendix A](PROJECT_PLAN.md#appendix-a-dashboard-kpi-list-from-the-teams-dashboard-plan), with definition, formula, grain, dimensions, source fact, real/synthetic and domain owner. There is no target column: dashboards show actuals, trends and budget comparison only. The dictionary finalizes the proposed definitions for the ambiguous KPIs: stockout rate, supplier performance score, supplier risk, operational efficiency, warehouse utilization.
- **Traceability matrix** (`rtm.csv`): business question → KPI → dashboard visual → warehouse fact/dimension → ERP table → source.
- **Non-functional requirements:** batch cadence, history depth, PII exclusion, row-level security, performance targets.
- **Business-rule configs, by domain:**
  - Finance lead: `chart_of_accounts.csv`, `posting_rules.csv`
  - Procurement lead: `supplier_profiles.yaml`, covering tiers, lead-time distributions, on-time and quality profiles, price drift and payment terms
  - Supply chain lead: `bom_templates.yaml`, `item_classification.csv`, `reason_codes.csv` (production delays, stock adjustments, receipt rejections)

## Exit criteria

- KPI dictionary signed off by all three (end of D3).
- Traceability matrix covers every KPI.
- All business-rule configs committed and reviewed by their domain lead (D4).

## Detailed plan

_To be written at kickoff (D1)._ The detailed plan will list numbered tasks. Each task names an owner, the files the task creates or changes, the inputs the task needs from earlier tasks, the outputs the task produces, the exact commands to run, and a verification step with the expected result.

## Why (key decisions)

- **The KPI dictionary is the contract.** The dimensional model, the generator's plausibility checks and the dashboard tie-outs are all built and tested against it.
- **Domain leads own their KPIs and rules.** Business rules live in config files that the generator reads, so a rule can change without a code change.
- **Three processes, with finance recorded through the light GL.** Procure-to-pay, inventory-to-operations and order-to-cash carry the business events; the GL records their financial effect, so a separate record-to-report process is not modeled.
- **Hybrid make + buy** (team decision). Equipment-type lines are made in-house with BOMs. Brand-heavy lines (branded footwear and apparel, electronics, books, discs) are bought as finished merchandise.
- **No KPI targets.** No published target exists for a fictional company, so none is invented. Budget vs Actual compares against the generated budget, which is data rather than a target.
- **Definitions stay within what the data supports.** Supplier risk is operational only, with no credit or default claims. Operational efficiency leaves out labor/machine-hour efficiency (OEE), since machine-level scheduling is out of scope.

## Verification results

_Filled in at phase end._

| Check | Result | Evidence | Date |
|---|---|---|---|
| | | | |

## Issues and open questions

_Record open business questions here, and how each was resolved._
