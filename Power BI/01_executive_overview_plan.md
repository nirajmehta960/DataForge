# Executive Overview Dashboard Plan

**Purpose:**

a. Provide leadership with a **4-page** (+ 1 custom tooltip page) cross-functional dashboard uniting Revenue, Profitability, Procurement Spend, Production Output, Inventory Investment, Supplier Delay Risk, and Operational Health.

b. Reuse governed measures from Finance, Procurement, Inventory, Supply Chain, and Manufacturing measure tables inside `_Measures_Executive` so every KPI agrees across the entire DataForge suite.

c. Deliver `KPI-EXE-01` through `KPI-EXE-06` from [kpi_dictionary.csv](../docs/requirements/kpi_dictionary.csv) using **indexed multi-fact trends (month 1 = 100)**, **SVG sparklines**, **Field Parameters**, and a **Decomposition Tree**.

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
| 3 | `Exec 03 - Risk Monitor` | Visible | Where are bottlenecks, supplier delays, stockouts, or overdue balances hurting the business? | Supplier Delay Impact bar chart (`MATERIAL_SHORTAGE` delay days by supplier), Operational Health multi-line trend (Yield %, Customer OTD %, Order Fulfillment %), Risk KPI Strip (Stockout Rate, 3-Way Match Exceptions, 90+ Day AR/AP), Action Queue Table |
| 4 | `Exec 04 - Deep Dive` | Visible | What drives profit, revenue, or cost changes across regions, segments, and categories? | Interactive Decomposition Tree (`Net Profit` / `Revenue` / `Gross Profit` via Field Parameter), Key Influencers visual (drivers of `Gross Margin %` or `Late Delivery`), Dynamic Scatter (Revenue vs Margin % by Category), Narrative / Dynamic Insights Box |
| 5 | `TT_Exec_Month` | Hidden (`Tooltip`) | Quick monthly snapshot on hover | Compact `320 x 240` card showing Revenue, Gross Profit, Net Profit, Margin %, OTIF %, and Production Yield % |

---

## 2. Task — Build Data Prep, Calculated Columns, and Disconnected Tables

**Purpose:** Create the helper tables and Field Parameters required for dynamic indexing and Executive visuals.

| Field | Value |
|---|---|
| Owner | Finance lead |
| Files | `bi/powerbi/DataForge.SemanticModel/tables/_Measures_Executive.tmdl`, Field Parameter tables |
| Consumes | a. `Dim Date`, `Fact Sales Order Line`, `Fact Inventory Movement`, `Fact Supplier Invoice Line`, `Fact Production Order`, `Fact Inventory Daily`, `Fact Shipment`, `Fact Open Item Monthly` from [README.md](README.md) task 4.2 |
| Produces | a. Field Parameter `FP_Exec_Metric`<br>b. Field Parameter `FP_Exec_Dimension`<br>c. Disconnected table `Nav_Domain_Cards` (optional button labels) |

### 2.1 Create Field Parameters

In Power BI Desktop (**Modeling -> New parameter -> Fields**):

a. **`FP_Exec_Metric`** (drives Page 4 Decomposition Tree and Page 1 trend toggle):
   - `"Revenue"` -> `[Revenue]`
   - `"Gross Profit"` -> `[Gross Profit]`
   - `"Net Profit"` -> `[Net Profit]`
   - `"Procurement Spend"` -> `[Total Procurement Spend]`
   - `"Freight Cost"` -> `[Freight Cost]`

b. **`FP_Exec_Dimension`** (drives dynamic axis switching):
   - `"Product Department"` -> `'Dim Item'[product_department_name]`
   - `"Category"` -> `'Dim Item'[category_name]`
   - `"Region"` -> `'Dim Geography'[region]`
   - `"Customer Segment"` -> `'Dim Customer'[segment]`
   - `"Location"` -> `'Dim Location'[location_code]`

### 2.2 Calculated Columns

No heavy calculated columns are needed inside fact tables. Add one lightweight label column on `Dim Date` (already sorted):

```dax
// Dim Date[Is Completed Year] — excludes partial/trailing 2009 opening & 2020 late-arrival dates
Is Operating Period =
IF (
    'Dim Date'[full_date] >= DATE ( 2010, 1, 1 )
        && 'Dim Date'[full_date] <= DATE ( 2019, 12, 31 ),
    "2010-2019 Operating",
    "Boundary Date"
)
```

### 2.3 Verification

