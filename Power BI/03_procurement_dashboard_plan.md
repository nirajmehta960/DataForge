# Procurement Analytics Dashboard Plan

**Purpose:**

a. Provide a **6-page** (+ 2 hidden drill-through pages + 1 custom tooltip page) procurement dashboard covering supplier spend, ABC/Pareto concentration, PO pipeline and open order ageing, supplier delivery reliability (OTD & actual vs expected lead time), quality rejections, purchase price trends, Purchase Price Variance (PPV), and three-way match exceptions.

b. Implement all 11 procurement KPIs (`KPI-PRO-01` through `KPI-PRO-11`) from [kpi_dictionary.csv](../docs/requirements/kpi_dictionary.csv) plus purchasing commitments (`KPI-FIN-11`) and purchasing budget tracking (`KPI-FIN-10`). `[Committed Spending]` and `[Purchasing Budget]` are defined once in `_Measures_Finance` ([02_finance_dashboard_plan.md](02_finance_dashboard_plan.md)). This plan references them and does not redefine them.

c. Demonstrate advanced Power BI features: **dynamic 80/20 Pareto chart**, **What-If weighted Supplier Composite Score**, **dual-axis PO ageing bands**, **two-tier drill-through** (`DT_Supplier_Profile` -> `DT_PO_Invoice_Detail`), and **inline SVG score bars**.

d. **Spend rule:** procurement spend always excludes `DUPLICATE` invoice lines (`is_duplicate_invoice = 1`). The tie-out target is **`243,917,186.29`**. `sql/dw/09_reconciliation_checks.sql` includes duplicates (`245,041,508.63`). The difference is the 47 duplicate lines (`1,124,322.34`).

e. **Default report filter:** `'Dim Date'[is_operating_period] = "2010-2019 Operating"` (the other value is `"Boundary Date"`, for 2009 and 2020).

Part of the [Power BI Master Plan](README.md). Sections labelled **Task** require action. Every other section is reference.

| Metadata | Value |
|---|---|
| Owner Role | Procurement lead |
| Pages | 6 visible + 2 hidden drill-through (`DT_Supplier_Profile`, `DT_PO_Invoice_Detail`) + 1 tooltip (`TT_Supplier_Summary`) |
| Measure Table | `_Measures_Procurement` |
| Fact Tables Used | `Fact Purchase Order`, `Fact Purchase Order Line`, `Fact Procure To Pay`, `Fact Goods Receipt Line`, `Fact Supplier Invoice Line`, `Fact Budget`, `Fact Production Order` (supplier delay days only) |
| Shared Measures | `[Committed Spending]`, `[Purchasing Budget]` from `_Measures_Finance` (plan 02) |

---

## 1. Page Architecture

| # | Page Name | Tab Visibility | Primary Business Question | Key Visuals |
|---|---|---|---|---|
| 1 | `Proc 01 - Overview` | Visible | How much are we spending, with whom, and are suppliers delivering on time and accurately? | 6 KPI cards (`Total Spend`, `Active Suppliers`, `Committed Spending`, `Supplier OTD %`, `Rejection Rate %`, `3-Way Match Exceptions`), Monthly Spend & YoY % combo chart, Spend by Category treemap, Purchasing Budget vs Actual + Committed bar (`KPI-FIN-10`), Supplier Composite Leaderboard Table (SVG score bars, composite score is beyond KPI scope and optional) |
| 2 | `Proc 02 - Spend & Pareto` | Visible | Which suppliers and categories represent 80% of our total purchasing spend? | **Dynamic Pareto Combo Chart** (Spend bars + Cumulative % line with 80% threshold line) and ABC Tier tagging (`A`: <=80%, `B`: 80-95%, `C`: >95%), both beyond KPI scope and optional (spend concentration is future scope, requirements 11q); Spend by Supplier Country donut, Spend by Department -> Category bar, Spend by Category x Year Heatmap Matrix |
| 3 | `Proc 03 - PO Pipeline` | Visible | Where do purchase orders stand, and how old are open/partially received orders? | Status KPI strip (`OPEN`, `PARTIALLY_RECEIVED`, `CLOSED`; `CANCELED` exists in `Dim Purchase Profile` but no PO has it), **Open Order Ageing Band Bar** (`0-30`, `31-60`, `61-90`, `90+ Days`), Expedited PO Cost & Count Trend, Open PO Action Table (drill-through to `DT_PO_Invoice_Detail`) |
| 4 | `Proc 04 - Supplier Quality` | Visible | Which suppliers arrive late or send rejected goods, and why? | **OTD % vs Rejection Rate % Quadrant Scatter Plot** (bubble size = Spend), Supplier Actual vs Expected Lead Time bar (expected = PO `expected_date_key` - `po_date_key`), Rejection Quantity by Reason Code (`DAMAGED`, `WRONG_SPEC`, `LATE_SHIPMENT`), Monthly OTD % & Rejection Trend |
| 5 | `Proc 05 - Price & PPV` | Visible | Are agreed purchase prices rising, and are suppliers billing what we agreed on the PO? | Weighted Avg Purchase Price Trend (filterable by `Item` / `Category`), **Monthly PPV Column Chart** (all non-zero PPV is unfavorable), Top 10 Items with Highest Price Variance, Price Drift YoY % Table |
| 6 | `Proc 06 - 3-Way Match` | Visible | Where do PO, goods receipt, and invoice disagree — and are there duplicate invoices? | Exception KPI strip (`MATCHED %`, `PRICE_VARIANCE`, `QTY_VARIANCE`, `BOTH_VARIANCE`, `DUPLICATE`), Duplicate Billed $ card, Exception Count & Dollar Value Stacked Bar by `match_status`, Monthly Exception Trend, **Audit Workbench Table** (PO price vs Invoiced price, PO-line accepted total vs Invoiced qty, Duplicate badge) |
| 7 | `DT_Supplier_Profile` | Hidden (`Drill-through`) | Everything about one supplier on a single page | Drill-through on `Dim Supplier[supplier_code]`; displays OTD %, Rejection %, PPV, Spend trend, Open POs, 3-Way Match status, and `[Manufacturing Delay Days]` caused by this supplier |
| 8 | `DT_PO_Invoice_Detail` | Hidden (`Drill-through`) | Line-by-line PO -> Receipt -> Invoice reconciliation | Drill-through on `'Fact Purchase Order Line'[po_number]` only; shows ordered vs accepted vs invoiced quantities, agreed vs billed prices, and variance breakdown per PO line |
| 9 | `TT_Supplier_Summary` | Hidden (`Tooltip`) | Hover card for any supplier visual | Compact `320 x 240` tooltip with Spend, OTD %, Rejection %, Avg Lead Time, and Exception Count |

