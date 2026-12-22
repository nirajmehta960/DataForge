# Executive Overview Dashboard Plan

**Purpose:**

a. Provide leadership with a **4-page** (+ 1 custom tooltip page) cross-functional dashboard uniting Revenue, Profitability, Procurement Spend, Production Output, Inventory Investment, Supplier Delay Risk, and Operational Health.

b. Reuse governed measures from Finance, Procurement, Inventory, Supply Chain, and Manufacturing measure tables inside `_Measures_Executive` so every KPI agrees across the entire DataForge suite.

c. Deliver `KPI-EXE-01` through `KPI-EXE-06` from [kpi_dictionary.csv](../docs/requirements/kpi_dictionary.csv) using **indexed multi-fact trends (base month = 100, default base `2011-01`)**, **SVG sparklines**, **Field Parameters**, and a **Decomposition Tree**.

Part of the [Power BI Master Plan](README.md). Sections labelled **Task** require action. Every other section is reference.

| Metadata | Value |
|---|---|
| Owner Role | Finance lead (supply chain lead and procurement lead contribute domain tiles) |
| Pages | 4 visible pages + 1 custom report-page tooltip (`TT_Exec_Month`) |
| Measure Table | `_Measures_Executive` (reuses `_Measures_Finance`, `_Measures_Procurement`, `_Measures_Inventory`, `_Measures_SupplyChain`, `_Measures_Manufacturing`) |
| Prerequisite | Shared semantic model and domain base measures from [README.md](README.md) Section 4 |

---

## 1. Page Architecture

| # | Page Name | Tab Visibility | Primary Business Question | Key Visuals |
|---|---|---|---|---|
| 1 | `Exec 01 - Scorecard` | Visible (Landing Page) | How is the whole company performing on revenue, profit, cash, and operations? | 6 KPI cards with YoY & SVG sparklines, Revenue & Gross Margin % combo chart, Net Profit monthly area chart, Domain Health Matrix (with inline SVG sparklines), nav tiles to domain dashboards |
| 2 | `Exec 02 - Value Chain` | Visible | Did higher procurement spend translate into higher production output and higher revenue? | Indexed trend line chart (Spend, Good Output, Revenue all indexed to selected first month = 100), Spend-to-Revenue ratio bar chart, Cost Stack % ribbon chart, Month-by-Month Indexed Table |
| 3 | `Exec 03 - Risk Monitor` | Visible | Where are bottlenecks, supplier delays, stockouts, or overdue balances hurting the business? | Supplier Delay Impact bar chart (`MATERIAL_SHORTAGE` delay days by supplier), Operational Health multi-line trend (Yield %, Customer OTD %, Order Fulfillment %), Risk KPI Strip (Stockout Rate, 3-Way Match Exceptions, Overdue AR & AP), Action Queue Table |
| 4 | `Exec 04 - Deep Dive` | Visible | What drives profit, revenue, or cost changes across regions, segments, and categories? | Interactive Decomposition Tree (`Revenue` / `Gross Profit` / `Contribution Margin` via Field Parameter), Key Influencers visual (drivers of `Gross Margin %` or `Late Delivery`), Dynamic Scatter (Revenue vs Margin % by Category), Narrative / Dynamic Insights Box |
| 5 | `TT_Exec_Month` | Hidden (`Tooltip`) | Quick monthly snapshot on hover | Compact `320 x 240` card showing Revenue, Gross Profit, Net Profit, Margin %, OTIF %, and Production Yield % |

---

## 2. Task — Build Data Prep, Calculated Columns, and Disconnected Tables

**Purpose:** Create the helper tables and Field Parameters required for dynamic indexing and Executive visuals.

| Field | Value |
|---|---|
| Owner | Finance lead |
| Files | `bi/powerbi/DataForge.SemanticModel/definition/tables/_Measures_Executive.tmdl`, Field Parameter tables |
| Consumes | a. `Dim Date`, `Fact Sales Order Line`, `Fact Inventory Movement`, `Fact Supplier Invoice Line`, `Fact Production Order`, `Fact Inventory Daily`, `Fact Shipment`, `Fact Open Item Monthly` from [README.md](README.md) task 4.2 |
| Produces | a. Field Parameter `FP_Exec_Metric`<br>b. Field Parameter `FP_Exec_Dimension`<br>c. Disconnected table `Nav_Domain_Cards` (optional button labels) |