a. Verify `FP_Exec_Metric` and `FP_Exec_Dimension` appear in the Fields pane with no broken references.

b. Apply a report-level or page-level filter `Dim Date[Is Operating Period] = "2010-2019 Operating"` on all 4 Executive pages so opening stock (`2009-12-31`) and late-arriving January `2020` rows do not produce stub bars.

---

## 3. Task — Create Executive DAX Measures (`_Measures_Executive`)

**Purpose:** Implement `KPI-EXE-01` through `KPI-EXE-06`, indexed value-chain series (`month 1 = 100`), YoY deltas, and inline SVG sparklines.

| Field | Value |
|---|---|
| Owner | Finance lead (supply chain lead validates `KPI-EXE-04` to `KPI-EXE-06`) |
| Files | `bi/powerbi/DataForge.SemanticModel/tables/_Measures_Executive.tmdl` |
| Consumes | a. Base domain measures: `[Revenue]`, `[Gross Profit]`, `[Gross Margin %]`, `[Net Profit]`, `[Total Procurement Spend]`, `[Inventory Value]`, `[Good Output Qty]`, `[Production Yield %]`, `[Customer OTD %]`, `[Order Fulfillment Rate %]`, `[Stockout Rate %]`, `[Supplier Delay Days]` |
| Produces | a. All Executive scorecard, indexed trend, SVG sparkline, and dynamic title measures |

### 3.1 Display Folder: `01 Scorecard`

```dax
// KPI-EXE-01 (reuses Finance measures directly — one definition everywhere)
Exec Revenue = [Revenue]
Exec Gross Margin % = [Gross Margin %]

// KPI-EXE-02
Exec Net Profit = [Net Profit]

// KPI-EXE-04 (semi-additive month-end balance — never sum across months)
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

```dax
// Helper: First visible month key in current user selection
_First Visible Month Key =
VAR _MinDate =
    CALCULATE ( MIN ( 'Dim Date'[full_date] ), ALLSELECTED ( 'Dim Date' ) )
RETURN
    YEAR ( _MinDate ) * 100 + MONTH ( _MinDate )

// Indexed Procurement Spend (Base Month = 100)
Spend Index (Base 100) =
VAR _BaseDate =
    CALCULATE ( MIN ( 'Dim Date'[full_date] ), ALLSELECTED ( 'Dim Date' ) )
VAR _BaseYear = YEAR ( _BaseDate )
VAR _BaseMonth = MONTH ( _BaseDate )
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
VAR _BaseDate =
    CALCULATE ( MIN ( 'Dim Date'[full_date] ), ALLSELECTED ( 'Dim Date' ) )
VAR _BaseYear = YEAR ( _BaseDate )
VAR _BaseMonth = MONTH ( _BaseDate )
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
VAR _BaseDate =
    CALCULATE ( MIN ( 'Dim Date'[full_date] ), ALLSELECTED ( 'Dim Date' ) )
VAR _BaseYear = YEAR ( _BaseDate )
VAR _BaseMonth = MONTH ( _BaseDate )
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
// KPI-EXE-05: Production delay days caused by supplier material shortages
Supplier Material Shortage Delay Days =
CALCULATE (
    SUM ( 'Fact Production Order'[delay_days] ),
    'Dim Reason Code'[reason_code] = "MATERIAL_SHORTAGE"
)

Supplier Material Shortage Orders =
CALCULATE (
    COUNTROWS ( 'Fact Production Order' ),
    'Dim Reason Code'[reason_code] = "MATERIAL_SHORTAGE"
)

// KPI-EXE-06: Composite headline check (display separately — never average unrelated %s)
Exec Yield % = [Production Yield %]
Exec Customer OTD % = [Customer OTD %]
Exec Order Fulfillment % = [Order Fulfillment Rate %]

// Executive Risk Badge: 90+ Days Overdue AR + AP
Overdue 90+ AR & AP =
CALCULATE (
    SUM ( 'Fact Open Item Monthly'[open_amount] ),
    'Dim Ageing Bucket'[bucket_name] = "90+ Days",
    'Dim Date'[date_key] = MAX ( 'Fact Open Item Monthly'[month_end_date_key] )
)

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

a. Verify `Revenue Index (Base 100)`, `Spend Index (Base 100)`, and `Output Index (Base 100)` all display exactly **`100.0`** on the first month of any selected range (for example `2010-01` or `2019-01`).