---

## 2. Task — Create Calculated Columns, Ageing Bands, and What-If Weight Sliders

**Purpose:** Support open PO ageing bands (`KPI-PRO-05`), ABC spend tiering, and interactive Supplier Composite Score weights.

| Field | Value |
|---|---|
| Owner | Procurement lead |
| Files | `bi/powerbi/DataForge.SemanticModel/tables/` |
| Consumes | a. `Fact Purchase Order`, `Fact Goods Receipt Line`, `Fact Supplier Invoice Line` from [README.md](README.md) task 4.2 |
| Produces | a. `Open PO Age Days` and `PO Ageing Band` calculated columns<br>b. What-If weight parameters (`P_Weight_OTD`, `P_Weight_Quality`, `P_Weight_Price`)<br>c. Disconnected `Ref PO Ageing Sort` helper (if needed) |

### 2.1 Calculated Columns on `Fact Purchase Order`

*(Anchor date uses the latest PO/snapshot date in the dataset — `2019-12-31` — so historical 2010-2019 data always reports meaningful open-order age instead of adding 7+ years after 2019!)*

```dax
// Open PO Age Days (evaluated relative to 2019-12-31 reporting cutoff)
Open PO Age Days =
VAR _AsOf = DATE ( 2019, 12, 31 )
VAR _Status = RELATED ( 'Dim Purchase Profile'[po_status] )
RETURN
    IF (
        _Status IN { "OPEN", "PARTIALLY_RECEIVED" },
        MAX ( 0, DATEDIFF ( 'Fact Purchase Order'[po_date], _AsOf, DAY ) ),
        BLANK ()
    )

PO Ageing Band =
VAR _Age = 'Fact Purchase Order'[Open PO Age Days]
RETURN
    SWITCH (
        TRUE (),
        ISBLANK ( _Age ), "Closed / Canceled",
        _Age <= 30,       "0-30 Days",
        _Age <= 60,       "31-60 Days",
        _Age <= 90,       "61-90 Days",
        "90+ Days"
    )

PO Ageing Sort =
SWITCH (
    'Fact Purchase Order'[PO Ageing Band],
    "0-30 Days",         1,
    "31-60 Days",        2,
    "61-90 Days",        3,
    "90+ Days",          4,
    5
)
```

Sort `PO Ageing Band` by `PO Ageing Sort`.

**Data reality:** all 95 open POs (90 `OPEN`, 5 `PARTIALLY_RECEIVED`) were raised between `2019-11-01` and `2019-12-31`, so their age is `0`-`60` days. The `61-90 Days` and `90+ Days` bands are empty. Open-PO cards are blank when the date filter ends before November 2019. Keep the bands; they are part of `KPI-PRO-05`.

### 2.2 What-If Parameters for Supplier Composite Score

Create three Numeric Range parameters (**Modeling -> New parameter -> Numeric range**) for an interactive **analytical** supplier score (clearly labelled as user-weighted composite score, not a fixed company target). The `KPI-PRO-10` note in `kpi_dictionary.csv` calls a combined supplier score future scope (requirements 11p), so label every score visual **"Beyond KPI scope (optional)"**:

| # | Parameter Name | Min | Max | Step | Default | Meaning |
|---|---|---|---|---|---|---|
| a | `P_Weight_OTD` | `0` | `100` | `5` | `45` | Weight given to On-Time Delivery % |
| b | `P_Weight_Quality` | `0` | `100` | `5` | `35` | Weight given to Acceptance Rate (`1 - Rejection Rate`) |
| c | `P_Weight_Price` | `0` | `100` | `5` | `20` | Weight given to Invoice Match Accuracy (`MATCHED` share) |

*(Formula normalizes automatically by dividing by total active weights, so scores always scale cleanly from `0` to `100` even if sliders do not sum to 100!)*

### 2.3 Verification

a. Check `Fact Purchase Order[PO Ageing Band]` shows only `0-30 Days`, `31-60 Days`, and `Closed / Canceled` in the current data (`61-90 Days` and `90+ Days` are valid but empty).

b. Confirm the normalized composite score stays between `0` and `100` when adjusting `P_Weight_OTD`.

---

## 3. Task — Create Procurement DAX Measures (`_Measures_Procurement`)

**Purpose:** Implement `KPI-PRO-01` through `KPI-PRO-11`, dynamic Pareto cumulative share, ABC classification, and SVG score bars.

