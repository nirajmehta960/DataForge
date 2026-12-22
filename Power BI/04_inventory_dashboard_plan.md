# Inventory Analytics Dashboard Plan

**Purpose:**

a. Provide a **5-page** (+ 1 hidden cross-domain drill-through page + 1 custom tooltip page) inventory dashboard covering closing stock value and quantity on hand, inventory turnover, stockout days and rates, reorder point action lists, slow-moving / ageing stock (`>= 90 days`), warehouse & location comparisons, and plant-to-DC stock transfers.

b. Implement all 8 inventory KPIs (`KPI-INV-01` through `KPI-INV-08`) from [kpi_dictionary.csv](../docs/requirements/kpi_dictionary.csv) plus plant-to-DC transfer expedite cost (`KPI-FIN-07` transfer share).

c. Demonstrate **semi-additive closing-balance DAX** (preventing accidental sums across dates), **What-If safety buffer simulation**, **inline SVG days-of-cover / ROP bars**, and a **cross-domain Item Movement & Moving Weighted Average Cost drill-through page**.

Part of the [Power BI Master Plan](README.md). Sections labelled **Task** require action. Every other section is reference.

| Metadata | Value |
|---|---|
| Owner Role | Supply chain lead (Procurement lead reviews) |
| Pages | 5 visible + 1 hidden drill-through (`DT_Item_Movement_History`) + 1 tooltip (`TT_Item_Stock`) |
| Measure Table | `_Measures_Inventory` |
| Fact Tables Used | `Fact Inventory Daily` (1,468,506 rows), `Fact Inventory Movement` (649,046 rows), `Fact Stock Transfer` (2,712 rows) |
| Shared Measures | `[COGS]` from `_Measures_Finance` (plan 02) |
| Default Report Filter | `'Dim Date'[is_operating_period] = "2010-2019 Operating"` |

---

## 1. Page Architecture

| # | Page Name | Tab Visibility | Primary Business Question | Key Visuals |
|---|---|---|---|---|
| 1 | `Inv 01 - Health Overview` | Visible | What is our stock worth today, how fast is it turning, and how healthy are stock levels across locations? | 6 KPI cards (`Inventory Value`, `Qty on Hand`, `Annualized Turnover`, `Stockout Rate %`, `Item-Locations Below ROP`, `Slow-Moving Value`), Monthly Closing Value Area Chart (grouped by `location_type` / `item_type`), Turnover by Category Horizontal Bar, Location Stock Matrix (with inline SVG utilization/status bar) |
| 2 | `Inv 02 - Stockouts & ROP` | Visible | Where are we running out of stock or falling below reorder point, and what needs reordering? | `P_ROP_Buffer_Pct` slider + Stockout KPI strip (`Stockout Days`, `Stockout Rate %`, `Item-Locations Below ROP`, `Simulated Item-Locations Below ROP`), **Monthly Stockout Rate vs Transfer Expedite Cost Combo Chart**, Stockout Heatmap (`Category x Location`), **Reorder Action Workbench Table** (Qty On Hand vs Reorder Point + What-If buffer slider!) |
| 3 | `Inv 03 - Slow-Moving & Ageing` | Visible | Which stock has sat untouched for 90+ days and how much capital is tied up? | **Ageing Stock Band Stacked Column** (`0-30`, `31-60`, `61-90`, `91-180`, `180+ Days`), Slow-Moving Value Trend (`>= 90 days`), Share of Total Inventory Value Donut, Slow-Moving SKU Action Table (with Days Since Last Movement & Value tied up) |
| 4 | `Inv 04 - Locations & Transfers` | Visible | How is inventory distributed between the Canton Plant and the 4 DCs, and how smoothly do transfers move? | Plant vs 4 DCs Stock Value & Item Mix Stacked Bar, **Transfer Summary Matrix by Destination DC** (every transfer ships `PLANT` -> DC, so no from -> to matrix), Transit Days by Destination DC Column Chart (fixed per DC: `DC_EAST` 1, `DC_SOUTHEAST` 2, `DC_CENTRAL` 3, `DC_WEST` 4 days), Transfer Expedite Cost & Count Trend |
| 5 | `Inv 05 - ABC & Turnover` | Visible | Which SKUs drive turnover and working capital efficiency (ABC vs Fast/Slow)? | **Dynamic ABC Value Classification Pareto Chart**, Turnover vs Closing Value Quadrant Scatter (`item_name`), Fast/Slow/Non-Moving Matrix, Item Drill-Through Launcher (right-click any item -> `DT_Item_Movement_History`) |
| 6 | `DT_Item_Movement_History` | Hidden (`Drill-through`) | What movements happened for this item, and how did its Moving Weighted Average Cost evolve? | Drill-through on `Dim Item[item_code]` (accessible from Inventory, Sales, Procurement, and Manufacturing!); displays **Moving Weighted Avg Cost Line Chart**, IN vs OUT Movement Waterfall (`OPENING_BALANCE`, `PURCHASE_RECEIPT`, `PRODUCTION_RECEIPT`, `TRANSFER_IN`, `PRODUCTION_ISSUE`, `TRANSFER_OUT`, `SALES_SHIPMENT`), Stock Balance Curve, Detailed Transaction Table |
| 7 | `TT_Item_Stock` | Hidden (`Tooltip`) | Quick item balance snapshot on hover | Compact `320 x 240` tooltip showing Closing Qty, Closing Value, Reorder Point, Days Since Last Movement, and Stockout Days (last 90d) |