### 2.1 Create Field Parameters

In Power BI Desktop (**Modeling -> New parameter -> Fields**):

a. **`FP_Exec_Metric`** (drives Page 4 Decomposition Tree and Page 1 trend toggle):
   - `"Revenue"` -> `[Revenue]`
   - `"Gross Profit"` -> `[Gross Profit]`
   - `"Contribution Margin"` -> `[Contribution Margin]` (not `[Net Profit]`: Net Profit is BLANK below company scope because OpEx and expedite cost cannot be split by region, segment, item or location; see `02_finance_dashboard_plan.md` §3.2)
   - `"Procurement Spend"` -> `[Total Procurement Spend]`
   - `"Freight Cost"` -> `[Freight Cost]`

b. **`FP_Exec_Dimension`** (drives dynamic axis switching):
   - `"Product Department"` -> `'Dim Item'[product_department_name]`
   - `"Category"` -> `'Dim Item'[category_name]`
   - `"Region"` -> `'Dim Geography'[region]`
   - `"Customer Segment"` -> `'Dim Customer'[segment]`
   - `"Location"` -> `'Dim Location'[location_code]`

### 2.2 Calculated Columns

No calculated columns are needed. `Dim Date` already has the column `is_operating_period` from `rpt.vw_dim_date`. It holds `"2010-2019 Operating"` for `2010-01-01` to `2019-12-31` and `"Boundary Date"` for every other date (`2009` and `2020`). Do not add a DAX copy of it.

### 2.3 Verification

a. Verify `FP_Exec_Metric` and `FP_Exec_Dimension` appear in the Fields pane with no broken references.

b. Apply the report-level filter `'Dim Date'[is_operating_period] = "2010-2019 Operating"` (team decision D2; every report uses it). `Dim Date` runs from `2009-01-01` to `2020-12-31`, but no fact has data after `2019-12-31`. The only `2009` rows are the opening stock on `2009-12-31` (inventory facts). Without the filter, date axes show a `2009` stub bar and empty `2020` periods, and month-end snapshot measures look for `2020-12-31` and return BLANK.

---

## 3. Task — Create Executive DAX Measures (`_Measures_Executive`)

**Purpose:** Implement `KPI-EXE-01` through `KPI-EXE-06`, indexed value-chain series (`month 1 = 100`), YoY deltas, and inline SVG sparklines.

| Field | Value |
|---|---|
| Owner | Finance lead (supply chain lead validates `KPI-EXE-04` to `KPI-EXE-06`) |
| Files | `bi/powerbi/DataForge.SemanticModel/definition/tables/_Measures_Executive.tmdl` |
| Consumes | a. Base domain measures from other measure tables (see the source table below). Supplier delay is measured by `[Supplier Material Shortage Delay Days]`, defined in §3.3 of this plan. |
| Produces | a. All Executive scorecard, indexed trend, SVG sparkline, and dynamic title measures |

**Source of reused measures** (team decision D4: reference them, never copy them):

| Measure | Home measure table | Defined in |
|---|---|---|
| `[Revenue]`, `[COGS]`, `[Gross Profit]`, `[Gross Margin %]`, `[Net Profit]`, `[Contribution Margin]`, `[Freight Cost]`, `[Expedite Cost]`, `[Operating Expenses]`, `[Monthly Cash Received]`, `[Monthly Cash Paid]`, `[AR Overdue]`, `[AP Overdue]` | `_Measures_Finance` | `02_finance_dashboard_plan.md` §3 |
| `[Total Procurement Spend]` (excludes duplicate invoices, D1), `[Three-Way Match Exception Count]`, `[Supplier Rejection Rate %]` | `_Measures_Procurement` | `03_procurement_dashboard_plan.md` §3 |
| `[Inventory Value]`, `[Stockout Rate %]` | `_Measures_Inventory` | `04_inventory_dashboard_plan.md` §3 |
| `[Customer OTD %]`, `[Order Fulfillment Rate %]` | `_Measures_SupplyChain` | `05_supply_chain_dashboard_plan.md` §3 |
| `[Units Sold]` | `_Measures_SupplyChain` | `05_supply_chain_dashboard_plan.md` §3.4 |
| `[Good Output Qty]`, `[Production Yield %]` | `_Measures_Manufacturing` | `06_manufacturing_dashboard_plan.md` §3 |