| Field | Value |
|---|---|
| Owner | Procurement lead |
| Files | `bi/powerbi/DataForge.SemanticModel/tables/_Measures_Procurement.tmdl` |
| Consumes | a. `Fact Supplier Invoice Line`, `Fact Purchase Order`, `Fact Purchase Order Line`, `Fact Procure To Pay`, `Fact Goods Receipt Line`, `Fact Budget`, `Fact Production Order`<br>b. `[Committed Spending]` and `[Purchasing Budget]` from `_Measures_Finance` ([02_finance_dashboard_plan.md](02_finance_dashboard_plan.md)) |
| Produces | a. Governed DAX measures organized in 6 display folders |

### 3.1 Display Folder: `01 Spend`

```dax
// KPI-PRO-01: Billed supplier spend (invoice lines, not POs; duplicate -DUP invoices excluded)
Total Procurement Spend =
CALCULATE (
    SUM ( 'Fact Supplier Invoice Line'[line_amount] ),
    'Fact Supplier Invoice Line'[is_duplicate_invoice] = FALSE ()
)

// KPI-PRO-02: Share of total spend
Supplier Spend Share % =
DIVIDE (
    [Total Procurement Spend],
    CALCULATE ( [Total Procurement Spend], ALL ( 'Dim Supplier' ) )
)

// Beyond KPI scope (optional): spend concentration is future scope (KPI-PRO-02 note, requirements 11q)
// Dynamic Pareto Cumulative Spend % across selected suppliers
Supplier Cumulative Spend % =
VAR _CurrentSpend = [Total Procurement Spend]
VAR _AllSuppliers =
    FILTER (
        ALLSELECTED ( 'Dim Supplier'[supplier_name] ),
        [Total Procurement Spend] > 0
    )
VAR _CumSpend =
    SUMX (
        FILTER ( _AllSuppliers, [Total Procurement Spend] >= _CurrentSpend ),
        [Total Procurement Spend]
    )
VAR _TotalSpend =
    SUMX ( _AllSuppliers, [Total Procurement Spend] )
RETURN
    IF ( _CurrentSpend > 0, DIVIDE ( _CumSpend, _TotalSpend ) )

// Dynamic ABC Tier Tagging
Supplier ABC Tier =
VAR _Cum = [Supplier Cumulative Spend %]
RETURN
    SWITCH (
        TRUE (),
        ISBLANK ( _Cum ), BLANK (),
        _Cum <= 0.80,     "A (Top 80%)",
        _Cum <= 0.95,     "B (Next 15%)",
        "C (Tail 5%)"
    )

Active Suppliers =
DISTINCTCOUNT ( 'Fact Supplier Invoice Line'[supplier_key] )

// KPI-FIN-10: Purchasing budget used by invoiced spend + open commitments.
// [Purchasing Budget] and [Committed Spending] are defined in _Measures_Finance (plan 02).
Purchasing Budget Used % =
DIVIDE ( [Total Procurement Spend] + [Committed Spending], [Purchasing Budget] )
```

**Spend rule:** `[Total Procurement Spend]` excludes `DUPLICATE` invoice lines. All-years total = `243,917,186.29`.

**Committed Spending (`KPI-FIN-11`):** use `[Committed Spending]` from `_Measures_Finance`. Do not redefine it here. All-years value = `2,577,982.66` (`OPEN` `2,509,769.26` + `PARTIALLY_RECEIVED` `68,213.40`).

**Purchasing budget (`KPI-FIN-10`):** `Fact Budget` has 120 monthly `PURCHASING` rows (2010-01 to 2019-12), total `242,597,154.61`. 2019 budget = `31,315,992.52`; 2019 spend = `31,591,744.12`.

### 3.2 Display Folder: `02 PO Pipeline`

```dax
// KPI-PRO-04
PO Count =
COUNTROWS ( 'Fact Purchase Order' )

PO Ordered Value =
SUM ( 'Fact Purchase Order'[ordered_value] )

Open PO Count =
CALCULATE (
    COUNTROWS ( 'Fact Purchase Order' ),
    'Dim Purchase Profile'[is_open] = TRUE ()
)

Open PO Value =
CALCULATE (
    SUM ( 'Fact Purchase Order'[ordered_value] ),
    'Dim Purchase Profile'[is_open] = TRUE ()
)

// KPI-PRO-05
Avg Open Order Age (Days) =
CALCULATE (
    AVERAGE ( 'Fact Purchase Order'[Open PO Age Days] ),
    'Dim Purchase Profile'[is_open] = TRUE ()
)

Expedited PO Count =
CALCULATE (
    COUNTROWS ( 'Fact Purchase Order' ),
    'Fact Purchase Order'[is_expedited] = TRUE ()
)

Expedited PO Cost =
SUM ( 'Fact Purchase Order'[expedite_cost] )
```

### 3.3 Display Folder: `03 Delivery & Quality`