---

## 2. Task — Set Up Ageing Band Columns and What-If Buffer Parameter

**Purpose:** Set up the ageing band columns (already in the view) and add a What-If reorder point multiplier for planning analysis.

| Field | Value |
|---|---|
| Owner | Supply chain lead |
| Files | `bi/powerbi/DataForge.SemanticModel/tables/` |
| Consumes | a. `Fact Inventory Daily` from [README.md](README.md) task 4.2 |
| Produces | a. Sort-by setting on the view columns `movement_age_band` / `movement_age_sort`<br>b. `P_ROP_Buffer_Pct` What-If parameter |

### 2.1 Ageing Band Columns on `Fact Inventory Daily` (1,468,506 Rows)

`rpt.vw_fact_inventory_daily` already has `movement_age_band` and `movement_age_sort`. Do not add a DAX calculated column. The bands are:

| `movement_age_sort` | `movement_age_band` | `days_since_last_movement` |
|---|---|---|
| 1 | `0-30 Days` | 0-30 |
| 2 | `31-60 Days` | 31-60 |
| 3 | `61-90 Days` | 61-90 |
| 4 | `91-180 Days` | 91-180 |
| 5 | `180+ Days` | 181+ |

Sort `movement_age_band` by `movement_age_sort`. Hide `movement_age_sort`.

**Note:** the slow-moving rule is `>= 90` days, so day 90 sits in `61-90 Days` but still counts as slow-moving.

### 2.2 What-If Parameter: `P_ROP_Buffer_Pct`

Using **Modeling -> New parameter -> Numeric range**:
- Name: `P_ROP_Buffer_Pct`
- Data type: `Decimal number`
- Minimum: `-0.20` (`-20%`)
- Maximum: `0.50` (`+50%`)
- Increment: `0.05` (`+5%`)
- Default: `0`

*(Simulates how many additional item-location pairs fall below reorder point if safety stock / ROP is raised by +10% or +20%.)*

### 2.3 Verification

a. Check `Fact Inventory Daily` row count (~1.47M rows) and verify total table size in DAX Studio stays compact (target < 40 MB).

b. Confirm `movement_age_band` sorts chronologically `0-30 Days` -> `180+ Days`.

---

## 3. Task — Create Inventory DAX Measures (`_Measures_Inventory`)

**Purpose:** Implement `KPI-INV-01` through `KPI-INV-08`, semi-additive closing balances, annualized turnover, plant-to-DC transfers by destination, and moving weighted average cost tracking.

| Field | Value |
|---|---|
| Owner | Supply chain lead (Procurement lead reviews) |
| Files | `bi/powerbi/DataForge.SemanticModel/tables/_Measures_Inventory.tmdl` |
| Consumes | a. `Fact Inventory Daily`, `Fact Inventory Movement`, `Fact Stock Transfer`, `Dim Location`<br>b. `[COGS]` from `_Measures_Finance` ([02_finance_dashboard_plan.md](02_finance_dashboard_plan.md)) |
| Produces | a. Governed DAX measures organized in 6 display folders |