### 3.1 Display Folder: `01 Scorecard`

```dax
// KPI-EXE-01 (reuses Finance measures directly — one definition everywhere)
Exec Revenue = [Revenue]
Exec Gross Margin % = [Gross Margin %]

// KPI-EXE-02
Exec Net Profit = [Net Profit]

// KPI-EXE-04 (semi-additive month-end balance — never sum across months)
// Needs the D2 report filter: with no date filter the last month end is 2020-12-31, which has no rows.
Exec Inventory Investment =
VAR _LastMonthEnd =
    CALCULATE (
        MAX ( 'Dim Date'[date_key] ),
        'Dim Date'[is_month_end] = TRUE (),
        REMOVEFILTERS ( 'Dim Date'[day_of_month], 'Dim Date'[day_name] )
    )
RETURN
    CALCULATE (
        SUM ( 'Fact Inventory Daily'[closing_value] ),
        'Dim Date'[date_key] = _LastMonthEnd
    )

// Cash Position proxy (Cumulative Cash In minus Cash Out in selected window)
Exec Net Cash Flow = [Monthly Cash Received] - [Monthly Cash Paid]
```

### 3.2 Display Folder: `02 Indexed Trends` (`KPI-EXE-03`)

Note: `Fact Supplier Invoice Line`, `Fact Production Order`, and `Fact Sales Order Line` sit at three different grains. Each measure aggregates to the current `Dim Date[year_month]` filter first, then divides by the **first visible month** inside the selected date range (`ALLSELECTED('Dim Date')`).

**Default base month = `2011-01`.** `2010-01` is a ramp-up month and makes a poor base. Spend in `2010-01` is `315,948.96`, against `4,473,633.35` in `2010-02` (`4,533,344.45` if duplicate invoices were counted). Good output in `2010-01` is `22,444`, against `12,149` in `2010-02`. Indexing to `2010-01` would push the spend line to roughly `200` to `1,400` and pull the output line below `100` for most months. Set the Page 2 date slicer to start at `2011-01` by default. Base values in `2011-01`: spend `1,478,687.98`, good output `5,293`, revenue `3,576,712.59`. Users can still move the slicer; the base follows the first visible month.

**`2012-07` has no production.** No production order completes in that month, so `[Output Index (Base 100)]` is BLANK there and the line shows a gap. This is correct; do not fill it with zero.