```dax
// KPI-PRO-08: Supplier On-Time Delivery %
Supplier OTD % =
DIVIDE (
    CALCULATE (
        COUNTROWS ( 'Fact Goods Receipt Line' ),
        'Fact Goods Receipt Line'[is_on_time] = TRUE ()
    ),
    COUNTROWS ( 'Fact Goods Receipt Line' )
)

// KPI-PRO-09: Actual vs Expected Lead Time
Avg Supplier Lead Time (Days) =
AVERAGE ( 'Fact Goods Receipt Line'[lead_time_days] )

// No agreed (supplier_item) lead time is exposed in rpt.
// Expected lead time is derived per PO: expected_date_key - po_date.
Avg Expected Lead Time (Days) =
AVERAGEX (
    FILTER ( 'Fact Purchase Order', 'Fact Purchase Order'[expected_date_key] > 0 ),
    VAR _K = 'Fact Purchase Order'[expected_date_key]
    VAR _Exp = DATE ( INT ( _K / 10000 ), MOD ( INT ( _K / 100 ), 100 ), MOD ( _K, 100 ) )
    RETURN DATEDIFF ( 'Fact Purchase Order'[po_date], _Exp, DAY )
)

// Never below 0: early receipts are stored as 0, so this shows lateness only
Avg Days Late vs Expected =
AVERAGE ( 'Fact Goods Receipt Line'[days_late_vs_expected] )

// KPI-PRO-10: Supplier Rejection Rate %
Received Qty =
SUM ( 'Fact Goods Receipt Line'[received_quantity] )

Rejected Qty =
SUM ( 'Fact Goods Receipt Line'[rejected_quantity] )

Accepted Qty =
SUM ( 'Fact Goods Receipt Line'[accepted_quantity] )

Supplier Rejection Rate % =
DIVIDE ( [Rejected Qty], [Received Qty] )

Supplier Acceptance Rate % =
1 - [Supplier Rejection Rate %]

// DT_Supplier_Profile: production delay days caused by a supplier.
// Supplier filter flows through the active delay_supplier_key relationship.
// Dated by planned start (same rule as KPI-SCO-09 / KPI-SCO-10 in README 4.2.3).
Manufacturing Delay Days =
CALCULATE (
    SUM ( 'Fact Production Order'[delay_days] ),
    USERELATIONSHIP ( 'Dim Date'[date_key], 'Fact Production Order'[planned_start_date_key] ),
    'Fact Production Order'[delay_supplier_key] <> -1
)

Supplier-Delayed Production Orders =
CALCULATE (
    COUNTROWS ( 'Fact Production Order' ),
    USERELATIONSHIP ( 'Dim Date'[date_key], 'Fact Production Order'[planned_start_date_key] ),
    'Fact Production Order'[delay_supplier_key] <> -1
)
```

*(All years: 217 supplier-delayed production orders, `14,856` delay days, all with `delay_reason_code = "MATERIAL_SHORTAGE"`. Rows with `delay_supplier_key = -1` are excluded.)*

### 3.4 Display Folder: `04 Price & PPV`

```dax
// KPI-PRO-06: Purchase Price Variance (positive = billed higher than PO -> unfavorable)
// Data reality: every non-zero PPV line is positive (435 lines, none negative), so all PPV is unfavorable
Purchase Price Variance $ =
CALCULATE (
    SUM ( 'Fact Supplier Invoice Line'[price_variance_amount] ),
    'Fact Supplier Invoice Line'[is_duplicate_invoice] = FALSE ()
)

PPV % of Spend =
DIVIDE ( [Purchase Price Variance $], [Total Procurement Spend] )

// KPI-PRO-07: Weighted Average Agreed PO Unit Price
Weighted Avg PO Unit Price =
DIVIDE (
    SUMX (
        'Fact Purchase Order Line',
        'Fact Purchase Order Line'[ordered_quantity] * 'Fact Purchase Order Line'[unit_price]
    ),
    SUM ( 'Fact Purchase Order Line'[ordered_quantity] )
)

// Unit Price YoY % (for spotting inflation/drift across 2010-2019)
PO Unit Price YoY % =
VAR _PY =
    CALCULATE (
        [Weighted Avg PO Unit Price],
        SAMEPERIODLASTYEAR ( 'Dim Date'[full_date] )
    )
RETURN
    DIVIDE ( [Weighted Avg PO Unit Price] - _PY, _PY )
```

### 3.5 Display Folder: `05 Three-Way Match` (`KPI-PRO-11`)

```dax
Invoice Line Count =
COUNTROWS ( 'Fact Supplier Invoice Line' )

Three-Way Match Exception Count =
CALCULATE (
    COUNTROWS ( 'Fact Supplier Invoice Line' ),
    'Fact Supplier Invoice Line'[match_status] <> "MATCHED"
)

Three-Way Match Exception Value =
CALCULATE (
    SUMX (
        'Fact Supplier Invoice Line',
        ABS ( 'Fact Supplier Invoice Line'[price_variance_amount] )
            + ABS ( 'Fact Supplier Invoice Line'[quantity_variance_amount] )
    ),
    'Fact Supplier Invoice Line'[match_status] <> "MATCHED"
)

Three-Way Match Accuracy % =
DIVIDE (
    CALCULATE (
        COUNTROWS ( 'Fact Supplier Invoice Line' ),
        'Fact Supplier Invoice Line'[match_status] = "MATCHED"
    ),
    [Invoice Line Count]
)

Duplicate Invoice Count =
CALCULATE (
    COUNTROWS ( 'Fact Supplier Invoice Line' ),
    'Fact Supplier Invoice Line'[is_duplicate_invoice] = TRUE ()
)

Quantity Variance $ =
SUM ( 'Fact Supplier Invoice Line'[quantity_variance_amount] )

// DUPLICATE lines carry 0 price and quantity variance, so the exception value misses them.
// This shows the money billed twice (47 lines, 1,124,322.34).
Duplicate Billed $ =
CALCULATE (
    SUM ( 'Fact Supplier Invoice Line'[line_amount] ),
    'Fact Supplier Invoice Line'[is_duplicate_invoice] = TRUE ()
)
```

#### `DT_PO_Invoice_Detail` measures (same folder)

