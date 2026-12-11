# Phase 6: Power BI Dashboards

| Status | Owner | Days | Depends on |
|---|---|---|---|
| Not started | Ishan Waghmare | D9–D15 | Phase 1 KPI dictionary; Phase 5 `rpt` views and tie-out queries |

Part of the [project plan](PROJECT_PLAN.md).

## Objective

Build one shared Power BI semantic model and the five dashboards, with every KPI tied out to an independent SQL query.

## Who does what

| Niraj (supply chain + platform) | Ishan (finance) | Akansha (procurement) |
|---|---|---|
| Supply Chain Performance; shared model skeleton (with Akansha); review of Inventory Analytics | Shared semantic model (owner from D10); Financial Performance; Executive Overview (coordinates, everyone adds tiles) | Procurement Analytics; Inventory Analytics; row-level security roles; user-acceptance testing |

## Timeline

| Day | Niraj | Ishan | Akansha |
|---|---|---|---|
| D9 | Shared model skeleton (conformed dimensions, sales + procure-to-pay facts) with Akansha; Supply Chain Performance page | | Procurement Analytics page; procurement KPI tie-outs |
| D10 | Supply Chain tie-outs | Semantic model v1: finance tables, model standards (naming, display folders, measure tables) | Procurement page finished; start Inventory Analytics (DC stock) |
| D11 | | Financial Performance page | Inventory Analytics page |
| D12 | | Executive Overview (everyone adds tiles) | Inventory page with raw materials and work-in-progress; RLS roles |
| D13 | | Financial page tie-outs | Inventory tie-outs (Niraj reviews); performance pass |
| D14 | All: tie out every KPI on all 5 dashboards for 3 sample months; fix defects; user-acceptance testing, led by Akansha | | |
| D15 | All: screenshots, recorded walkthrough, documentation | | |

## Scope and deliverables

- **One PBIP project in git** (`bi/powerbi/`): the model is stored as TMDL text files and the report pages in PBIR format. Each domain expert owns their measure table and page folders, which keeps git merges clean.
- **Semantic model:** import mode, on top of the `rpt` views. Measures include time intelligence (MTD/QTD/YTD, YoY, rolling 12 months) and a KPI targets table.
- **Pages:**

| Page | KPIs | Built by | Domain review |
|---|---|---|---|
| 1. Financial Performance | Total Revenue; Total Expenses; Gross Profit; Net Profit; Gross Profit Margin; Monthly Cash Flow; Budget vs Actual; Accounts Payable and Receivable | Ishan | Ishan |
| 2. Procurement Analytics | Total Procurement Spend; Supplier-wise Spend; Purchase Order Status; Purchase Price Variance; Supplier On-Time Delivery; Invoice Matching Exceptions; Supplier Performance Score | Akansha | Akansha |
| 3. Inventory Analytics | Inventory Value; Inventory Turnover; Stock Aging; Slow-Moving Inventory; Stockout Rate; Reorder Requirements; Warehouse Utilization | Akansha | Niraj |
| 4. Supply Chain Performance | Order Fulfillment Rate; Average Lead Time; On-Time Delivery; Shipping Costs; Supplier Reliability; Product Demand; Regional Performance | Niraj | Niraj |
| 5. Executive Overview | Revenue and Profitability; Procurement Spend; Inventory Investment; Cash Position; Supplier Risk; Operational Efficiency; Financial and Operational Trends | All (Ishan coordinates) | All |

KPI definitions come from the Phase 1 KPI dictionary (proposed definitions are in [PROJECT_PLAN.md Appendix A](PROJECT_PLAN.md#appendix-a-dashboard-kpi-list-from-the-teams-dashboard-plan)).

- **Features:**
  - drill-through from supplier to PO lines, and from item to movements
  - tooltips and a consistent theme
  - a footer marking which data is synthetic and which is DataCo
- **Row-level security (RLS):** a market-manager role filtered to one market; a finance role with no restriction.
- **Performance:** a pass with Performance Analyzer and DAX Studio.
- **KPI tie-out sheet:** dashboard value vs SQL tie-out query (from Phase 5) for 3 sample months, re-run after every slice, including after slice B.

## Exit criteria

- Every KPI on all five pages is tied out for 3 sample months.
- RLS has been tested with "View as".
- User-acceptance testing against the traceability matrix has passed.
- **Publishing:** publish to the Power BI Service if a Pro or Fabric-trial license is available. Otherwise deliver the PBIP files, screenshots and a recorded walkthrough.

## Detailed plan

_To be written the day before the phase starts (D8)._ The detailed plan will list numbered tasks. Each task names an owner, the files the task creates or changes, the inputs the task needs from earlier tasks, the outputs the task produces, the exact commands to run, and a verification step with the expected result.

## Why (key decisions)

- **PBIP with TMDL + PBIR.** Text-based model and page files can be reviewed and merged in git like code, so three people can work on one report.
- **One shared semantic model.** Every page uses the same measures, so a KPI means the same thing everywhere.
- **Import mode on `rpt` views.** It's fast, works offline on any VM, and the views shield the report from changes to warehouse tables.
- **Tie-outs as the definition of done.** A dashboard number only counts once an independent SQL query reproduces it.

## Verification results

_Filled in at phase end._

| Check | Result | Evidence | Date |
|---|---|---|---|
| | | | |

## Issues and open questions

_Record dashboard issues here, and any KPI definition changes (also update the KPI dictionary)._
