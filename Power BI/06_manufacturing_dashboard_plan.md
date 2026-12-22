# Manufacturing & Production Dashboard Plan

**Purpose:**

a. Provide a **5-page** (+ 1 hidden drill-through page + 1 custom tooltip page) manufacturing dashboard covering Production Plan Attainment, Good Output, Production Yield %, Scrap Rate & Scrap Value, Production Start Delays & Reasons (`MATERIAL_SHORTAGE` vs `EQUIPMENT_ISSUE`), Supplier-to-Plant Delay Root-Cause Attribution, and Raw Material Consumption vs Bill of Materials (BOM).

b. Implement `KPI-SCO-06` through `KPI-SCO-11` plus cross-department `KPI-EXE-05` from [kpi_dictionary.csv](../docs/requirements/kpi_dictionary.csv).

c. Demonstrate **end-to-end root-cause traceability** (Production Order -> Late PO Line -> Supplier), **multi-fact monthly consumption vs BOM standard**, **Decomposition Tree AI visual**, and **Order-Level Drill-Through**.

Part of the [Power BI Master Plan](README.md). Sections labelled **Task** require action. Every other section is reference.

| Metadata | Value |
|---|---|
| Owner Role | Supply chain lead |
| Pages | 5 visible + 1 hidden drill-through (`DT_Production_Order`) + 1 tooltip (`TT_Production_Item`) |
| Measure Table | `_Measures_Manufacturing` |
| Fact Tables Used | `Fact Production Order` (682 runs: 676 `COMPLETED` + 6 `PLANNED`), `Fact Production Issue` (2,587 issues), `Ref BOM Standard` (86 rows) |

---

## 1. Page Architecture