Invoice and receipt lines have no `po_number`, and there are no fact-to-fact relationships. The page filters `'Fact Purchase Order Line'[po_number]`. These measures pass the visible `po_line_id` values to the receipt and invoice facts with `TREATAS`. `REMOVEFILTERS ( 'Dim Date' )` stops a date filter on the receipt or invoice date from hiding lines of the selected PO. A fact filter does not reach the dimensions, so header values are measures, not dimension columns.

```dax
// Header values (cards)
DT PO Number =
SELECTEDVALUE ( 'Fact Purchase Order Line'[po_number] )

DT PO Date =
MAXX ( 'Fact Purchase Order Line', RELATED ( 'Dim Date'[full_date] ) )

DT PO Supplier =
MAXX ( 'Fact Purchase Order Line', RELATED ( 'Dim Supplier'[supplier_name] ) )

DT PO Location =
MAXX ( 'Fact Purchase Order Line', RELATED ( 'Dim Location'[location_code] ) )

DT PO Status =
MAXX ( 'Fact Purchase Order Line', RELATED ( 'Dim Purchase Profile'[po_status] ) )

DT Invoice Numbers =
CALCULATE (
    CONCATENATEX (
        VALUES ( 'Fact Supplier Invoice Line'[supplier_invoice_number] ),
        'Fact Supplier Invoice Line'[supplier_invoice_number],
        ", "
    ),
    TREATAS ( VALUES ( 'Fact Purchase Order Line'[po_line_id] ), 'Fact Supplier Invoice Line'[po_line_id] ),
    REMOVEFILTERS ( 'Dim Date' )
)

// Line values (table rows = 'Fact Purchase Order Line'[po_line_id])
DT Ordered Qty =
SUM ( 'Fact Purchase Order Line'[ordered_quantity] )

DT PO Unit Price =
MAX ( 'Fact Purchase Order Line'[unit_price] )

DT Accepted Qty =
CALCULATE (
    SUM ( 'Fact Goods Receipt Line'[accepted_quantity] ),
    TREATAS ( VALUES ( 'Fact Purchase Order Line'[po_line_id] ), 'Fact Goods Receipt Line'[po_line_id] ),
    REMOVEFILTERS ( 'Dim Date' )
)

DT Rejected Qty =
CALCULATE (
    SUM ( 'Fact Goods Receipt Line'[rejected_quantity] ),
    TREATAS ( VALUES ( 'Fact Purchase Order Line'[po_line_id] ), 'Fact Goods Receipt Line'[po_line_id] ),
    REMOVEFILTERS ( 'Dim Date' )
)

// Excludes DUPLICATE lines (spend rule)
DT Invoiced Qty =
CALCULATE (
    SUM ( 'Fact Supplier Invoice Line'[invoiced_quantity] ),
    TREATAS ( VALUES ( 'Fact Purchase Order Line'[po_line_id] ), 'Fact Supplier Invoice Line'[po_line_id] ),
    'Fact Supplier Invoice Line'[is_duplicate_invoice] = FALSE (),
    REMOVEFILTERS ( 'Dim Date' )
)

DT Invoiced Amount =
CALCULATE (
    [Total Procurement Spend],
    TREATAS ( VALUES ( 'Fact Purchase Order Line'[po_line_id] ), 'Fact Supplier Invoice Line'[po_line_id] ),
    REMOVEFILTERS ( 'Dim Date' )
)

DT Avg Billed Unit Price =
DIVIDE ( [DT Invoiced Amount], [DT Invoiced Qty] )

DT Variance $ =
CALCULATE (
    SUMX (
        'Fact Supplier Invoice Line',
        'Fact Supplier Invoice Line'[price_variance_amount]
            + 'Fact Supplier Invoice Line'[quantity_variance_amount]
    ),
    TREATAS ( VALUES ( 'Fact Purchase Order Line'[po_line_id] ), 'Fact Supplier Invoice Line'[po_line_id] ),
    REMOVEFILTERS ( 'Dim Date' )
)

DT Duplicate Lines =
CALCULATE (
    COUNTROWS ( 'Fact Supplier Invoice Line' ),
    TREATAS ( VALUES ( 'Fact Purchase Order Line'[po_line_id] ), 'Fact Supplier Invoice Line'[po_line_id] ),
    'Fact Supplier Invoice Line'[is_duplicate_invoice] = TRUE (),
    REMOVEFILTERS ( 'Dim Date' )
)
```

### 3.6 Display Folder: `06 Supplier Score` (Interactive Composite Score + Inline SVG Bar — beyond KPI scope, optional)

```dax
Supplier Composite Score =
VAR _WOTD = 'P_Weight_OTD'[P_Weight_OTD Value]
VAR _WQual = 'P_Weight_Quality'[P_Weight_Quality Value]
VAR _WPrice = 'P_Weight_Price'[P_Weight_Price Value]
VAR _WSum = _WOTD + _WQual + _WPrice
VAR _Score =
    DIVIDE (
        ( [Supplier OTD %] * _WOTD )
            + ( [Supplier Acceptance Rate %] * _WQual )
            + ( [Three-Way Match Accuracy %] * _WPrice ),
        _WSum
    ) * 100
RETURN
    IF ( NOT ISBLANK ( [Received Qty] ), _Score )

// Inline SVG Progress Bar (Set Data Category = Image URL)
Supplier Score Bar SVG =
VAR _Val = COALESCE ( [Supplier Composite Score], 0 )
VAR _Color =
    SWITCH (
        TRUE (),
        _Val >= 92, "%232E7D32",
        _Val >= 85, "%23D97706",
        "%23B91C1C"
    )
VAR _W = FORMAT ( _Val, "0.0" )
RETURN
    "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='110' height='18' viewBox='0 0 110 18'>"
        & "<rect x='0' y='3' width='100' height='12' rx='3' fill='%23E2E8F0'/>"
        & "<rect x='0' y='3' width='" & _W & "' height='12' rx='3' fill='" & _Color & "'/></svg>"
```