### 3.1 Display Folder: `01 Stock Balance` (Semi-Additive Rules!)

**Critical rule:** Never write `SUM('Fact Inventory Daily'[closing_value])` without fixing the date to **one snapshot day**. Otherwise selecting a full year multiplies inventory by `365x`.

```dax
// Helper: Latest snapshot date in the selected dates.
// REMOVEFILTERS on the fact ignores fact-column filters (age band, stockout and ROP flags),
// so every age band uses the same snapshot day (2019 -> 20191231 in every band).
// VALUES keeps the Dim Date selection.
_Snapshot Date Key =
CALCULATE (
    MAX ( 'Fact Inventory Daily'[date_key] ),
    REMOVEFILTERS ( 'Fact Inventory Daily' ),
    VALUES ( 'Dim Date'[date_key] )
)

// Card subtitle: snapshot date, not MAX('Dim Date'[full_date]) (that returns 2020-12-31 without the default filter)
Snapshot Date Label =
VAR _K = [_Snapshot Date Key]
RETURN
    IF (
        NOT ISBLANK ( _K ),
        "As of "
            & FORMAT ( DATE ( INT ( _K / 10000 ), MOD ( INT ( _K / 100 ), 100 ), MOD ( _K, 100 ) ), "YYYY-MM-DD" )
    )

// KPI-INV-01: Inventory Value (semi-additive closing balance)
Inventory Value =
VAR _SnapKey = [_Snapshot Date Key]
RETURN
    CALCULATE (
        SUM ( 'Fact Inventory Daily'[closing_value] ),
        'Dim Date'[date_key] = _SnapKey
    )

// KPI-INV-02: Inventory Quantity on Hand (semi-additive closing balance)
Inventory Qty on Hand =
VAR _SnapKey = [_Snapshot Date Key]
RETURN
    CALCULATE (
        SUM ( 'Fact Inventory Daily'[closing_quantity] ),
        'Dim Date'[date_key] = _SnapKey
    )

// Daily average inventory value: company (or slice) value per day, averaged over the days (Turnover denominator, KPI-INV-03)
Avg Daily Inventory Value =
AVERAGEX (
    VALUES ( 'Dim Date'[date_key] ),
    CALCULATE ( SUM ( 'Fact Inventory Daily'[closing_value] ) )
)

// Average Unit Cost on snapshot date
Snapshot Avg Unit Cost =
DIVIDE ( [Inventory Value], [Inventory Qty on Hand] )
```

### 3.2 Display Folder: `02 Turnover`

```dax
// KPI-INV-03: Period Turnover & Annualized Turnover
// [COGS] comes from _Measures_Finance (plan 02) and is sales COGS only.
// RAW_MATERIAL items and the PLANT location have no sales COGS, so they show 0 (blank) turnover.
Inventory Turnover (Period) =
DIVIDE ( [COGS], [Avg Daily Inventory Value] )

Inventory Turnover (Annualized) =
VAR _Days = DISTINCTCOUNT ( 'Fact Inventory Daily'[date_key] )
RETURN
    DIVIDE ( [COGS], [Avg Daily Inventory Value] ) * DIVIDE ( 365, MAX ( _Days, 1 ) )

// Days Inventory Outstanding (DIO)
DIO (Days) =
DIVIDE ( 365, [Inventory Turnover (Annualized)] )
```

### 3.3 Display Folder: `03 Stockouts & ROP`

