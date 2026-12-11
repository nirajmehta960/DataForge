# Phase 1: Requirements

| Status | Owner | Days | Depends on |
|---|---|---|---|
| Not started | Akansha Rawat | D1–D4 | Phase 0 profile (make/buy candidates, real-vs-synthetic map) |

Part of the [project plan](PROJECT_PLAN.md).

## Objective

Define the fictional company, its four core processes and every KPI the dashboards will show. All later phases then build to one agreed contract: the KPI dictionary.

## Who does what

| Niraj (supply chain + platform) | Ishan (finance) | Akansha (procurement) |
|---|---|---|
| Plan-to-Produce and Order-to-Cash process maps; supply-chain and inventory KPIs; make/buy list (with Akansha); BOM templates | Record-to-Report process map; finance personas and KPIs; chart of accounts; posting rules; revenue-recognition and AR rules | Charter; scenario doc; Procure-to-Pay process map; procurement persona and KPIs; supplier profiles, payment terms, three-way-match tolerances; traceability matrix |

## Timeline

- **D1:** Akansha starts the charter.
- **D2:**
  - Akansha: charter + scenario doc, Procure-to-Pay map, procurement KPIs.
  - Ishan: Record-to-Report map, finance personas and KPIs.
- **D3:**
  - Niraj: Plan-to-Produce and Order-to-Cash maps, supply-chain and inventory KPIs, make/buy list.
  - Ishan: chart of accounts, posting rules, revenue-recognition and AR rules.
  - Akansha: supplier profiles, payment terms, match tolerances, traceability matrix.
  - **End of D3: all three sign off the KPI dictionary.**
- **D4:** configs finalized (**phase exit**). Niraj writes the BOM templates.

## Scope and deliverables

Documents go in `docs/requirements/`; configs go in `config/`.

- **Charter:** problem, objectives, scope, success criteria, and a RACI chart (who is responsible, accountable, consulted, informed).
- **Scenario document:**
  - company profile: a sporting-goods manufacturer-distributor with 1 plant and 5 regional distribution centers (DCs), one per DataCo market
  - make/buy list (`config/item_classification.csv`): first assigned by category rule, then reviewed by hand
  - supplier tiers and payment terms
  - revenue recognition, e.g. recognized at shipment; CANCELED / SUSPECTED_FRAUD orders don't recognize revenue
  - AR rule, e.g. Consumer customers pay at order; Corporate and Home Office customers buy on credit terms
  - a map of which data is real (DataCo) and which is synthetic
- **Personas and business questions:** CFO/Controller, Procurement Manager, Inventory/Warehouse Manager, Production Manager, Supply Chain/Logistics Manager, CEO.
- **Process maps (draw.io):** Procure-to-Pay, Plan-to-Produce, Order-to-Cash, Record-to-Report. Each step is annotated with the ERP tables it writes and the GL postings it triggers.
- **KPI dictionary** (`kpi_dictionary.csv`): every KPI in [PROJECT_PLAN.md Appendix A](PROJECT_PLAN.md#appendix-a-dashboard-kpi-list-from-the-teams-dashboard-plan), with definition, formula, grain, dimensions, source fact, real/synthetic, domain owner and target. It finalizes the proposed definitions for the ambiguous KPIs: stockout rate, supplier performance score, supplier risk, operational efficiency, warehouse utilization.
- **Traceability matrix** (`rtm.csv`): business question → KPI → dashboard visual → warehouse fact/dimension → ERP table → source.
- **Non-functional requirements:** batch cadence, history depth, PII exclusion, row-level security, performance targets.
- **Business-rule configs, by domain:**
  - Ishan: `chart_of_accounts.csv`, `posting_rules.csv`
  - Akansha: `supplier_profiles.yaml`, covering tiers, lead-time distributions, on-time and quality profiles, price drift and payment terms
  - Niraj: `bom_templates.yaml`, `item_classification.csv`

## Exit criteria

- KPI dictionary signed off by all three (end of D3).
- Traceability matrix covers every KPI.
- All business-rule configs committed and reviewed by their domain expert (D4).

## Detailed plan

_To be written at kickoff (D1)._ The detailed plan will list numbered tasks. Each task names an owner, the files the task creates or changes, the inputs the task needs from earlier tasks, the outputs the task produces, the exact commands to run, and a verification step with the expected result.

## Why (key decisions)

- **The KPI dictionary is the contract.** The dimensional model, the generator's plausibility checks and the dashboard tie-outs are all built and tested against it.
- **Domain experts own their KPIs and rules.** Business rules live in config files that the generator reads, so a rule can change without a code change.
- **Hybrid make + buy** (team decision). Equipment-type lines are made in-house with BOMs. Brand-heavy lines (branded footwear and apparel, electronics, books, discs) are bought as finished merchandise.
- **Definitions stay within what the data supports.** Supplier risk is operational only, with no credit or default claims. Operational efficiency leaves out labor/machine-hour efficiency (OEE), since machine-level scheduling is out of scope.

## Verification results

_Filled in at phase end._

| Check | Result | Evidence | Date |
|---|---|---|---|
| | | | |

## Issues and open questions

_Record open business questions here, and how each was resolved._