### 3.7 Verification

a. Check `[Total Procurement Spend]` matches `SELECT SUM(line_amount) FROM dw.fact_supplier_invoice_line WHERE is_duplicate_invoice = 0;` = **`243,917,186.29`**. Do not compare it with `09_reconciliation_checks.sql`, which includes duplicates (`245,041,508.63`; difference `1,124,322.34` = `[Duplicate Billed $]`).

d. Check `[Committed Spending]` (from plan 02) = `2,577,982.66`, `[Manufacturing Delay Days]` = `14,856` and `[Duplicate Billed $]` = `1,124,322.34` with no date filter.

e. Open `DT_PO_Invoice_Detail` for one PO from the Open PO table and one closed PO. Check `[DT Accepted Qty]` and `[DT Invoiced Qty]` against `SELECT po_line_id, SUM(accepted_quantity) FROM rpt.vw_fact_goods_receipt_line WHERE po_line_id IN (...) GROUP BY po_line_id;` and the same on `rpt.vw_fact_supplier_invoice_line`.

b. Check `[Supplier Rejection Rate %]` across 2010–2019 matches **`~1.49%`** (verified during dataset validation).

c. Check `[Three-Way Match Accuracy %]` + exception categories add up to `100.0%` of `[Invoice Line Count]`.

---

## 4. Visual-by-Visual Page Layout Specification

### 4.1 Page 1: `Proc 01 - Overview`

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **6 New KPI Cards** | `[Total Procurement Spend]`, `[Active Suppliers]`, `[Committed Spending]` (from `_Measures_Finance`), `[Supplier OTD %]`, `[Supplier Rejection Rate %]`, `[Three-Way Match Exception Count]` | YoY % reference labels; invert semantic color on Rejection % and Exception Count. Spend card subtitle: "Excludes duplicate invoices". |
| b | **Combo Chart** | X-axis: `Dim Date` hierarchy; Column: `[Total Procurement Spend]`; Line: `YoY %` (via `CG Time Intelligence`) | Drill-down enabled (`Year -> Quarter -> Month`). |
| c | **Treemap (`KPI-PRO-03`)** | Group: `Dim Item[category_name]`; Details: `item_type`; Values: `[Total Procurement Spend]` | Cross-filters leaderboard and trend. |
| d | **Clustered Bar (`KPI-FIN-10`)** | Y-axis: `Dim Date[year]`; Bars: `[Purchasing Budget]` (from `_Measures_Finance`), `[Total Procurement Spend]`; Tooltip: `[Committed Spending]`, `[Purchasing Budget Used %]` | Red label when `[Purchasing Budget Used %] > 100%`. 2019: budget `31,315,992.52`, spend `31,591,744.12`. |
| e | **Supplier Leaderboard Table** | `supplier_code`, `supplier_name`, `[Total Procurement Spend]`, `[Supplier OTD %]`, `[Supplier Rejection Rate %]`, `[Supplier Composite Score]`, `[Supplier Score Bar SVG]` | Score columns titled "Beyond KPI scope (optional)". Sorted by Spend or Score; **hover tooltip `TT_Supplier_Summary`** + **right-click drill-through to `DT_Supplier_Profile`** (`supplier_code` must be in the visual). |

### 4.2 Page 2: `Proc 02 - Spend & Pareto` (`KPI-PRO-02`, `KPI-PRO-03`)

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **Dynamic Pareto Combo Chart** (beyond KPI scope, optional) | X-axis: `Dim Supplier[supplier_name]` (sorted descending by Spend); Column: `[Total Procurement Spend]`; Line: `[Supplier Cumulative Spend %]`; Tooltip: `[Supplier Spend Share %]` | Title note "Beyond KPI scope (optional)". Dashed horizontal reference line at **`80%`**; bar color rule highlights ABC Tier `A` (`#1B365D`), `B` (`#008080`), `C` (`#94A3B8`). |
| b | **Donut Chart** | Legend: `Dim Supplier[country_code]` (supplier origin); Values: `[Total Procurement Spend]` | Shows domestic vs international sourcing mix. |
| c | **Horizontal Bar Chart** | Y-axis: `Dim Item[product_department_name] -> category_name`; X-axis: `[Total Procurement Spend]` | Drill-down hierarchy enabled. |
| d | **Heatmap Matrix** | Rows: `category_name`; Columns: `Dim Date[year]`; Values: `[Total Procurement Spend]` | Color scale white -> navy; spot categories growing fastest over 2010–2019. |