```dax
// Helper: first visible month key (yyyymm) in the current user selection. All three indexes use it as the base.
_First Visible Month Key =
VAR _MinDate =
    CALCULATE ( MIN ( 'Dim Date'[full_date] ), ALLSELECTED ( 'Dim Date' ) )
RETURN
    YEAR ( _MinDate ) * 100 + MONTH ( _MinDate )

// Indexed Procurement Spend (Base Month = 100)
Spend Index (Base 100) =
VAR _BaseKey = [_First Visible Month Key]
VAR _BaseYear = INT ( _BaseKey / 100 )
VAR _BaseMonth = MOD ( _BaseKey, 100 )
VAR _BaseValue =
    CALCULATE (
        [Total Procurement Spend],
        ALL ( 'Dim Date' ),
        'Dim Date'[year] = _BaseYear,
        'Dim Date'[month] = _BaseMonth
    )
RETURN
    IF (
        NOT ISBLANK ( [Total Procurement Spend] ) && _BaseValue > 0,
        DIVIDE ( [Total Procurement Spend], _BaseValue ) * 100
    )

// Indexed Production Good Output (Base Month = 100)
Output Index (Base 100) =
VAR _BaseKey = [_First Visible Month Key]
VAR _BaseYear = INT ( _BaseKey / 100 )
VAR _BaseMonth = MOD ( _BaseKey, 100 )
VAR _BaseValue =
    CALCULATE (
        [Good Output Qty],
        ALL ( 'Dim Date' ),
        'Dim Date'[year] = _BaseYear,
        'Dim Date'[month] = _BaseMonth
    )
RETURN
    IF (
        NOT ISBLANK ( [Good Output Qty] ) && _BaseValue > 0,
        DIVIDE ( [Good Output Qty], _BaseValue ) * 100
    )

// Indexed Revenue (Base Month = 100)
Revenue Index (Base 100) =
VAR _BaseKey = [_First Visible Month Key]
VAR _BaseYear = INT ( _BaseKey / 100 )
VAR _BaseMonth = MOD ( _BaseKey, 100 )
VAR _BaseValue =
    CALCULATE (
        [Revenue],
        ALL ( 'Dim Date' ),
        'Dim Date'[year] = _BaseYear,
        'Dim Date'[month] = _BaseMonth
    )
RETURN
    IF (
        NOT ISBLANK ( [Revenue] ) && _BaseValue > 0,
        DIVIDE ( [Revenue], _BaseValue ) * 100
    )

// Efficiency ratio: Revenue generated per $1 of Procurement Spend
Revenue per Spend Dollar =
DIVIDE ( [Revenue], [Total Procurement Spend] )
```

### 3.3 Display Folder: `03 Risk & Health` (`KPI-EXE-05`, `KPI-EXE-06`, SVG Sparkline)

```dax
// KPI-EXE-05: Production delay days caused by supplier material shortages.
// Dated by planned start (the inactive relationship), because the delay happens at the start of the
// order, not at completion. This is the "supplier delay days" measure for the whole Executive report.
Supplier Material Shortage Delay Days =
CALCULATE (
    SUM ( 'Fact Production Order'[delay_days] ),
    'Dim Reason Code'[reason_code] = "MATERIAL_SHORTAGE",
    USERELATIONSHIP ( 'Dim Date'[date_key], 'Fact Production Order'[planned_start_date_key] )
)

// Counts only orders that were actually delayed (6 MATERIAL_SHORTAGE orders have delay_days = 0)
Supplier Material Shortage Orders =
CALCULATE (
    COUNTROWS ( 'Fact Production Order' ),
    'Dim Reason Code'[reason_code] = "MATERIAL_SHORTAGE",
    'Fact Production Order'[delay_days] > 0,
    USERELATIONSHIP ( 'Dim Date'[date_key], 'Fact Production Order'[planned_start_date_key] )
)

// KPI-EXE-06: Composite headline check (display separately — never average unrelated %s)
Exec Yield % = [Production Yield %]
Exec Customer OTD % = [Customer OTD %]
Exec Order Fulfillment % = [Order Fulfillment Rate %]

// Executive Risk Badge: all past-due AR + AP at the selected month end.
// Not "90+ Days": only the Current and 1-30 Days buckets ever hold rows, so a 90+ card is always blank.
// [AR Overdue] and [AP Overdue] are in _Measures_Finance (02_finance_dashboard_plan.md §3.4).
Overdue AR & AP =
[AR Overdue] + [AP Overdue]

// Revenue YoY % as a plain measure, for the Page 1 matrix (no calculation group needed there)
Exec Revenue YoY % =
VAR _PY = CALCULATE ( [Revenue], SAMEPERIODLASTYEAR ( 'Dim Date'[full_date] ) )
RETURN
    DIVIDE ( [Revenue] - _PY, ABS ( _PY ) )

// Month-over-month revenue change, for the TT_Exec_Month tooltip footer
MoM Revenue Change % =
VAR _PM = CALCULATE ( [Revenue], DATEADD ( 'Dim Date'[full_date], -1, MONTH ) )
RETURN
    DIVIDE ( [Revenue] - _PM, ABS ( _PM ) )

// Inline SVG 12-Month Revenue Sparkline (Set Data Category = Image URL)
Revenue 12M Sparkline SVG =
VAR _MaxDate = MAX ( 'Dim Date'[full_date] )
VAR _Months =
    FILTER (
        ALL ( 'Dim Date'[year_month], 'Dim Date'[year], 'Dim Date'[month] ),
        DATE ( 'Dim Date'[year], 'Dim Date'[month], 1 ) > EDATE ( _MaxDate, -12 )
            && DATE ( 'Dim Date'[year], 'Dim Date'[month], 1 ) <= _MaxDate
    )
VAR _Tbl =
    ADDCOLUMNS (
        _Months,
        "@Idx", RANKX ( _Months, 'Dim Date'[year_month], , ASC, DENSE ),
        "@Val", CALCULATE ( [Revenue] )
    )
VAR _MinVal = MINX ( _Tbl, [@Val] )
VAR _MaxVal = MAXX ( _Tbl, [@Val] )
VAR _Range = MAX ( _MaxVal - _MinVal, 1 )
VAR _Points =
    CONCATENATEX (
        _Tbl,
        VAR _X = FORMAT ( ( [@Idx] - 1 ) * ( 100 / 11 ), "0.0" )
        VAR _Y = FORMAT ( 28 - ( ( [@Val] - _MinVal ) / _Range ) * 24, "0.0" )
        RETURN _X & "," & _Y,
        " ",
        [@Idx], ASC
    )
RETURN
    "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='104' height='32' viewBox='0 0 104 32'>"
        & "<polyline fill='none' stroke='%231B365D' stroke-width='2' points='" & _Points & "'/></svg>"
```