b. Confirm `Exec Inventory Investment` on `2019-12` matches `SELECT SUM(closing_value) FROM dw.fact_inventory_daily WHERE date_key = 20191231;`.

---

## 4. Visual-by-Visual Page Layout Specification

### 4.1 Page 1: `Exec 01 - Scorecard`

| # | Visual Type | Position (approx.) | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|---|
| a | **6 New KPI Cards** | Top strip (`y=72, h=96`) | `[Exec Revenue]`, `[Exec Gross Margin %]`, `[Exec Net Profit]`, `[Total Procurement Spend]`, `[Exec Inventory Investment]`, `[Exec Net Cash Flow]` | Reference labels show `YoY %` (via `CG Time Intelligence`); green/red font conditional formatting (`>0` = `#2E7D32`, `<0` = `#B91C1C`). Add click action jumping to the owning domain page. |
| b | **Line and Clustered Column Chart** (`KPI-EXE-01`) | Left half (`w=580, h=250`) | X-axis: `Dim Date` hierarchy (`Year -> Quarter -> Month`); Column: `[Exec Revenue]`; Line: `[Exec Gross Margin %]` | Drill-down enabled; attach tooltip `TT_Exec_Month`; dual Y-axis formatted `$M` and `0.0%`. |
| c | **Area Chart** (`KPI-EXE-02`) | Right half (`w=580, h=250`) | X-axis: `Dim Date` hierarchy; Y-axis: `[Exec Net Profit]` | Dashed constant line at `$0`; shade fill `#008080` at 15% opacity; dynamic title `"Net Profit Trend (" & FORMAT(MAX('Dim Date'[year]),"0") & ")"`. |
| d | **Domain Summary Matrix** | Bottom left (`w=820, h=220`) | Rows: `Dim Item[product_department_name]`; Values: `[Exec Revenue]`, `[YoY %]`, `[Exec Gross Margin %]`, `[Inventory Value]`, `[Revenue 12M Sparkline SVG]` | Enable column sparkline (SVG width `104px`, Data Category = `Image URL`); conditional background heatmap on Margin %. |
| e | **4 Navigation Tiles** | Bottom right (`w=340, h=220`) | Buttons styled as cards: `Finance`, `Procurement`, `Inventory`, `Supply Chain & Mfg` | Page navigation actions with subtle hover fill `#E2E8F0`. |

### 4.2 Page 2: `Exec 02 - Value Chain` (`KPI-EXE-03`)

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **Multi-Line Chart (Hero Visual)** | X-axis: `Dim Date[year_month]`; Y-axis: `[Revenue Index (Base 100)]` (`#1B365D`), `[Output Index (Base 100)]` (`#008080`), `[Spend Index (Base 100)]` (`#D97706`) | Horizontal reference line at `100`; slider slicer for Date range automatically re-bases month 1 = `100`; dynamic subtitle states `"Indexed to " & MIN('Dim Date'[year_month]) & " = 100"`. |
| b | **Clustered Column Chart** | X-axis: `Dim Date[year_month]`; Y-axis: `[Revenue per Spend Dollar]` | Identifies months where spend spiked faster than revenue. |
| c | **100% Stacked Area Chart** | X-axis: `Dim Date[year]`; Values: `[COGS]`, `[Operating Expenses]`, `[Freight Cost]`, `[Expedite Cost]` | Shows structural cost composition over 10 years. |
| d | **Table View** (Bookmark toggle with Chart) | `year_month`, `[Total Procurement Spend]`, `[Good Output Qty]`, `[Revenue]`, `[Spend Index (Base 100)]`, `[Output Index (Base 100)]`, `[Revenue Index (Base 100)]` | Toggle button switches between hero chart and tabular export view. |