```dax
// KPI-INV-04
Stockout Days =
CALCULATE (
    COUNTROWS ( 'Fact Inventory Daily' ),
    'Fact Inventory Daily'[is_stockout] = TRUE ()
)

// KPI-INV-05
Stockout Rate % =
DIVIDE ( [Stockout Days], COUNTROWS ( 'Fact Inventory Daily' ) )

// KPI-INV-08: Item-locations below reorder point (evaluated on latest snapshot date!)
// Counts item x location rows, not distinct items: 105 item-locations (60 distinct items) on 2019-12-31.
// Label visuals "Item-Locations Below ROP".
Items Below ROP =
VAR _SnapKey = [_Snapshot Date Key]
RETURN
    CALCULATE (
        COUNTROWS ( 'Fact Inventory Daily' ),
        'Dim Date'[date_key] = _SnapKey,
        'Fact Inventory Daily'[is_below_reorder_point] = TRUE ()
    )

Value Below ROP =
VAR _SnapKey = [_Snapshot Date Key]
RETURN
    CALCULATE (
        SUM ( 'Fact Inventory Daily'[closing_value] ),
        'Dim Date'[date_key] = _SnapKey,
        'Fact Inventory Daily'[is_below_reorder_point] = TRUE ()
    )

// Reorder point summed on the snapshot date (never across dates)
Reorder Point (Snapshot) =
VAR _SnapKey = [_Snapshot Date Key]
RETURN
    CALCULATE (
        SUM ( 'Fact Inventory Daily'[reorder_point] ),
        'Dim Date'[date_key] = _SnapKey
    )

// What-If Scenario: Item-locations below buffered reorder point (label "Simulated Item-Locations Below ROP")
Simulated Items Below ROP =
VAR _SnapKey = [_Snapshot Date Key]
VAR _Mult = 1 + 'P_ROP_Buffer_Pct'[P_ROP_Buffer_Pct Value]
RETURN
    CALCULATE (
        COUNTROWS (
            FILTER (
                'Fact Inventory Daily',
                'Fact Inventory Daily'[closing_quantity]
                    < 'Fact Inventory Daily'[reorder_point] * _Mult
            )
        ),
        'Dim Date'[date_key] = _SnapKey
    )
```

### 3.4 Display Folder: `04 Slow-Moving`

```dax
// KPI-INV-06: Slow-Moving Items (>= 90 days since last movement) on snapshot date
Slow-Moving Item-Locations =
VAR _SnapKey = [_Snapshot Date Key]
RETURN
    CALCULATE (
        COUNTROWS ( 'Fact Inventory Daily' ),
        'Dim Date'[date_key] = _SnapKey,
        'Fact Inventory Daily'[days_since_last_movement] >= 90
    )

Slow-Moving Value =
VAR _SnapKey = [_Snapshot Date Key]
RETURN
    CALCULATE (
        SUM ( 'Fact Inventory Daily'[closing_value] ),
        'Dim Date'[date_key] = _SnapKey,
        'Fact Inventory Daily'[days_since_last_movement] >= 90
    )

Slow-Moving Share % =
DIVIDE ( [Slow-Moving Value], [Inventory Value] )

// KPI-INV-07
Avg Days Since Last Movement =
VAR _SnapKey = [_Snapshot Date Key]
RETURN
    CALCULATE (
        AVERAGE ( 'Fact Inventory Daily'[days_since_last_movement] ),
        'Dim Date'[date_key] = _SnapKey
    )

// Inline SVG Reorder Status Bar (Set Data Category = Image URL)
ROP Fill Bar SVG =
VAR _Qty = [Inventory Qty on Hand]
VAR _ROP = [Reorder Point (Snapshot)]
VAR _Pct = MIN ( 1.0, DIVIDE ( _Qty, MAX ( _ROP * 2, 1 ) ) )
VAR _Color =
    SWITCH (
        TRUE (),
        _Qty <= 0,    "%23B91C1C",
        _Qty < _ROP,  "%23D97706",
        "%232E7D32"
    )
VAR _W = FORMAT ( _Pct * 100, "0.0" )
RETURN
    "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='105' height='16' viewBox='0 0 105 16'>"
        & "<rect x='0' y='2' width='100' height='12' rx='3' fill='%23E2E8F0'/>"
        & "<rect x='0' y='2' width='" & _W & "' height='12' rx='3' fill='" & _Color & "'/>"
        & "<line x1='50' y1='0' x2='50' y2='16' stroke='%231E293B' stroke-width='1.5'/></svg>"
```

### 3.5 Display Folder: `05 Transfers`

```dax
Transfer Count =
COUNTROWS ( 'Fact Stock Transfer' )

Transfer Qty =
SUM ( 'Fact Stock Transfer'[quantity] )

Transfer Expedite Cost (Inv) =
SUM ( 'Fact Stock Transfer'[expedite_cost] )

Avg Transfer Transit Days =
AVERAGE ( 'Fact Stock Transfer'[transit_days] )

Expedited Transfer % =
DIVIDE (
    CALCULATE (
        COUNTROWS ( 'Fact Stock Transfer' ),
        'Fact Stock Transfer'[is_expedited] = TRUE ()
    ),
    [Transfer Count]
)
```