### 3.4 Verification

a. Verify `Revenue Index (Base 100)`, `Spend Index (Base 100)`, and `Output Index (Base 100)` all display exactly **`100.0`** on the first month of any selected range (for example the default `2011-01`, or `2019-01`).

b. Confirm `Exec Inventory Investment` on `2019-12` matches `SELECT SUM(closing_value) FROM dw.fact_inventory_daily WHERE date_key = 20191231;`.

---

## 4. Visual-by-Visual Page Layout Specification

### 4.1 Page 1: `Exec 01 - Scorecard`

| # | Visual Type | Position (approx.) | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|---|
| a | **6 New KPI Cards** | Top strip (`y=72, h=96`) | `[Exec Revenue]`, `[Exec Gross Margin %]`, `[Exec Net Profit]`, `[Total Procurement Spend]`, `[Exec Inventory Investment]`, `[Exec Net Cash Flow]` | Reference labels show `YoY %` (via `CG Time Intelligence`); green/red font conditional formatting (`>0` = `#2E7D32`, `<0` = `#B91C1C`). Add click action jumping to the owning domain page. |
| b | **Line and Clustered Column Chart** (`KPI-EXE-01`) | Left half (`w=580, h=250`) | X-axis: `Dim Date` hierarchy (`Year -> Quarter -> Month`); Column: `[Exec Revenue]`; Line: `[Exec Gross Margin %]` | Drill-down enabled; attach tooltip `TT_Exec_Month`; dual Y-axis formatted `$M` and `0.0%`. |
| c | **Area Chart** (`KPI-EXE-02`) | Right half (`w=580, h=250`) | X-axis: `Dim Date` hierarchy; Y-axis: `[Exec Net Profit]` | Dashed constant line at `$0`; shade fill `#008080` at 15% opacity; dynamic title `"Net Profit Trend (" & FORMAT(MAX('Dim Date'[year]),"0") & ")"`. |
| d | **Domain Summary Matrix** | Bottom left (`w=820, h=220`) | Rows: `Dim Item[product_department_name]`; Values: `[Exec Revenue]`, `[Exec Revenue YoY %]`, `[Exec Gross Margin %]`, `[Inventory Value]`, `[Revenue 12M Sparkline SVG]` | Enable column sparkline (SVG width `104px`, Data Category = `Image URL`); conditional background heatmap on Margin %. |
| e | **4 Navigation Tiles** | Bottom right (`w=340, h=220`) | Buttons styled as cards: `Finance`, `Procurement`, `Inventory`, `Supply Chain & Mfg` | Page navigation actions with subtle hover fill `#E2E8F0`. |