### 4.3 Page 3: `Proc 03 - PO Pipeline` (`KPI-PRO-04`, `KPI-PRO-05`)

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **4 Status Cards** | `[PO Count]`, `[Open PO Count]`, `[Open PO Value]`, `[Avg Open Order Age (Days)]` | Filtered by `po_status` slicer chips (`OPEN`, `PARTIALLY_RECEIVED`, `CLOSED`). No PO has `CANCELED`, so leave it out. Open-PO cards are blank before November 2019. |
| b | **Stacked Bar Chart** | Y-axis: `Dim Purchase Profile[po_status]`; X-axis: `[PO Ordered Value]`; Legend: `Dim Location[location_code]` | Color-coded by Plant vs DCs. |
| c | **Column Chart (Ageing Bands)** | X-axis: `Fact Purchase Order[PO Ageing Band]` (sorted `1..4`); Y-axis: `[Open PO Count]` (tooltip: `[Open PO Value]`) | Amber/Red gradient from `0-30 Days` to `90+ Days`; excludes `Closed / Canceled`. Show empty bands; `61-90` and `90+` are empty in the current data. |
| d | **Open PO Action Table** | `Fact Purchase Order Line[po_number]`, `Dim Date[full_date]` (PO date), `supplier_name`, `location_code`, `po_status`, `item_code`, `ordered_quantity`, `[DT Accepted Qty]`, `[DT Invoiced Qty]` | Filter `Dim Purchase Profile[is_open] = TRUE`. Built on `Fact Purchase Order Line` so `po_number` is the drill-through field. Right-click drill-through to **`DT_PO_Invoice_Detail`**. Header columns (`PO Ageing Band`, `[PO Ordered Value]`, `[Expedited PO Cost]`) stay in visual (c) and the cards, because `Fact Purchase Order` and `Fact Purchase Order Line` are not related. |

### 4.4 Page 4: `Proc 04 - Supplier Quality` (`KPI-PRO-08`, `KPI-PRO-09`, `KPI-PRO-10`)

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **3 What-If Weight Sliders** (beyond KPI scope, optional) | `P_Weight_OTD`, `P_Weight_Quality`, `P_Weight_Price` (collapsible panel via bookmark!) | Updates `[Supplier Composite Score]` live across Overview and Quality pages. |
| b | **Quadrant Scatter Chart** | Details: `Dim Supplier[supplier_name]`; X-axis: `[Supplier OTD %]`; Y-axis: `[Supplier Rejection Rate %]`; Size: `[Total Procurement Spend]` | Median reference lines divide suppliers into **Strategic Partners** (high OTD, low rej), **Watch List**, and **Risk Vendors** (low OTD, high rej). |
| c | **Clustered Bar (Lead Time, `KPI-PRO-09`)** | Y-axis: `Dim Supplier[supplier_name]` (Top 15 slowest); X-axis: `[Avg Supplier Lead Time (Days)]` (actual), `[Avg Expected Lead Time (Days)]` (expected) | No agreed lead time exists in `rpt`; expected = PO `expected_date_key` - `po_date` (all years: expected `33.1` days, actual `37.0` days). Color rule on `[Avg Days Late vs Expected]`: `>0` = `#B91C1C`, `=0` = `#2E7D32`. The column is never below 0. |
| d | **Stacked Bar (Rejection Reasons)** | Y-axis: `Dim Reason Code[reason_code]` (`DAMAGED`, `WRONG_SPEC`, `LATE_SHIPMENT`); X-axis: `[Rejected Qty]` | Visual filter `Dim Reason Code[reason_category] = "RECEIPT_REJECTION"` (hides the `NONE` row). Click a reason to cross-filter supplier scatter. |
| e | **Combo Trend** | X-axis: `Dim Date` hierarchy; Columns: `[Received Qty]`; Lines: `[Supplier OTD %]`, `[Supplier Rejection Rate %]` | Tracks seasonal delivery reliability shifts. |

### 4.5 Page 5: `Proc 05 - Price & PPV` (`KPI-PRO-06`, `KPI-PRO-07`)

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **4 KPI Cards** | `[Weighted Avg PO Unit Price]`, `[PO Unit Price YoY %]`, `[Purchase Price Variance $]`, `[PPV % of Spend]` | PPV > 0 colored red (paid above PO); PPV < 0 colored green (favorable). In this data all non-zero PPV is unfavorable, so green never shows. |
| b | **Line Chart (`KPI-PRO-07`)** | X-axis: `Dim Date[year_month]`; Y-axis: `[Weighted Avg PO Unit Price]`; Legend: top selected items | Dynamic title reminds users to pick a Category or Item when lines overlap; per item the synthetic price drift is about 2–3%/yr (average about 2.5%). The all-items line is mix-driven and less smooth. |
| c | **Column Chart (Monthly PPV)** | X-axis: `Dim Date[year_month]`; Y-axis: `[Purchase Price Variance $]` | Bar color rule: `>0` = `#B91C1C`, `<0` = `#2E7D32` (all bars are red in current data). |
| d | **Variance Drivers Table** | `item_code`, `item_name`, `category_name`, `[Weighted Avg PO Unit Price]`, `[PO Unit Price YoY %]`, `[Purchase Price Variance $]`, `[PPV % of Spend]` | Data bars on PPV `$`. |