**Data reality:** all 2,712 transfers ship from `PLANT` to a DC, and transit days are fixed per DC (`DC_EAST` 1, `DC_SOUTHEAST` 2, `DC_CENTRAL` 3, `DC_WEST` 4). `Dim Location` filters the active `to_location_key`, so transfer visuals show the destination DC only. One `Dim Location` cannot sit on both axes of a from -> to matrix, and the "from" side is always `PLANT`, so no outbound measure is needed.

### 3.6 Display Folder: `06 Movements` (for `DT_Item_Movement_History`)

```dax
Movement Quantity =
SUM ( 'Fact Inventory Movement'[quantity] )

Movement Value =
SUM ( 'Fact Inventory Movement'[movement_value] )

// Moving average cost is kept per item x location. Show it with a location legend or a single-location slicer;
// otherwise it returns the cost of whichever location posted the last transaction.
Latest Avg Cost After =
VAR _LastTxn = MAX ( 'Fact Inventory Movement'[transaction_id] )
RETURN
    CALCULATE (
        AVERAGE ( 'Fact Inventory Movement'[average_cost_after] ),
        'Fact Inventory Movement'[transaction_id] = _LastTxn
    )
```

### 3.7 Verification

a. Select `2019` and verify `[Inventory Value]` equals the **`2019-12-31`** closing balance `9,911,916.42` (NOT the sum of 365 days!).

b. Verify `[Inventory Value]` across all 5 locations equals `SELECT SUM(closing_value) FROM dw.fact_inventory_daily WHERE date_key = 20191231;`.

c. Select `2019` and put `movement_age_band` on rows with `[_Snapshot Date Key]`. Every band must show `20191231` (the old version gave `20191118` for `91-180 Days`). On that date the band values are `0-30 Days` `9,738,281.64`, `31-60 Days` `163,928.44`, `61-90 Days` `9,706.34`, `180+ Days` `0.00`; `91-180 Days` has no rows.

d. `[Items Below ROP]` on `2019-12-31` = `105` item-locations (`60` distinct items).

---

## 4. Visual-by-Visual Page Layout Specification

### 4.1 Page 1: `Inv 01 - Health Overview`

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **6 New KPI Cards** | `[Inventory Value]`, `[Inventory Qty on Hand]`, `[Inventory Turnover (Annualized)]`, `[Stockout Rate %]`, `[Items Below ROP]` (label "Item-Locations Below ROP"), `[Slow-Moving Value]` | Dynamic subtitle prints the snapshot date: `[Snapshot Date Label]` (built from `[_Snapshot Date Key]`, not `MAX('Dim Date'[full_date])`, which returns `2020-12-31`). |
| b | **Stacked Area Chart** | X-axis: `Dim Date[year_month]` (filtered `is_month_end = TRUE()` or month-end snapshots); Y-axis: `[Inventory Value]`; Legend: `Dim Item[item_type]` | Splits inventory capital by `MERCHANDISE`, `FINISHED_GOOD` and `RAW_MATERIAL`. |
| c | **Horizontal Bar Chart (`KPI-INV-03`)** | Y-axis: `Dim Item[category_name]`; X-axis: `[Inventory Turnover (Annualized)]` | Reference line showing company average turnover. `[COGS]` is sales COGS only, so categories holding only `RAW_MATERIAL` items show blank turnover. |
| d | **Location Summary Matrix** | Rows: `Dim Location[location_code]`; Values: `[Inventory Value]`, `[Stockout Rate %]`, `[Items Below ROP]`, `[Slow-Moving Share %]`, `[DIO (Days)]` | Conditional shading on Stockout Rate %: amber `> 3%`, red `> 5%`. In 2019 the DCs are `2.37%`-`2.79%` (no shading) and `PLANT` is `10.03%` (red). A flat `> 2%` rule would turn every location red. `PLANT` has no sales COGS, so its turnover and DIO are blank. |

