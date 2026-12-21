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
| Fact Tables Used | `Fact Production Order` (739 runs), `Fact Production Issue` (2,841 issues), `Ref BOM Standard` (86 rows) |

---

## 1. Page Architecture

| # | Page Name | Tab Visibility | Primary Business Question | Key Visuals |
|---|---|---|---|---|
| 1 | `Mfg 01 - Overview` | Visible | Are Canton Plant production runs meeting plan, maintaining yield, and starting on schedule? | 6 KPI cards (`Production Orders`, `Plan Attainment %`, `Production Yield %`, `Scrap Rate %`, `Scrap Value`, `Avg Delay Days`), Monthly Planned vs Good Output Combo Chart, Production Yield % Trend Line, Category Output Scorecard Matrix |
| 2 | `Mfg 02 - Yield & Scrap` | Visible | Where are we losing units and dollars to scrap? | **Scrap Value & Scrap Rate % Pareto by Finished Product**, Yield % Distribution Bar (`item_name` sorted worst-first), Monthly Scrap Value Trend, Yield % Heatmap (`Category x Year`) |
| 3 | `Mfg 03 - Delays & Reasons` | Visible | How often do runs start late, and why (`MATERIAL_SHORTAGE` vs `EQUIPMENT_ISSUE`)? | **Delay Count & Days by Reason Code** (`MATERIAL_SHORTAGE`, `EQUIPMENT_ISSUE`, `No Delay`), Monthly Delayed Orders Trend (stacked by reason), **Decomposition Tree (AI Visual)** analyzing `Total Delay Days` by Reason -> Supplier -> Product Category -> Item, Delay Days Histogram |
| 4 | `Mfg 04 - Supplier Impact` | Visible | Which suppliers and PO lines directly caused plant material-shortage delays (`KPI-EXE-05`)? | 4 KPI cards (`Shortage Orders`, `Shortage Delay Days`, `Impacted SKUs`, `Suppliers Causing Delays`), **Horizontal Bar: Delay Days by Supplier** (right-click drill-through to Procurement's `DT_Supplier_Profile`!), Supplier x Finished Product Impact Matrix, **Traceability Audit Table** (`production_order_number`, `planned_start_date`, `supplier_name`, `delayed_by_po_line_id`, `delay_days`) |
| 5 | `Mfg 05 - Material vs BOM` | Visible | Are raw materials consumed per good unit aligned with the standard Bill of Materials (`KPI-SCO-11`)? | 4 KPI cards (`Total Material Issued Value`, `Components Tracked`, `Avg Usage Variance %`, `Over-Consumed Components`), **Actual vs BOM Standard Qty per Unit Clustered Bar**, Variance % Outliers Chart, **BOM Reconciliation Matrix** (`Product` -> `Component` via `USERELATIONSHIP` on `component_item_key`) |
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
| Produces | a. `Delay Status` & `Delay Band` columns on `Fact Production Order`<br>b. Verified `component_item_key` inactive relationship + disconnected `Dim Component` option (recommended for Matrix rows!) |

### 2.1 Practical Modeling Tip for `Mfg 05 - Material vs BOM`

`Fact Production Issue` and `Ref BOM Standard` reference **`Dim Item` twice**: once as the **finished product** (`product_item_key`) and once as the **raw-material component** (`component_item_key`).

To show **both** Finished Product Name and Component Name side-by-side in the same Matrix visual cleanly without complex `TREATAS`:
- Import a lightweight role-playing dimension **`Dim Component`** from `rpt.vw_dim_item` filtered to `WHERE item_type = 'RAW_MATERIAL' AND is_current = 1`.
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

### 2.3 Verification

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

```dax
// KPI-SCO-09: Production Delay Days
Avg Production Delay Days =
AVERAGE ( 'Fact Production Order'[delay_days] )

Total Production Delay Days =
SUM ( 'Fact Production Order'[delay_days] )

Delayed Production Orders =
CALCULATE (
    COUNTROWS ( 'Fact Production Order' ),
    'Fact Production Order'[delay_days] > 0
)

On-Time Start Rate % =
1 - DIVIDE ( [Delayed Production Orders], [Production Order Count] )

// KPI-SCO-10 & KPI-EXE-05: Material Shortage Attribution
Material Shortage Delay Orders =
CALCULATE (
    COUNTROWS ( 'Fact Production Order' ),
    'Dim Reason Code'[reason_code] = "MATERIAL_SHORTAGE"
)

Material Shortage Delay Days =
CALCULATE (
    SUM ( 'Fact Production Order'[delay_days] ),
    'Dim Reason Code'[reason_code] = "MATERIAL_SHORTAGE"
)

Equipment Issue Delay Orders =
CALCULATE (
    COUNTROWS ( 'Fact Production Order' ),
    'Dim Reason Code'[reason_code] = "EQUIPMENT_ISSUE"
)

Suppliers Causing Delays =
CALCULATE (
    DISTINCTCOUNT ( 'Fact Production Order'[delay_supplier_key] ),
    'Dim Reason Code'[reason_code] = "MATERIAL_SHORTAGE",
    'Fact Production Order'[delay_supplier_key] <> -1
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

// Standard BOM quantity per unit (from Ref BOM Standard)
BOM Standard Qty per Unit =
AVERAGE ( 'Ref BOM Standard'[quantity_per_unit] )

// Variance: Positive = using more material than standard (scrap/waste signal!)
Material Usage Variance (Units) =
IF (
    NOT ISBLANK ( [Actual Material per Good Unit] )
        && NOT ISBLANK ( [BOM Standard Qty per Unit] ),
    [Actual Material per Good Unit] - [BOM Standard Qty per Unit]
)

Material Usage Variance % =
DIVIDE ( [Material Usage Variance (Units)], [BOM Standard Qty per Unit] )

Over-Consumed Component Pairs =
COUNTROWS (
    FILTER (
        SUMMARIZE (
            'Fact Production Issue',
            'Dim Item'[item_code],
            'Dim Component'[item_code]
        ),
        [Material Usage Variance %] > 0.02
    )
)
```

### 3.5 Verification

a. Check `[Production Order Count]` matches `SELECT COUNT(*) FROM dw.fact_production_order;` (`739`).

b. Check `[Material Issued Value]` matches `SELECT SUM(issue_value) FROM dw.fact_production_issue;`.

c. Check `[Actual Material per Good Unit]` for finished products compares closely with `[BOM Standard Qty per Unit]` (any slight positive variance reflects scrap!).

---

## 4. Visual-by-Visual Page Layout Specification

### 4.1 Page 1: `Mfg 01 - Overview`

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **6 New KPI Cards** | `[Production Order Count]`, `[Plan Attainment %]`, `[Production Yield %]`, `[Scrap Rate %]`, `[Scrap Value]`, `[Avg Production Delay Days]` | YoY % reference labels; semantic coloring (high Yield green, high Scrap/Delay red). |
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
| a | **Delay Reason Donut / Bar** | Legend/Y-axis: `Dim Reason Code[reason_code]` (`MATERIAL_SHORTAGE`, `EQUIPMENT_ISSUE`, `NONE`); Values: `[Production Order Count]`, `[Total Production Delay Days]` | Colors: `MATERIAL_SHORTAGE` (`#D97706`), `EQUIPMENT_ISSUE` (`#B91C1C`), `NONE` (`#2E7D32`). |
| b | **Delay Band Histogram** | X-axis: `Fact Production Order[Delay Band]` (sorted `1..5`); Y-axis: `[Production Order Count]` | Shows distribution from `0 Days` up to `11+ Days`. |
| c | **Stacked Column Trend** | X-axis: `Dim Date[year]`; Y-axis: `[Delayed Production Orders]`; Legend: `Dim Reason Code[reason_code]` | Compares plant equipment reliability vs supplier shortages year by year. |
| d | **Decomposition Tree (AI Visual)** | Analyze: `[Total Production Delay Days]`; Explain by: `reason_code`, `delay_supplier_name`, `category_name`, `item_name` | Interactive root-cause tree expanding from total delay days down to the exact item and vendor. |

### 4.4 Page 4: `Mfg 04 - Supplier Impact` (`KPI-EXE-05`)

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **4 KPI Cards** | `[Material Shortage Delay Orders]`, `[Material Shortage Delay Days]`, `[Suppliers Causing Delays]`, `[Equipment Issue Delay Orders]` | Contrasts supplier-driven delays against internal plant equipment issues. |
| b | **Horizontal Bar Chart** | Y-axis: `Dim Supplier[supplier_name]` (filtered `reason_code = "MATERIAL_SHORTAGE"`); X-axis: `[Material Shortage Delay Days]` | **Right-click Drill-Through -> Procurement's `DT_Supplier_Profile`**! |
| c | **Supplier x Product Matrix** | Rows: `Dim Supplier[supplier_name]`; Columns: `Dim Item[category_name]`; Values: `[Material Shortage Delay Days]` | Color heatmap identifying concentrated single-vendor risk. |
| d | **Traceability Audit Table** | `production_order_number`, `planned_start_date`, `item_code`, `delay_supplier_name`, `delayed_by_po_line_id`, `delay_days`, `status` | **Right-click Drill-Through -> `DT_Production_Order`**. |

### 4.5 Page 5: `Mfg 05 - Material vs BOM` (`KPI-SCO-11`)

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **4 KPI Cards** | `[Material Issued Value]`, `[Over-Consumed Component Pairs]`, `[Material Usage Variance %]` (overall), `[Good Output Qty]` | Quick health summary. |
| b | **Clustered Bar Chart** | Y-axis: `Dim Component[item_name]`; X-axis: `[BOM Standard Qty per Unit]` (`#6C7A89`), `[Actual Material per Good Unit]` (`#1B365D`) | Side-by-side comparison per raw material. |
| c | **Diverging Variance Bar Chart** | Y-axis: `Dim Component[item_name]`; X-axis: `[Material Usage Variance %]` | Green (`<= 0%`), Amber (`0-2%`), Red (`> 2%`). |
| d | **BOM Reconciliation Matrix** | Rows: `Dim Item[item_name]` (Finished Good) -> `Dim Component[item_name]` (Raw Material); Values: `[Good Output Qty]`, `[Material Issued Qty]`, `[BOM Standard Qty per Unit]`, `[Actual Material per Good Unit]`, `[Material Usage Variance %]`, `[Material Issued Value]` | Drill-down enabled inside one crisp table! |

### 4.6 Hidden Drill-Through Page: `DT_Production_Order`

Target field: **`Fact Production Order[production_order_number]`**:
- Header card: Product, Category, Location (`PLANT`), Status, Planned Start, Completion Date
- KPI strip: Planned Qty, Good Qty, Scrap Qty, Yield %, Delay Days, Delay Reason
- If `MATERIAL_SHORTAGE`: linked `delay_supplier_name` and `delayed_by_po_line_id` callout box
- **Component Issues Table:** `Dim Component[item_code]`, `item_name`, `[Material Issued Qty]`, `[Material Issued Value]`

---

## 5. Verification & SQL Tie-Out

| # | Check | Sample Period | SQL Query (`DF_DW`) | Expected Result |
|---|---|---|---|---|
| a | `Production Order Count` | `2010-2019` | `SELECT COUNT(*) FROM dw.fact_production_order;` | Exact match (`739`) |
| b | `Production Yield %` | `2010-2019` | `SELECT 100.0 * SUM(good_quantity) / NULLIF(SUM(good_quantity + scrap_quantity), 0) FROM dw.fact_production_order;` | Exact match |
| c | `Material Shortage Delay Days` | `2010-2019` | `SELECT SUM(delay_days) FROM dw.fact_production_order WHERE delay_reason_code = 'MATERIAL_SHORTAGE';` | Exact match |
| d | `Material Issued Qty` | `2010-2019` | `SELECT SUM(issued_quantity) FROM dw.fact_production_issue;` | Exact match |
| e | Cross-check `EQUIPMENT_ISSUE` | `2010-2019` | `SELECT COUNT(*) FROM dw.fact_production_order WHERE delay_reason_code='EQUIPMENT_ISSUE' AND delayed_by_po_line_id IS NOT NULL;` | **`0`** |