### 4.6 Page 6: `Proc 06 - 3-Way Match` (`KPI-PRO-11`)

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **6 Status Cards** | `[Three-Way Match Accuracy %]`, `[Three-Way Match Exception Count]`, `[Three-Way Match Exception Value]`, `[Quantity Variance $]`, `[Duplicate Invoice Count]`, `[Duplicate Billed $]` | Red accent on the two duplicate cards. Duplicate lines have 0 variance value, so `[Duplicate Billed $]` (`1,124,322.34`, 47 lines) shows their money. |
| b | **Stacked Column Chart** | X-axis: `Fact Supplier Invoice Line[match_status]`; Y-axis: `[Invoice Line Count]` (tooltip: `[Three-Way Match Exception Value]`) | Distinct colors: `MATCHED` (`#2E7D32`), `PRICE_VARIANCE` (`#D97706`), `QTY_VARIANCE` (`#008080`), `BOTH_VARIANCE` (`#B91C1C`), `DUPLICATE` (`#7F1D1D`). |
| c | **Monthly Exception Trend** | X-axis: `Dim Date` hierarchy; Y-axis: `[Three-Way Match Exception Count]`; Legend: `match_status` (filtered `<> "MATCHED"`) | Monitors AP control stability over time. |
| d | **Audit Workbench Table** | `supplier_invoice_number`, `po_line_id`, `Dim Date[full_date]` (invoice date; active on `invoice_date_key`), `supplier_code`, `supplier_name`, `item_code`, `match_status`, `invoiced_quantity`, `accepted_qty_total` (display name **"PO-line accepted total"**), `invoiced_unit_price`, `po_unit_price`, `price_variance_amount`, `quantity_variance_amount`, `is_duplicate_invoice` | Filter chip for `Show Exceptions Only` (`match_status <> "MATCHED"`). `accepted_qty_total` is the accepted total for the whole PO line. 1,381 PO lines are billed on more than one (non-duplicate) invoice line, so do not compare it with one invoice line's quantity; compare at PO-line level in `DT_PO_Invoice_Detail`. Invoice lines have no `po_number`, so this table cannot drill to `DT_PO_Invoice_Detail`; use `po_line_id` to find the PO. Right-click drill-through to `DT_Supplier_Profile` works. |

### 4.7 Hidden Drill-Through Pages

a. **`DT_Supplier_Profile`:** Target field = `Dim Supplier[supplier_code]`. Displays supplier metadata (`country_code`, `classification`, `payment_terms_days`), 5 KPI cards (`[Total Procurement Spend]`, `[Supplier OTD %]`, `[Supplier Rejection Rate %]`, `[Supplier Composite Score]` (optional), `[Manufacturing Delay Days]` with `[Supplier-Delayed Production Orders]` as subtitle), 10-year spend/OTD trend, and top purchased items. Back arrow button top-left.

b. **`DT_PO_Invoice_Detail`:** Target field = `'Fact Purchase Order Line'[po_number]` only. Source visuals must use this column (the Open PO Action Table on page 3 does). There is no drill on `supplier_invoice_number`.
- Header cards (measures, because the fact filter does not reach the dimensions): `[DT PO Number]`, `[DT PO Date]`, `[DT PO Supplier]`, `[DT PO Location]`, `[DT PO Status]`, `[DT Invoice Numbers]`.
- Line table: rows `'Fact Purchase Order Line'[po_line_id]`, `Dim Item[item_code]`; values `[DT Ordered Qty]`, `[DT Accepted Qty]`, `[DT Rejected Qty]`, `[DT Invoiced Qty]`, `[DT PO Unit Price]`, `[DT Avg Billed Unit Price]`, `[DT Variance $]`, `[DT Duplicate Lines]`.
- Receipt and invoice values reach the PO lines only through `TREATAS` on `po_line_id` (see 3.5).

---

## 5. Verification & SQL Tie-Out

| # | Check | Sample Period | SQL Query (`DF_DW`) | Expected Result |
|---|---|---|---|---|
| a | `Total Procurement Spend` | `2014-06`, `2017-11`, `2019-12` | `SELECT SUM(line_amount) FROM dw.fact_supplier_invoice_line f JOIN dw.dim_date d ON d.date_key=f.invoice_date_key WHERE f.is_duplicate_invoice = 0 AND d.year_month IN ('2014-06','2017-11','2019-12');` | `0.00` diff (`1,476,564.69`, `2,827,382.35`, `2,512,532.33`); all years `243,917,186.29` |
| b | `Supplier Rejection Rate %` | `2010-2019` | `SELECT 100.0 * SUM(rejected_quantity) / NULLIF(SUM(received_quantity),0) FROM dw.fact_goods_receipt_line;` | Exact match (`1.49%`) |
| c | `3-Way Match` breakdown | `2010-2019` | Script `sql/dw/09_reconciliation_checks.sql` Grid 3 | Exact match on count & variance value per `match_status` (`MATCHED` 10,493; `PRICE_VARIANCE` 413; `QTY_VARIANCE` 333; `BOTH_VARIANCE` 22; `DUPLICATE` 47). Its spend total includes duplicates, so it is `1,124,322.34` above `[Total Procurement Spend]`. |
| d | `Purchase Price Variance $` | `2019` | `SELECT SUM(price_variance_amount) FROM dw.fact_supplier_invoice_line f JOIN dw.dim_date d ON d.date_key=f.invoice_date_key WHERE f.is_duplicate_invoice = 0 AND d.year=2019;` | `0.00` diff (`103,774.13`) |
| e | `Committed Spending` (plan 02) | All years | `SELECT SUM(p.committed_value) FROM rpt.vw_fact_procure_to_pay p JOIN rpt.vw_dim_purchase_profile pp ON pp.purchase_profile_key=p.purchase_profile_key WHERE pp.is_open = 1;` | `2,577,982.66` |
| f | `Purchasing Budget Used %` | `2019` | `SELECT SUM(budget_amount) FROM rpt.vw_fact_budget WHERE budget_type='PURCHASING' AND budget_date_key BETWEEN 20190101 AND 20191231;` | Budget `31,315,992.52`; 120 `PURCHASING` rows in all, total `242,597,154.61` |
| g | `Manufacturing Delay Days` | All years | `SELECT COUNT(*), SUM(delay_days) FROM rpt.vw_fact_production_order WHERE delay_supplier_key <> -1;` | `217` orders, `14,856` days |
| h | `Duplicate Billed $` | All years | `SELECT COUNT(*), SUM(line_amount) FROM rpt.vw_fact_supplier_invoice_line WHERE is_duplicate_invoice = 1;` | `47` lines, `1,124,322.34` |