### 4.2 Page 2: `Inv 02 - Stockouts & ROP` (`KPI-INV-04`, `KPI-INV-05`, `KPI-INV-08`)

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **Controls + 4 KPI Cards** | `P_ROP_Buffer_Pct` slider; Cards: `[Stockout Days]`, `[Stockout Rate %]`, `[Items Below ROP]` (label "Item-Locations Below ROP"), `[Simulated Items Below ROP]` (label "Simulated Item-Locations Below ROP") | Shows immediate operational impact of tightening/loosening safety stock. Expedite cost is in the combo chart (b), not a card. |
| b | **Combo Chart** | X-axis: `Dim Date[year_month]`; Column: `[Stockout Rate %]`; Line: `[Transfer Expedite Cost (Inv)]` | Tells the two-part stockout story: stockouts + rush-transfer costs incurred to prevent them! |
| c | **Heatmap Matrix** | Rows: `Dim Item[category_name]`; Columns: `Dim Location[location_code]`; Values: `[Stockout Rate %]` | Background color scale `#FFFFFF` -> `#FEF3C7` -> `#B91C1C`. |
| d | **Reorder Action Table** | `location_code`, `item_code`, `item_name`, `[Inventory Qty on Hand]`, `[Reorder Point (Snapshot)]`, `[ROP Fill Bar SVG]`, `[Avg Days Since Last Movement]` | Do not use the raw `reorder_point` column: it would sum across every day in the filter. Black tick mark at center of SVG bar indicates Reorder Point! **Right-click drill-through -> `DT_Item_Movement_History`**. |

### 4.3 Page 3: `Inv 03 - Slow-Moving & Ageing` (`KPI-INV-06`, `KPI-INV-07`)

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **Stacked Column Chart** | X-axis: `Fact Inventory Daily[movement_age_band]` (sorted by `movement_age_sort`); Y-axis: `[Inventory Value]`; Legend: `location_type` (`PLANT` vs `DC`) | Amber/Red colors on `91-180 Days` and `180+ Days`. All bands use the same snapshot day (see `_Snapshot Date Key`). |
| b | **Line Chart** | X-axis: `Dim Date[year_month]`; Y-axis: `[Slow-Moving Value]`, `[Slow-Moving Share %]` | Secondary axis for `%`; monitors dead-stock build-up across 10 years. Peak month-end: `2017-05` (`448,259.19`). `2019-12` is `0.00`. |
| c | **Donut Chart** | Legend: `Dim Item[item_type]`; Values: `[Slow-Moving Value]` | Splits slow stock by `MERCHANDISE`, `FINISHED_GOOD` and `RAW_MATERIAL`. Empty when the snapshot has no slow stock (e.g. 2019-12-31). |
| d | **Slow-Moving SKU Table** | `item_code`, `item_name`, `location_code`, `[Avg Days Since Last Movement]`, `[Inventory Qty on Hand]`, `[Inventory Value]` | Visual-level filter on the measure: `[Avg Days Since Last Movement] >= 90` (evaluated at the snapshot date). Do not filter the `days_since_last_movement` column: that keeps any row from any day in the period. Drill-through to `DT_Item_Movement_History`. |

### 4.4 Page 4: `Inv 04 - Locations & Transfers`

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **Clustered Column Chart** | X-axis: `Dim Location[location_code]`; Y-axis: `[Inventory Value]`; Legend: `Dim Item[product_department_name]` | Compares `PLANT` (Canton, OH) vs `DC_WEST`, `DC_CENTRAL`, `DC_EAST`, `DC_SOUTHEAST`. |
| b | **Transfer Summary Matrix** | Rows: `Dim Location[location_code]` (destination DC, active `to_location_key`); Values: `[Transfer Count]`, `[Transfer Qty]`, `[Avg Transfer Transit Days]`, `[Expedited Transfer %]`, `[Transfer Expedite Cost (Inv)]` | Data bars on Transfer Qty. Every row ships from `PLANT`; title it "Plant -> DC transfers by destination". |
| c | **Combo Trend** | X-axis: `Dim Date` hierarchy; Column: `[Transfer Qty]`; Line: `[Avg Transfer Transit Days]` | Drill-down enabled. Transit days are fixed per DC, so the line moves only with the DC mix. |
| d | **Expedited Share Bar** | Y-axis: `Dim Item[category_name]` (Top 10); X-axis: `[Transfer Expedite Cost (Inv)]` | Identifies categories requiring frequent rush replenishments from Canton Plant. |