### 4.2 Page 2: `Exec 02 - Value Chain` (`KPI-EXE-03`)

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **Multi-Line Chart (Hero Visual)** | X-axis: `Dim Date[year_month]`; Y-axis: `[Revenue Index (Base 100)]` (`#1B365D`), `[Output Index (Base 100)]` (`#008080`), `[Spend Index (Base 100)]` (`#D97706`) | Horizontal reference line at `100`; slider slicer for Date range (default start `2011-01`, see §3.2) automatically re-bases month 1 = `100`; `Output Index` has a gap at `2012-07` (no production); dynamic subtitle states `"Indexed to " & MIN('Dim Date'[year_month]) & " = 100"`. |
| b | **Clustered Column Chart** | X-axis: `Dim Date[year_month]`; Y-axis: `[Revenue per Spend Dollar]` | Identifies months where spend spiked faster than revenue. |
| c | **100% Stacked Area Chart** | X-axis: `Dim Date[year]`; Values: `[COGS]`, `[Operating Expenses]`, `[Freight Cost]`, `[Expedite Cost]` | Shows structural cost composition over 10 years. |
| d | **Table View** (Bookmark toggle with Chart) | `year_month`, `[Total Procurement Spend]`, `[Good Output Qty]`, `[Revenue]`, `[Spend Index (Base 100)]`, `[Output Index (Base 100)]`, `[Revenue Index (Base 100)]` | Toggle button switches between hero chart and tabular export view. |

### 4.3 Page 3: `Exec 03 - Risk Monitor` (`KPI-EXE-05`, `KPI-EXE-06`)

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **4 Risk KPI Cards** | `[Stockout Rate %]`, `[Three-Way Match Exception Count]`, `[Overdue AR & AP]`, `[Supplier Material Shortage Delay Days]` | Red border accent (`#B91C1C`) when value > 0; subtitle links directly to source domain page. |
| b | **Horizontal Bar Chart** (`KPI-EXE-05`) | Y-axis: `Dim Supplier[supplier_name]`; X-axis: `[Supplier Material Shortage Delay Days]`; Tooltip: `[Supplier Material Shortage Orders]` | Top N filter = Top 10 suppliers; **right-click drill-through** enabled to Procurement's `DT_Supplier_Profile`. |
| c | **Multi-Line Chart** (`KPI-EXE-06`) | X-axis: `Dim Date` hierarchy; Y-axis: `[Exec Yield %]`, `[Exec Customer OTD %]`, `[Exec Order Fulfillment %]` | Fixed Y-axis range `70%` to `100%` so subtle operational dips stand out; legend top-right. |
| d | **Exception Action Table** | `Dim Supplier[supplier_name]`, `Dim Item[item_name]`, `[Supplier Material Shortage Orders]`, `[Supplier Material Shortage Delay Days]`, `[Supplier Rejection Rate %]` | Data bars on Delay Days; conditional dot icons for Rejection Rate. |

### 4.4 Page 4: `Exec 04 - Deep Dive`

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **Metric & Axis Field Parameter Slicers** | `FP_Exec_Metric` (horizontal tile slicer), `FP_Exec_Dimension` | Single-select buttons at top of canvas. |
| b | **Decomposition Tree (AI Visual)** | Analyze: `FP_Exec_Metric`; Explain by: `Product Department`, `Category`, `Region`, `Customer Segment`, `Location`, `Year` | Default expansion shows Top 2 branches by **High Value**; users click `+` to perform ad-hoc root-cause analysis. |
| c | **Scatter Chart (Portfolio Bubble)** | Details: `Dim Item[category_name]`; X-axis: `[Exec Revenue]`; Y-axis: `[Exec Gross Margin %]`; Size: `[Units Sold]`; Legend: `product_department_name` | Quadrant reference lines at average Revenue and average Margin % (`#6C7A89` dashed). |
| d | **Key Influencers (AI Visual)** | Analyze: `Fact Shipment[is_late]` (Explained by: `'Dim Ship Mode'[ship_mode]`, `'Dim Geography'[region]`, `'Dim Location'[location_code]` (the ship-from DC), `'Dim Customer'[segment]`) | Reveals top statistical drivers of late customer shipments. |