| # | Page Name | Tab Visibility | Primary Business Question | Key Visuals |
|---|---|---|---|---|
| 1 | `Mfg 01 - Overview` | Visible | Are Canton Plant production runs meeting plan, maintaining yield, and starting on schedule? | 6 KPI cards (`Production Orders`, `On-Time Start Rate %`, `Production Yield %`, `Scrap Rate %`, `Scrap Value`, `Avg Delay Days`), Monthly Planned vs Good Output Combo Chart, Production Yield % Trend Line, Category Output Scorecard Matrix |
| 2 | `Mfg 02 - Yield & Scrap` | Visible | Where are we losing units and dollars to scrap? | **Scrap Value & Scrap Rate % Pareto by Finished Product**, Yield % Distribution Bar (`item_name` sorted worst-first), Monthly Scrap Value Trend, Yield % Heatmap (`Category x Year`) |
| 3 | `Mfg 03 - Delays & Reasons` | Visible | How often do runs start late, and why (`MATERIAL_SHORTAGE` vs `EQUIPMENT_ISSUE`)? | **Delay Count & Days by Reason Code** (`MATERIAL_SHORTAGE`, `EQUIPMENT_ISSUE`, `NONE`), Monthly Delayed Orders Trend (stacked by reason), **Decomposition Tree (AI Visual)** analyzing `Total Delay Days` by Reason -> Supplier -> Product Category -> Item, Delay Days Histogram |
| 4 | `Mfg 04 - Supplier Impact` | Visible | Which suppliers and PO lines directly caused plant material-shortage delays (`KPI-EXE-05`)? | 4 KPI cards (`Shortage Orders`, `Shortage Delay Days`, `Impacted SKUs`, `Suppliers Causing Delays`), **Horizontal Bar: Delay Days by Supplier** (right-click drill-through to Procurement's `DT_Supplier_Profile`!), Supplier x Finished Product Impact Matrix, **Traceability Audit Table** (`production_order_number`, `Planned Start Date`, `Dim Supplier[supplier_name]`, `delayed_by_po_line_id`, `delay_days`) |
| 5 | `Mfg 05 - Material vs BOM` | Visible | Are raw materials consumed per good unit aligned with the standard Bill of Materials (`KPI-SCO-11`)? | 4 KPI cards (`Material Issued Value`, `Over-Consumed Component Pairs`, `Material Usage Variance %` (issued vs standard quantity, not an average of pair percentages), `Good Output Qty`), **Standard vs Issued Material Qty Clustered Bar**, Variance % Outliers Chart, **BOM Reconciliation Matrix** (`Product` -> `Component` via the separate `Dim Component` dimension, §2.1) |
| 6 | `DT_Production_Order` | Hidden (`Drill-through`) | Complete trace of one production order from planned start to completion and raw-material issues | Drill-through on `production_order_number`; shows Order KPIs (Planned/Good/Scrap/Yield/Delay), Delay Reason & Supplier/PO Line link, and Raw-Material Issue breakdown table |
| 7 | `TT_Production_Item` | Hidden (`Tooltip`) | Quick manufactured-item snapshot on hover | Compact `320 x 240` tooltip with Runs, Good Qty, Attainment %, Yield %, Scrap Value, and Avg Delay Days |

---

## 2. Task — Configure Role-Playing Relationships & Calculated Columns

**Purpose:** Support accurate BOM comparison (`product_item_key` vs `component_item_key`) and clean delay categorization without duplicating dimension tables.

| Field | Value |
|---|---|
| Owner | Supply chain lead |
| Files | `bi/powerbi/DataForge.SemanticModel/tables/` |
| Consumes | a. `Fact Production Order`, `Fact Production Issue`, `Ref BOM Standard` from [README.md](README.md) task 4.2 |
| Produces | a. `Delay Status`, `Delay Band` & `Planned Start Date` columns on `Fact Production Order`<br>b. `Dim Component` connected by an active relationship on `component_item_key` (used for Matrix rows)<br>c. `Dim Supplier` connected by an active relationship on `Fact Production Order[delay_supplier_key]`<br>d. Default report filter on `'Dim Date'[is_operating_period]` |

### 2.1 Practical Modeling Tip for `Mfg 05 - Material vs BOM`

`Fact Production Issue` and `Ref BOM Standard` reference **`Dim Item` twice**: once as the **finished product** (`product_item_key`) and once as the **raw-material component** (`component_item_key`).

To show **both** Finished Product Name and Component Name side-by-side in the same Matrix visual cleanly without complex `TREATAS`:
- Import a lightweight role-playing dimension **`Dim Component`** from `rpt.vw_dim_component` (all `RAW_MATERIAL` versions plus the `-1` member; facts reference the SCD2 version in force at the issue date).
- Connect `Dim Component[item_key]` (`1:*`, active, single-direction) to **both** `Fact Production Issue[component_item_key]` and `Ref BOM Standard[component_item_key]`.
- Keep `Dim Item[item_key]` connected to `product_item_key` on `Fact Production Issue`, `Ref BOM Standard`, and `item_key` on `Fact Production Order`!

This yields **zero ambiguity** and lets users drill down cleanly from `Product` -> `Raw Material Component` inside Page 5!

### 2.2 Calculated Columns on `Fact Production Order`

```dax
// Clean readable delay label
Delay Status =
IF ( 'Fact Production Order'[delay_days] > 0, "Delayed", "On Schedule" )

Delay Band =
VAR _D = 'Fact Production Order'[delay_days]
RETURN
    SWITCH (
        TRUE (),
        _D <= 0,  "0 Days (On Time)",
        _D <= 2,  "1-2 Days",
        _D <= 5,  "3-5 Days",
        _D <= 10, "6-10 Days",
        "11+ Days"
    )

Delay Band Sort =
SWITCH (
    'Fact Production Order'[Delay Band],
    "0 Days (On Time)", 1,
    "1-2 Days",         2,
    "3-5 Days",         3,
    "6-10 Days",        4,
    5
)
```

Sort `Delay Band` by `Delay Band Sort`.

```dax
// Readable planned start for tables (planned_start_date_key has no -1 values)
Planned Start Date =
LOOKUPVALUE (
    'Dim Date'[full_date],
    'Dim Date'[date_key], 'Fact Production Order'[planned_start_date_key]
)
```

### 2.3 Set the Default Date Filter

Add a report-level filter `'Dim Date'[is_operating_period] = "2010-2019 Operating"`. This keeps 2010-01-01 to 2019-12-31. On the active `completion_date_key` relationship it also hides the 6 `PLANNED` runs (`completion_date_key = -1`). Report totals by completion date are therefore 676 runs, not 682.

### 2.4 Verification

a. Check `Mfg 05` Matrix can expand `Dim Item[item_name]` (finished good) -> `Dim Component[item_name]` (raw material) with zero blank relationships.

b. Verify **every** `EQUIPMENT_ISSUE` row has `delayed_by_po_line_id` = `BLANK()` (clean data-integrity rule enforced by `dfgen`).

---

## 3. Task — Create Manufacturing DAX Measures (`_Measures_Manufacturing`)

**Purpose:** Implement `KPI-SCO-06` through `KPI-SCO-11` and `KPI-EXE-05`, including safe two-fact division for material usage vs BOM.

| Field | Value |
|---|---|
| Owner | Supply chain lead |
| Files | `bi/powerbi/DataForge.SemanticModel/tables/_Measures_Manufacturing.tmdl` |
| Consumes | a. `Fact Production Order`, `Fact Production Issue`, `Ref BOM Standard`, `Dim Component` |
| Produces | a. Governed DAX measures organized in 4 display folders |

### 3.1 Display Folder: `01 Attainment & Output`

```dax
Production Order Count =
COUNTROWS ( 'Fact Production Order' )

Planned Qty =
SUM ( 'Fact Production Order'[planned_quantity] )

Good Output Qty =
SUM ( 'Fact Production Order'[good_quantity] )

// KPI-SCO-06: Production Plan Attainment %
Plan Attainment % =
DIVIDE ( [Good Output Qty], [Planned Qty] )

// Planned-start date view (activates inactive planned_start_date_key relationship!)
Orders by Planned Start =
CALCULATE (
    COUNTROWS ( 'Fact Production Order' ),
    USERELATIONSHIP ( 'Dim Date'[date_key], 'Fact Production Order'[planned_start_date_key] )
)
```

### 3.2 Display Folder: `02 Yield & Scrap`

```dax
Scrap Qty =
SUM ( 'Fact Production Order'[scrap_quantity] )

// KPI-SCO-08: Scrap Value (at item average cost)
Scrap Value =
SUM ( 'Fact Production Order'[scrap_value] )

Total Output Qty =
[Good Output Qty] + [Scrap Qty]

// KPI-SCO-07: Production Yield %
Production Yield % =
DIVIDE ( [Good Output Qty], [Total Output Qty] )

// KPI-SCO-08: Scrap Rate %
Scrap Rate % =
DIVIDE ( [Scrap Qty], [Total Output Qty] )

Scrap Cost per Good Unit =
DIVIDE ( [Scrap Value], [Good Output Qty] )
```

### 3.3 Display Folder: `03 Delays & Supplier Impact`

A delay is a late **start**, so every delay measure counts runs by **planned start date** (`USERELATIONSHIP` on `planned_start_date_key`). The active relationship is `completion_date_key`, which moves long delays into later years and drops the 6 `PLANNED` runs.

```dax
// KPI-SCO-09: Production Delay Days
Avg Production Delay Days =
CALCULATE (
    AVERAGE ( 'Fact Production Order'[delay_days] ),
    USERELATIONSHIP ( 'Dim Date'[date_key], 'Fact Production Order'[planned_start_date_key] )
)

// Delay days are skewed (2 runs at 2,552 days), so show the median next to the average
Median Delay Days (Delayed Runs) =
CALCULATE (
    MEDIAN ( 'Fact Production Order'[delay_days] ),
    'Fact Production Order'[delay_days] > 0,
    USERELATIONSHIP ( 'Dim Date'[date_key], 'Fact Production Order'[planned_start_date_key] )
)

Total Production Delay Days =
CALCULATE (
    SUM ( 'Fact Production Order'[delay_days] ),
    USERELATIONSHIP ( 'Dim Date'[date_key], 'Fact Production Order'[planned_start_date_key] )
)

Delayed Production Orders =
CALCULATE (
    COUNTROWS ( 'Fact Production Order' ),
    'Fact Production Order'[delay_days] > 0,
    USERELATIONSHIP ( 'Dim Date'[date_key], 'Fact Production Order'[planned_start_date_key] )
)

// The 6 PLANNED runs (0 delay days) count as on schedule
On-Time Start Rate % =
CALCULATE (
    DIVIDE (
        [Production Order Count] - [Delayed Production Orders],
        [Production Order Count]
    ),
    USERELATIONSHIP ( 'Dim Date'[date_key], 'Fact Production Order'[planned_start_date_key] )
)

// KPI-SCO-10 & KPI-EXE-05: Material Shortage Attribution
// 221 runs carry the code; 6 of them are PLANNED with 0 days, so delay_days > 0 keeps 215
Material Shortage Delay Orders =
CALCULATE (
    COUNTROWS ( 'Fact Production Order' ),
    'Dim Reason Code'[reason_code] = "MATERIAL_SHORTAGE",
    'Fact Production Order'[delay_days] > 0,
    USERELATIONSHIP ( 'Dim Date'[date_key], 'Fact Production Order'[planned_start_date_key] )
)

Material Shortage Delay Days =
CALCULATE (
    SUM ( 'Fact Production Order'[delay_days] ),
    'Dim Reason Code'[reason_code] = "MATERIAL_SHORTAGE",
    USERELATIONSHIP ( 'Dim Date'[date_key], 'Fact Production Order'[planned_start_date_key] )
)

Equipment Issue Delay Orders =
CALCULATE (
    COUNTROWS ( 'Fact Production Order' ),
    'Dim Reason Code'[reason_code] = "EQUIPMENT_ISSUE",
    USERELATIONSHIP ( 'Dim Date'[date_key], 'Fact Production Order'[planned_start_date_key] )
)

// Counts supplier codes (Dim Supplier is SCD2) on the shortage runs in context
Suppliers Causing Delays =
CALCULATE (
    DISTINCTCOUNT ( 'Dim Supplier'[supplier_code] ),
    CALCULATETABLE (
        'Fact Production Order',
        'Dim Reason Code'[reason_code] = "MATERIAL_SHORTAGE",
        'Fact Production Order'[delay_days] > 0,
        USERELATIONSHIP ( 'Dim Date'[date_key], 'Fact Production Order'[planned_start_date_key] )
    ),
    'Dim Supplier'[supplier_key] <> -1
)
```

### 3.4 Display Folder: `04 Material vs BOM` (`KPI-SCO-11`)

Two facts sit at different grains (`Fact Production Issue` is product x component x issue; `Fact Production Order` is product x order). Aggregate each cleanly to the active `Dim Item` (product) + `Dim Date` (month/year) filter context before dividing:

```dax
Material Issued Qty =
SUM ( 'Fact Production Issue'[issued_quantity] )

Material Issued Value =
SUM ( 'Fact Production Issue'[issue_value] )

// KPI-SCO-11: Actual raw material consumed per good unit produced
Actual Material per Good Unit =
DIVIDE (
    [Material Issued Qty],
    [Good Output Qty]
)

// Standard BOM quantity per unit: meaningful only for ONE product x component pair, so it is
// BLANK above that level (averaging quantity_per_unit across pairs is not a standard).
BOM Standard Qty per Unit =
IF (
    HASONEVALUE ( 'Dim Item'[item_code] ) && HASONEVALUE ( 'Dim Component'[item_code] ),
    SUM ( 'Ref BOM Standard'[quantity_per_unit] )
)

// Standard material the good output should have used: for every BOM pair in context,
// good units of the product x quantity_per_unit, summed upward. Additive at any level
// (pair, product, component, total), unlike a per-unit average.
// Products are iterated by item_code: Dim Item is SCD2 (one key per price version).
Standard Material Qty =
SUMX (
    SUMMARIZE ( 'Ref BOM Standard', 'Dim Item'[item_code], 'Dim Component'[item_code] ),
    CALCULATE ( [Good Output Qty] )
        * CALCULATE ( SUM ( 'Ref BOM Standard'[quantity_per_unit] ) )
)

// Variance: positive = more material issued than the BOM allows for the good output (scrap/waste)
Material Usage Variance (Qty) =
IF (
    NOT ISBLANK ( [Standard Material Qty] ),
    [Material Issued Qty] - [Standard Material Qty]
)

Material Usage Variance % =
DIVIDE ( [Material Usage Variance (Qty)], [Standard Material Qty] )

// Pairs whose variance is above the overall variance of the current selection.
// A fixed 2% threshold flags all 86 pairs (every pair is 2.67%-3.77% over; total +3.10%),
// so a relative threshold is the only one that separates pairs.
Over-Consumed Component Pairs =
VAR _Overall =
    CALCULATE (
        [Material Usage Variance %],
        ALLSELECTED ( 'Dim Item' ),
        ALLSELECTED ( 'Dim Component' )
    )
RETURN
    COUNTROWS (
        FILTER (
            SUMMARIZE (
                'Fact Production Issue',
                'Dim Item'[item_code],
                'Dim Component'[item_code]
            ),
            [Material Usage Variance %] > _Overall
        )
    )
```

### 3.5 Verification

a. Check `[Production Order Count]`. With no date filter it matches `SELECT COUNT(*) FROM dw.fact_production_order;` (`682`). Under the default `is_operating_period` filter it shows `676`, because the 6 `PLANNED` runs have `completion_date_key = -1`. `[Orders by Planned Start]` shows `682` under the filter.

b. Check `[Material Issued Value]` matches `SELECT SUM(issue_value) FROM dw.fact_production_issue;`.

c. At product x component level, check `[Actual Material per Good Unit]` compares closely with `[BOM Standard Qty per Unit]` (any slight positive variance reflects scrap!) and matches `sql/dw/key_business_queries.sql` query 7.5. At product and total level, check `[Material Usage Variance %]` equals `(SUM issued - SUM(good units x quantity_per_unit)) / SUM(good units x quantity_per_unit)` and is not an average of the pair percentages. Compare at quarter or year level: issues are dated by issue date and output by completion date.

d. Check `[Over-Consumed Component Pairs]` shows `50` of 86 pairs at total level (pairs above the overall +3.10%).

### 3.6 Data Notes

a. **Plan Attainment equals Yield.** Every completed run has good + scrap = planned. Under the default date filter `[Plan Attainment %]` and `[Production Yield %]` are both 96.96%. Over all 682 rows, attainment is 95.67% because the 6 `PLANNED` runs add 16,565 planned units with no output. Page 1 therefore shows `[On-Time Start Rate %]` instead of a second matching card.

b. **Delay days are skewed.** 2 runs have 2,552 days each. The top 8 runs make up 7,782 of 14,999 total delay days (52%). The average over delayed runs is 66.7 days; the median is 20. Show `[Median Delay Days (Delayed Runs)]` next to the average.

c. **Unknown Supplier.** 4 `MATERIAL_SHORTAGE` runs have no PO line. Their 81 delay days sit on `Unknown Supplier` (`supplier_key = -1`). They count in `[Material Shortage Delay Days]` but not in `[Suppliers Causing Delays]`.

---

## 4. Visual-by-Visual Page Layout Specification

### 4.1 Page 1: `Mfg 01 - Overview`

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **6 New KPI Cards** | `[Production Order Count]`, `[On-Time Start Rate %]`, `[Production Yield %]`, `[Scrap Rate %]`, `[Scrap Value]`, `[Avg Production Delay Days]` (subtitle: `[Median Delay Days (Delayed Runs)]`) | YoY % reference labels; semantic coloring (high Yield green, high Scrap/Delay red). `[Plan Attainment %]` stays in the combo chart and matrix; as a card it would repeat Yield (§3.6a). |
| b | **Clustered Column + Line Chart** | X-axis: `Dim Date` hierarchy; Columns: `[Planned Qty]`, `[Good Output Qty]`; Line: `[Plan Attainment %]` | Drill-down enabled (`Year -> Quarter -> Month`). |
| c | **Line Chart** | X-axis: `Dim Date[year_month]`; Y-axis: `[Production Yield %]` | Fixed Y-axis range (`85%` to `100%`) so yield variations remain legible. |
| d | **Product Category Matrix** | Rows: `Dim Item[category_name] -> item_name`; Values: `[Production Order Count]`, `[Good Output Qty]`, `[Plan Attainment %]`, `[Production Yield %]`, `[Scrap Value]`, `[Avg Production Delay Days]` | Hover tooltip `TT_Production_Item`. |

### 4.2 Page 2: `Mfg 02 - Yield & Scrap` (`KPI-SCO-07`, `KPI-SCO-08`)

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **Pareto Combo Chart** | X-axis: `Dim Item[item_name]` (made items sorted by Scrap Value desc); Column: `[Scrap Value]`; Line: `[Scrap Rate %]` | Surfaces top scrap-cost products quickly. |
| b | **Horizontal Bar Chart** | Y-axis: `Dim Item[item_name]`; X-axis: `[Production Yield %]` | Sorted ascending (lowest yield at top) with conditional bar colors. |
| c | **Column Chart** | X-axis: `Dim Date[year_month]`; Y-axis: `[Scrap Value]` | Trend line enabled to detect drift or spikes. |
| d | **Heatmap Matrix** | Rows: `Dim Item[category_name]`; Columns: `Dim Date[year]`; Values: `[Production Yield %]` | Color scale: `#FEE2E2` -> `#DCFCE7`. |

### 4.3 Page 3: `Mfg 03 - Delays & Reasons` (`KPI-SCO-09`, `KPI-SCO-10`)

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **Delay Reason Donut / Bar** | Legend/Y-axis: `Dim Reason Code[reason_code]` (`MATERIAL_SHORTAGE`, `EQUIPMENT_ISSUE`, `NONE`); Values: `[Orders by Planned Start]`, `[Total Production Delay Days]` | Colors: `MATERIAL_SHORTAGE` (`#D97706`), `EQUIPMENT_ISSUE` (`#B91C1C`), `NONE` (`#2E7D32`). |
| b | **Delay Band Histogram** | X-axis: `Fact Production Order[Delay Band]` (sorted `1..5`); Y-axis: `[Orders by Planned Start]` | Shows distribution from `0 Days` up to `11+ Days`. |
| c | **Stacked Column Trend** | X-axis: `Dim Date[year]`; Y-axis: `[Delayed Production Orders]`; Legend: `Dim Reason Code[reason_code]` | Compares plant equipment reliability vs supplier shortages year by year. |
| d | **Decomposition Tree (AI Visual)** | Analyze: `[Total Production Delay Days]`; Explain by: `Dim Reason Code[reason_code]`, `Dim Supplier[supplier_name]`, `Dim Item[category_name]`, `Dim Item[item_name]` | Interactive root-cause tree expanding from total delay days down to the exact item and vendor. |

### 4.4 Page 4: `Mfg 04 - Supplier Impact` (`KPI-EXE-05`)

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **4 KPI Cards** | `[Material Shortage Delay Orders]`, `[Material Shortage Delay Days]`, `[Suppliers Causing Delays]`, `[Equipment Issue Delay Orders]` | Contrasts supplier-driven delays against internal plant equipment issues. |
| b | **Horizontal Bar Chart** | Y-axis: `Dim Supplier[supplier_name]` (filtered `reason_code = "MATERIAL_SHORTAGE"`); X-axis: `[Material Shortage Delay Days]` | **Right-click Drill-Through -> Procurement's `DT_Supplier_Profile`**! `Unknown Supplier` shows 81 days from 4 runs with no PO line (§3.6c). |
| c | **Supplier x Product Matrix** | Rows: `Dim Supplier[supplier_name]`; Columns: `Dim Item[category_name]`; Values: `[Material Shortage Delay Days]` | Color heatmap identifying concentrated single-vendor risk. |
| d | **Traceability Audit Table** | `production_order_number`, `Planned Start Date` (§2.2), `Dim Item[item_code]`, `Dim Supplier[supplier_name]`, `delayed_by_po_line_id`, `delay_days`, `status` | **Right-click Drill-Through -> `DT_Production_Order`**. |

### 4.5 Page 5: `Mfg 05 - Material vs BOM` (`KPI-SCO-11`)

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **4 KPI Cards** | `[Material Issued Value]`, `[Over-Consumed Component Pairs]`, `[Material Usage Variance %]` (overall), `[Good Output Qty]` | Quick health summary. |
| b | **Clustered Bar Chart** | Y-axis: `Dim Component[item_name]`; X-axis: `[Standard Material Qty]` (`#6C7A89`), `[Material Issued Qty]` (`#1B365D`) | Side-by-side standard vs actual quantity per raw material, summed over every product that uses it (a per-unit figure is not comparable across products). |
| c | **Diverging Variance Bar Chart** | Y-axis: `Dim Component[item_name]`; X-axis: `[Material Usage Variance %]` | Amber (at or below the overall variance, ~3.1%), Red (above it). Add a constant line at the overall variance. Every pair is over standard (2.67%-3.77%), so a fixed 2% cut would turn every bar red. |
| d | **BOM Reconciliation Matrix** | Rows: `Dim Item[item_name]` (Finished Good) -> `Dim Component[item_name]` (Raw Material); Values: `[Good Output Qty]`, `[Material Issued Qty]`, `[Standard Material Qty]`, `[BOM Standard Qty per Unit]`, `[Actual Material per Good Unit]`, `[Material Usage Variance %]`, `[Material Issued Value]` | Drill-down enabled inside one crisp table. `[BOM Standard Qty per Unit]` shows only on product x component rows; subtotals use `[Standard Material Qty]`. |

### 4.6 Hidden Drill-Through Page: `DT_Production_Order`

Target field: **`Fact Production Order[production_order_number]`**.

`Fact Production Issue` has no relationship to `Fact Production Order`, so the drill-through filter does not reach it on its own. Issue measures on this page use `TREATAS`. Header values are measures, not raw columns.

```dax
// Issue values for the drilled order
DT Issued Qty =
CALCULATE (
    [Material Issued Qty],
    TREATAS (
        VALUES ( 'Fact Production Order'[production_order_id] ),
        'Fact Production Issue'[production_order_id]
    )
)
// Same pattern for DT Issued Value on [Material Issued Value]

// Header values (same MAXX + RELATED pattern for Dim Item[category_name],
// Dim Location[location_code], Dim Reason Code[reason_code], Dim Supplier[supplier_name])
DT Product =
MAXX ( 'Fact Production Order', RELATED ( 'Dim Item'[item_name] ) )

DT Completion Date =
LOOKUPVALUE (
    'Dim Date'[full_date],
    'Dim Date'[date_key], MAX ( 'Fact Production Order'[completion_date_key] )
)
// DT Planned Start = MAX ( 'Fact Production Order'[Planned Start Date] );
// DT Status = MAX ( 'Fact Production Order'[status] );
// DT PO Line = MAX ( 'Fact Production Order'[delayed_by_po_line_id] )
```

- Header card: `[DT Product]`, `[DT Category]`, `[DT Location]` (`PLANT`), `[DT Status]`, `[DT Planned Start]`, `[DT Completion Date]`
- KPI strip: `[Planned Qty]`, `[Good Output Qty]`, `[Scrap Qty]`, `[Production Yield %]`, `[Total Production Delay Days]`, `[DT Delay Reason]`
- If `MATERIAL_SHORTAGE`: `[DT Delay Supplier]` and `[DT PO Line]` callout box
- **Component Issues Table:** `Dim Component[item_code]`, `Dim Component[item_name]`, `[DT Issued Qty]`, `[DT Issued Value]`

---

## 5. Verification & SQL Tie-Out

| # | Check | Sample Period | SQL Query (`DF_DW`) | Expected Result |
|---|---|---|---|---|
| a | `Production Order Count` | `2010-2019` | `SELECT COUNT(*) FROM dw.fact_production_order;` (no filter) and `SELECT COUNT(*) FROM dw.fact_production_order WHERE completion_date_key <> -1;` (default filter) | `682` with no date filter; `676` under the default `is_operating_period` filter (6 `PLANNED` runs have no completion date) |
| b | `Production Yield %` | `2010-2019` | `SELECT 100.0 * SUM(good_quantity) / NULLIF(SUM(good_quantity + scrap_quantity), 0) FROM dw.fact_production_order;` | Exact match (`96.96%`) |
| b2 | `Plan Attainment %` | `2010-2019` | `SELECT 100.0 * SUM(good_quantity) / SUM(planned_quantity) FROM dw.fact_production_order WHERE completion_date_key <> -1;` | `96.96%` under the default filter (equals Yield). Over all 682 rows it is `95.67%`. |
| c | `Material Shortage Delay Days` | `2015` (planned start) | `SELECT SUM(f.delay_days) FROM dw.fact_production_order f JOIN dw.dim_date d ON d.date_key=f.planned_start_date_key WHERE d.year=2015 AND f.delay_reason_code='MATERIAL_SHORTAGE';` | Exact match (`1,551`; all years `14,937`) |
| c2 | `Material Shortage Delay Orders` | `2010-2019` | `SELECT COUNT(*) FROM dw.fact_production_order WHERE delay_reason_code='MATERIAL_SHORTAGE' AND delay_days > 0;` | Exact match (`215`) |
| d | `Material Issued Qty` | `2010-2019` | `SELECT SUM(issued_quantity) FROM dw.fact_production_issue;` | Exact match |
| e | Cross-check `EQUIPMENT_ISSUE` | `2010-2019` | `SELECT COUNT(*) FROM dw.fact_production_order WHERE delay_reason_code='EQUIPMENT_ISSUE' AND delayed_by_po_line_id IS NOT NULL;` | **`0`** |