### 4.5 Page 5: `Inv 05 - ABC & Turnover`

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **Pareto Combo Chart** | X-axis: `Dim Item[item_code]`; Column: `[Inventory Value]`; Line: Cumulative Value % (80% reference line) | Highlights top SKUs holding 80% of inventory capital. |
| b | **Quadrant Scatter Plot** | Details: `Dim Item[item_name]`; X-axis: `[Inventory Value]`; Y-axis: `[Inventory Turnover (Annualized)]`; Size: `[COGS]` | Four quadrants: Stars (fast + valuable), Overstocked (slow + valuable), Lean Fast, Review Candidates. |
| c | **Item Master Matrix** | `product_department_name -> category_name -> item_name`, `[Inventory Qty on Hand]`, `[Inventory Value]`, `[Inventory Turnover (Annualized)]`, `[DIO (Days)]`, `[Stockout Days]` | Hover tooltip `TT_Item_Stock`; drill-through to `DT_Item_Movement_History`. |

### 4.6 Hidden Drill-Through Page: `DT_Item_Movement_History`

Target field: **`Dim Item[item_code]`** (accessible across Inventory, Sales, Procurement, Manufacturing!):
- Header card: `item_name`, `category_name`, `item_type`, `make_buy_flag`, `unit_of_measure`
- **Location slicer:** single-select `Dim Location[location_code]` (average cost is per item x location)
- **Line Chart:** `Dim Date[full_date]` vs `[Latest Avg Cost After]`, Legend: `Dim Location[location_code]` (visualizes Moving Weighted Average Cost evolution over 2010–2019!)
- **Waterfall / Bar Chart:** `[Movement Quantity]` by `Dim Movement Type[movement_type_code]` (`OPENING_BALANCE`, `PURCHASE_RECEIPT`, `PRODUCTION_RECEIPT`, `TRANSFER_IN`, `PRODUCTION_ISSUE`, `TRANSFER_OUT`, `SALES_SHIPMENT`)
- **Transaction Ledger Table:** `transaction_id`, `Dim Date[full_date]` (movement date; active on `movement_date_key`), `location_code`, `movement_type_code`, `quantity`, `unit_cost`, `movement_value`, `average_cost_after`

---

## 5. Verification & SQL Tie-Out

| # | Check | Sample Period | SQL Query (`DF_DW`) | Expected Result |
|---|---|---|---|---|
| a | `Inventory Value` | `2019-12-31` | `SELECT SUM(closing_value) FROM dw.fact_inventory_daily WHERE date_key = 20191231;` | `0.00` diff (`9,911,916.42`; also matches total `DF_ERP.inv.inventory_transaction.value`) |
| b | `Stockout Days` | `2019` | `SELECT COUNT(*) FROM dw.fact_inventory_daily f JOIN dw.dim_date d ON d.date_key=f.date_key WHERE d.year=2019 AND f.is_stockout=1;` | Exact match (`4,771`) |
| c | `Slow-Moving Value` | `2017-05` (snapshot `2017-05-31`) | `SELECT SUM(closing_value) FROM dw.fact_inventory_daily WHERE date_key=20170531 AND days_since_last_movement>=90;` | `0.00` diff (`448,259.19`, 23 item-locations; the highest month-end). Do not use `2019-12-31`: its value is `0.00`. |
| d | `Transfer Expedite Cost` | `2010-2019` | `SELECT SUM(expedite_cost) FROM dw.fact_stock_transfer;` | `0.00` diff (`748,352.85`) |
| e | `Items Below ROP` | `2019-12-31` | `SELECT COUNT(*), COUNT(DISTINCT item_key) FROM dw.fact_inventory_daily WHERE date_key=20191231 AND is_below_reorder_point=1;` | `105` item-locations, `60` distinct items |
| f | `Stockout Rate %` by location | `2019` | `SELECT location_key, 100.0*SUM(CAST(is_stockout AS int))/COUNT(*) FROM dw.fact_inventory_daily WHERE date_key BETWEEN 20190101 AND 20191231 GROUP BY location_key;` | DCs `2.37%`-`2.79%`, `PLANT` `10.03%`; company `3.25%` |