### 4.3 Page 3: `Exec 03 - Risk Monitor` (`KPI-EXE-05`, `KPI-EXE-06`)

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **4 Risk KPI Cards** | `[Stockout Rate %]`, `[Three-Way Match Exception Count]`, `[Overdue 90+ AR & AP]`, `[Supplier Material Shortage Delay Days]` | Red border accent (`#B91C1C`) when value > 0; subtitle links directly to source domain page. |
| b | **Horizontal Bar Chart** (`KPI-EXE-05`) | Y-axis: `Dim Supplier[supplier_name]`; X-axis: `[Supplier Material Shortage Delay Days]`; Tooltip: `[Supplier Material Shortage Orders]` | Top N filter = Top 10 suppliers; **right-click drill-through** enabled to Procurement's `Supplier Scorecard Profile`. |
| c | **Multi-Line Chart** (`KPI-EXE-06`) | X-axis: `Dim Date` hierarchy; Y-axis: `[Exec Yield %]`, `[Exec Customer OTD %]`, `[Exec Order Fulfillment %]` | Fixed Y-axis range `70%` to `100%` so subtle operational dips stand out; legend top-right. |
| d | **Exception Action Table** | `Dim Supplier[supplier_name]`, `Dim Item[item_name]`, `[Supplier Material Shortage Orders]`, `[Supplier Material Shortage Delay Days]`, `[Supplier Rejection Rate %]` | Data bars on Delay Days; conditional dot icons for Rejection Rate. |

### 4.4 Page 4: `Exec 04 - Deep Dive`

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **Metric & Axis Field Parameter Slicers** | `FP_Exec_Metric` (horizontal tile slicer), `FP_Exec_Dimension` | Single-select buttons at top of canvas. |
| b | **Decomposition Tree (AI Visual)** | Analyze: `FP_Exec_Metric`; Explain by: `Product Department`, `Category`, `Region`, `Customer Segment`, `Location`, `Year` | Default expansion shows Top 2 branches by **High Value**; users click `+` to perform ad-hoc root-cause analysis. |
| c | **Scatter Chart (Portfolio Bubble)** | Details: `Dim Item[category_name]`; X-axis: `[Exec Revenue]`; Y-axis: `[Exec Gross Margin %]`; Size: `[Units Sold]`; Legend: `product_department_name` | Quadrant reference lines at average Revenue and average Margin % (`#6C7A89` dashed). |
| d | **Key Influencers (AI Visual)** | Analyze: `Fact Shipment[is_late]` (Explained by: `ship_mode`, `region`, `ship_from_dc`, `segment`) | Reveals top statistical drivers of late customer shipments. |

### 4.5 Hidden Tooltip Page: `TT_Exec_Month`

Configure **Page Information -> Allow use as tooltip = On**, **Canvas settings -> Type = Tooltip (`320 x 240`)**:
- Title: `SELECTEDVALUE('Dim Date'[year_month])`
- 2x3 compact Multi-Row Card: `Revenue`, `Gross Profit`, `Margin %`, `Net Profit`, `Customer OTD %`, `Production Yield %`
- Mini footer showing `MoM Revenue Change %`.

---

## 5. Advanced Features Checklist (Executive Overview)

a. **Inline SVG Sparklines** inside the Domain Summary Matrix (`Revenue 12M Sparkline SVG`).

b. **Dynamic Base-100 Indexing** reacting live to any user-selected date range (`KPI-EXE-03`).

c. **Cross-Domain Drill-Through** from Risk Monitor suppliers straight into Procurement's hidden `Supplier Scorecard Profile`.

d. **AI Visuals**: Decomposition Tree (Profit/Revenue drivers) + Key Influencers (Late Delivery drivers).

e. **Field Parameters** swapping analyzed metrics and dimensions dynamically.

f. **Bookmarks**: Collapsible filter drawer + Chart/Table toggle on Page 2.

---

## 6. Verification & SQL Tie-Out

| # | Check | Sample Period | SQL Reference Query (`DF_DW`) | Expected Result |
|---|---|---|---|---|
| a | `Exec Revenue` | `2014-06`, `2017-11`, `2019-12` | `SELECT SUM(net_amount) FROM dw.fact_sales_order_line f JOIN dw.dim_date d ON d.date_key=f.ship_date_key WHERE f.is_revenue_recognised=1 AND d.year_month IN ('2014-06','2017-11','2019-12');` | Exact match (`0.00` diff) |
| b | `Exec Inventory Investment` | `2019-12` | `SELECT SUM(closing_value) FROM dw.fact_inventory_daily WHERE date_key = 20191231;` | Exact match (`0.00` diff) |
| c | `Supplier Material Shortage Delay Days` | All years (`2010-2019`) | `SELECT SUM(delay_days) FROM dw.fact_production_order WHERE delay_reason_code = 'MATERIAL_SHORTAGE';` | Exact match |
| d | Indexed series month 1 | First visible month | Inspect Page 2 first X-axis point | All three lines = `100.0` |
| e | Performance Analyzer | All 4 visible pages | Cold refresh inside Power BI Desktop | Every page < 2.0 seconds |