### 4.5 Hidden Tooltip Page: `TT_Exec_Month`

Configure **Page Information -> Allow use as tooltip = On**, **Canvas settings -> Type = Tooltip (`320 x 240`)**:
- Title: `SELECTEDVALUE('Dim Date'[year_month])`
- 2x3 compact Multi-Row Card: `Revenue`, `Gross Profit`, `Margin %`, `Net Profit`, `Customer OTD %`, `Production Yield %`
- Mini footer showing `[MoM Revenue Change %]` (defined in §3.3).

---

## 5. Advanced Features Checklist (Executive Overview)

a. **Inline SVG Sparklines** inside the Domain Summary Matrix (`Revenue 12M Sparkline SVG`).

b. **Dynamic Base-100 Indexing** reacting live to any user-selected date range (`KPI-EXE-03`).

c. **Cross-Domain Drill-Through** from Risk Monitor suppliers straight into Procurement's hidden `DT_Supplier_Profile`.

d. **AI Visuals**: Decomposition Tree (Profit/Revenue drivers) + Key Influencers (Late Delivery drivers).

e. **Field Parameters** swapping analyzed metrics and dimensions dynamically.

f. **Bookmarks**: Collapsible filter drawer + Chart/Table toggle on Page 2.

---

## 6. Verification & SQL Tie-Out

| # | Check | Sample Period | SQL Reference Query (`DF_DW`) | Expected Result |
|---|---|---|---|---|
| a | `Exec Revenue` | `2014-06`, `2017-11`, `2019-12` | `SELECT SUM(net_amount) FROM dw.fact_sales_order_line f JOIN dw.dim_date d ON d.date_key=f.ship_date_key WHERE f.is_revenue_recognised=1 AND d.year_month IN ('2014-06','2017-11','2019-12');` | Exact match (`0.00` diff) |
| b | `Exec Inventory Investment` | `2019-12` | `SELECT SUM(closing_value) FROM dw.fact_inventory_daily WHERE date_key = 20191231;` | Exact match (`0.00` diff) |
| c | `Supplier Material Shortage Delay Days` and `Supplier Material Shortage Orders` (by planned start) | All years, then `2012` and `2019` | `SELECT d.year, SUM(f.delay_days) AS delay_days, SUM(CASE WHEN f.delay_days > 0 THEN 1 ELSE 0 END) AS orders FROM dw.fact_production_order f JOIN dw.dim_date d ON d.date_key = f.planned_start_date_key WHERE f.delay_reason_code = 'MATERIAL_SHORTAGE' GROUP BY d.year ORDER BY d.year;` | Total `14,937` days, `215` orders. `2012` = `6,857` days (`26` orders); `2019` = `385` days (`23` orders). |
| d | Indexed series month 1 | First visible month (default `2011-01`) | Inspect Page 2 first X-axis point | All three lines = `100.0` |
| e | `Units Sold` | All years | `SELECT SUM(quantity) FROM dw.fact_sales_order_line WHERE is_revenue_recognised = 1;` | `5,951,477` |
| f | `Overdue AR & AP` | `2019-12` | `SELECT SUM(o.open_amount) FROM dw.fact_open_item_monthly o JOIN dw.dim_ageing_bucket b ON b.ageing_bucket_key = o.ageing_bucket_key WHERE o.month_end_date_key = 20191231 AND b.min_days_past_due > 0;` | `299,650.60` (AR `295,150.54` + AP `4,500.06`) |
| g | Performance Analyzer | All 4 visible pages | Cold refresh inside Power BI Desktop | Every page < 2.0 seconds |
