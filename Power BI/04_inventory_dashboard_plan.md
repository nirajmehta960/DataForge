# Inventory Analytics Dashboard Plan

**Purpose:**

a. Provide a **5-page** (+ 1 hidden cross-domain drill-through page + 1 custom tooltip page) inventory dashboard covering closing stock value and quantity on hand, inventory turnover, stockout days and rates, reorder point action lists, slow-moving / ageing stock (`>= 90 days`), warehouse & location comparisons, and plant-to-DC stock transfers.

b. Implement all 8 inventory KPIs (`KPI-INV-01` through `KPI-INV-08`) from [kpi_dictionary.csv](../docs/requirements/kpi_dictionary.csv) plus plant-to-DC transfer expedite cost (`KPI-FIN-07` transfer share).

c. Demonstrate **semi-additive closing-balance DAX** (preventing accidental sums across dates), **What-If safety buffer simulation**, **inline SVG days-of-cover / ROP bars**, and a **cross-domain Item Movement & Moving Weighted Average Cost drill-through page**.

Part of the [Power BI Master Plan](README.md). Sections labelled **Task** require action. Every other section is reference.

| Metadata | Value |
|---|---|
| Owner Role | Procurement lead (supply chain lead reviews) |
| Pages | 5 visible + 1 hidden drill-through (`DT_Item_Movement_History`) + 1 tooltip (`TT_Item_Stock`) |
| Measure Table | `_Measures_Inventory` |
| Fact Tables Used | `Fact Inventory Daily` (~1.47M rows), `Fact Inventory Movement` (670K rows), `Fact Stock Transfer` |

---

## 1. Page Architecture

| # | Page Name | Tab Visibility | Primary Business Question | Key Visuals |
|---|---|---|---|---|
| 1 | `Inv 01 - Health Overview` | Visible | What is our stock worth today, how fast is it turning, and how healthy are stock levels across locations? | 6 KPI cards (`Inventory Value`, `Qty on Hand`, `Annualized Turnover`, `Stockout Rate %`, `Items Below ROP`, `Slow-Moving Value`), Monthly Closing Value Area Chart (grouped by `location_type` / `item_type`), Turnover by Category Horizontal Bar, Location Stock Matrix (with inline SVG utilization/status bar) |
| 2 | `Inv 02 - Stockouts & ROP` | Visible | Where are we running out of stock or falling below reorder point, and what needs reordering? | Stockout KPI strip (`Stockout Days`, `Stockout Rate %`, `Items Below ROP`, `Expedite Cost`), **Monthly Stockout Rate vs Transfer Expedite Cost Combo Chart**, Stockout Heatmap (`Category x Location`), **Reorder Action Workbench Table** (Qty On Hand vs Reorder Point + What-If buffer slider!) |
| 3 | `Inv 03 - Slow-Moving & Ageing` | Visible | Which stock has sat untouched for 90+ days and how much capital is tied up? | **Ageing Stock Band Stacked Column** (`0-30`, `31-60`, `61-90`, `90-180`, `180+ Days`), Slow-Moving Value Trend (`>= 90 days`), Share of Total Inventory Value Donut, Slow-Moving SKU Action Table (with Days Since Last Movement & Value tied up) |
| 4 | `Inv 04 - Locations & Transfers` | Visible | How is inventory distributed between the Canton Plant and the 4 DCs, and how smoothly do transfers move? | Plant vs 4 DCs Stock Value & Item Mix Stacked Bar, **Plant-to-DC Transfer Flow Matrix** (`From Location` -> `To Location` using `USERELATIONSHIP`), Transit Days by Destination DC Box/Column Chart, Transfer Expedite Cost & Count Trend |
| 5 | `Inv 05 - ABC & Turnover` | Visible | Which SKUs drive turnover and working capital efficiency (ABC vs Fast/Slow)? | **Dynamic ABC Value Classification Pareto Chart**, Turnover vs Closing Value Quadrant Scatter (`item_name`), Fast/Slow/Non-Moving Matrix, Item Drill-Through Launcher (right-click any item -> `DT_Item_Movement_History`) |
| 6 | `DT_Item_Movement_History` | Hidden (`Drill-through`) | What movements happened for this item, and how did its Moving Weighted Average Cost evolve? | Drill-through on `Dim Item[item_code]` (accessible from Inventory, Sales, Procurement, and Manufacturing!); displays **Moving Weighted Avg Cost Line Chart**, IN vs OUT Movement Waterfall (`OPENING_BALANCE`, `PURCHASE_RECEIPT`, `PRODUCTION_RECEIPT`, `TRANSFER_IN`, `PRODUCTION_ISSUE`, `TRANSFER_OUT`, `SALES_SHIPMENT`), Stock Balance Curve, Detailed Transaction Table |
| 7 | `TT_Item_Stock` | Hidden (`Tooltip`) | Quick item balance snapshot on hover | Compact `320 x 240` tooltip showing Closing Qty, Closing Value, Reorder Point, Days Since Last Movement, and Stockout Days (last 90d) |

---

## 2. Task — Create Calculated Columns and What-If Buffer Parameter

**Purpose:** Classify `days_since_last_movement` into ageing bands and add a What-If reorder point multiplier for planning analysis.

| Field | Value |
|---|---|
| Owner | Procurement lead |
| Files | `bi/powerbi/DataForge.SemanticModel/tables/` |
| Consumes | a. `Fact Inventory Daily` from [README.md](README.md) task 4.2 |
| Produces | a. `Movement Age Band` calculated column on `Fact Inventory Daily` (or power query / SQL view column for lower VertiPaq cost — see note below)<br>b. `P_ROP_Buffer_Pct` What-If parameter |

### 2.1 Performance Note for `Fact Inventory Daily` (~1.47M Rows)

Adding string calculated columns inside a 1.47M-row fact table uses extra memory. **Best practice:** add `movement_age_band` inside `rpt.vw_fact_inventory_daily` (or Power Query) as a low-cardinality column (`5` distinct strings), **or** keep the DAX column compact as shown below:

```dax
// Movement Age Band (Low cardinality: 5 values)
Movement Age Band =
VAR _Days = 'Fact Inventory Daily'[days_since_last_movement]
RETURN
    SWITCH (
        TRUE (),
        _Days <= 30,  "0-30 Days",
        _Days <= 60,  "31-60 Days",
        _Days <= 90,  "61-90 Days",
        _Days <= 180, "91-180 Days",
        "180+ Days"
    )

Movement Age Sort =
SWITCH (
    'Fact Inventory Daily'[Movement Age Band],
    "0-30 Days",   1,
    "31-60 Days",  2,
    "61-90 Days",  3,
    "91-180 Days", 4,
    5
)
```

Sort `Movement Age Band` by `Movement Age Sort`.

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

b. Confirm `Movement Age Band` sorts chronologically `0-30 Days` -> `180+ Days`.

---

## 3. Task — Create Inventory DAX Measures (`_Measures_Inventory`)

**Purpose:** Implement `KPI-INV-01` through `KPI-INV-08`, semi-additive closing balances, annualized turnover, transfer flows using `USERELATIONSHIP`, and moving weighted average cost tracking.

| Field | Value |
|---|---|
| Owner | Procurement lead (supply chain lead reviews) |
| Files | `bi/powerbi/DataForge.SemanticModel/tables/_Measures_Inventory.tmdl` |
| Consumes | a. `Fact Inventory Daily`, `Fact Inventory Movement`, `Fact Stock Transfer`, `Dim Location` |
| Produces | a. Governed DAX measures organized in 6 display folders |

### 3.1 Display Folder: `01 Stock Balance` (Semi-Additive Rules!)

**Critical rule:** Never write `SUM('Fact Inventory Daily'[closing_value])` without fixing the date to **one snapshot day**. Otherwise selecting a full year multiplies inventory by `365x`.

```dax
// Helper: Latest snapshot date present in current filter context
_Snapshot Date Key =
VAR _MaxSelected = MAX ( 'Dim Date'[date_key] )
VAR _LatestFact =
    CALCULATE (
        MAX ( 'Fact Inventory Daily'[date_key] ),
        'Fact Inventory Daily'[date_key] <= _MaxSelected
    )
RETURN
    _LatestFact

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

// Month-end average inventory value (used for Turnover denominator)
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

// KPI-INV-08: Items Below Reorder Point (evaluated on latest snapshot date!)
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

// What-If Scenario: Items Below Buffered Reorder Point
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
VAR _SnapKey = [_Snapshot Date Key]
VAR _Qty = [Inventory Qty on Hand]
VAR _ROP =
    CALCULATE (
        SUM ( 'Fact Inventory Daily'[reorder_point] ),
        'Dim Date'[date_key] = _SnapKey
    )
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

// Outbound transfers FROM selected location (uses inactive role-playing relationship!)
Outbound Transfer Qty =
CALCULATE (
    SUM ( 'Fact Stock Transfer'[quantity] ),
    USERELATIONSHIP ( 'Dim Location'[location_key], 'Fact Stock Transfer'[from_location_key] )
)
```

### 3.6 Display Folder: `06 Movements` (for `DT_Item_Movement_History`)

```dax
Movement Quantity =
SUM ( 'Fact Inventory Movement'[quantity] )

Movement Value =
SUM ( 'Fact Inventory Movement'[movement_value] )

Latest Avg Cost After =
VAR _LastTxn = MAX ( 'Fact Inventory Movement'[transaction_id] )
RETURN
    CALCULATE (
        AVERAGE ( 'Fact Inventory Movement'[average_cost_after] ),
        'Fact Inventory Movement'[transaction_id] = _LastTxn
    )
```

### 3.7 Verification

a. Select `2019` and verify `[Inventory Value]` equals the **`2019-12-31`** closing balance (NOT the sum of 365 days!).

b. Verify `[Inventory Value]` across all 5 locations equals `SELECT SUM(closing_value) FROM dw.fact_inventory_daily WHERE date_key = 20191231;`.

---

## 4. Visual-by-Visual Page Layout Specification

### 4.1 Page 1: `Inv 01 - Health Overview`

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **6 New KPI Cards** | `[Inventory Value]`, `[Inventory Qty on Hand]`, `[Inventory Turnover (Annualized)]`, `[Stockout Rate %]`, `[Items Below ROP]`, `[Slow-Moving Value]` | Dynamic subtitle prints exact snapshot date: `"As of " & FORMAT(MAX('Dim Date'[full_date]), "YYYY-MM-DD")`. |
| b | **Stacked Area Chart** | X-axis: `Dim Date[year_month]` (filtered `is_month_end = TRUE()` or month-end snapshots); Y-axis: `[Inventory Value]`; Legend: `Dim Item[item_type]` | Clearly distinguishes Raw Materials vs Finished Goods inventory capital! |
| c | **Horizontal Bar Chart (`KPI-INV-03`)** | Y-axis: `Dim Item[category_name]`; X-axis: `[Inventory Turnover (Annualized)]` | Reference line showing company average turnover. |
| d | **Location Summary Matrix** | Rows: `Dim Location[location_code]`; Values: `[Inventory Value]`, `[Stockout Rate %]`, `[Items Below ROP]`, `[Slow-Moving Share %]`, `[DIO (Days)]` | Conditional red shading on Stockout Rate % > 2%. |

### 4.2 Page 2: `Inv 02 - Stockouts & ROP` (`KPI-INV-04`, `KPI-INV-05`, `KPI-INV-08`)

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **Controls + 4 KPI Cards** | `P_ROP_Buffer_Pct` slider; Cards: `[Stockout Days]`, `[Stockout Rate %]`, `[Items Below ROP]`, `[Simulated Items Below ROP]` | Shows immediate operational impact of tightening/loosening safety stock. |
| b | **Combo Chart** | X-axis: `Dim Date[year_month]`; Column: `[Stockout Rate %]`; Line: `[Transfer Expedite Cost (Inv)]` | Tells the two-part stockout story: stockouts + rush-transfer costs incurred to prevent them! |
| c | **Heatmap Matrix** | Rows: `Dim Item[category_name]`; Columns: `Dim Location[location_code]`; Values: `[Stockout Rate %]` | Background color scale `#FFFFFF` -> `#FEF3C7` -> `#B91C1C`. |
| d | **Reorder Action Table** | `location_code`, `item_code`, `item_name`, `[Inventory Qty on Hand]`, `reorder_point`, `[ROP Fill Bar SVG]`, `[Days Since Last Movement]` | Black tick mark at center of SVG bar indicates Reorder Point! **Right-click drill-through -> `DT_Item_Movement_History`**. |

### 4.3 Page 3: `Inv 03 - Slow-Moving & Ageing` (`KPI-INV-06`, `KPI-INV-07`)

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **Stacked Column Chart** | X-axis: `Fact Inventory Daily[Movement Age Band]` (sorted `1..5`); Y-axis: `[Inventory Value]`; Legend: `location_type` (`PLANT` vs `DC`) | Amber/Red colors on `91-180 Days` and `180+ Days`. |
| b | **Line Chart** | X-axis: `Dim Date[year_month]`; Y-axis: `[Slow-Moving Value]`, `[Slow-Moving Share %]` | Secondary axis for `%`; monitors dead-stock build-up across 10 years. |
| c | **Donut Chart** | Legend: `Dim Item[item_type]`; Values: `[Slow-Moving Value]` | Isolates slow raw materials vs slow finished goods. |
| d | **Slow-Moving SKU Table** | `item_code`, `item_name`, `location_code`, `[Avg Days Since Last Movement]`, `[Inventory Qty on Hand]`, `[Inventory Value]` | Filter = `days_since_last_movement >= 90`; drill-through to `DT_Item_Movement_History`. |

### 4.4 Page 4: `Inv 04 - Locations & Transfers`

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **Clustered Column Chart** | X-axis: `Dim Location[location_code]`; Y-axis: `[Inventory Value]`; Legend: `Dim Item[product_department_name]` | Compares `PLANT` (Canton, OH) vs `DC_WEST`, `DC_CENTRAL`, `DC_EAST`, `DC_SOUTHEAST`. |
| b | **Transfer Summary Matrix** | Rows: `Dim Location[location_code]` (Destination DC); Values: `[Transfer Count]`, `[Transfer Qty]`, `[Avg Transfer Transit Days]`, `[Expedited Transfer %]`, `[Transfer Expedite Cost (Inv)]` | Data bars on Transfer Qty. |
| c | **Combo Trend** | X-axis: `Dim Date` hierarchy; Column: `[Transfer Qty]`; Line: `[Avg Transfer Transit Days]` | Drill-down enabled. |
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
- **Line Chart:** `Dim Date[full_date]` vs `[Latest Avg Cost After]` (visualizes Moving Weighted Average Cost evolution over 2010–2019!)
- **Waterfall / Bar Chart:** `[Movement Quantity]` by `Dim Movement Type[movement_type_code]` (`OPENING_BALANCE`, `PURCHASE_RECEIPT`, `PRODUCTION_RECEIPT`, `TRANSFER_IN`, `PRODUCTION_ISSUE`, `TRANSFER_OUT`, `SALES_SHIPMENT`)
- **Transaction Ledger Table:** `transaction_id`, `movement_date`, `location_code`, `movement_type_code`, `quantity`, `unit_cost`, `movement_value`, `average_cost_after`

---

## 5. Verification & SQL Tie-Out

| # | Check | Sample Period | SQL Query (`DF_DW`) | Expected Result |
|---|---|---|---|---|
| a | `Inventory Value` | `2019-12-31` | `SELECT SUM(closing_value) FROM dw.fact_inventory_daily WHERE date_key = 20191231;` | `0.00` diff (also matches total `DF_ERP.inv.inventory_transaction.value`) |
| b | `Stockout Days` | `2019` | `SELECT COUNT(*) FROM dw.fact_inventory_daily f JOIN dw.dim_date d ON d.date_key=f.date_key WHERE d.year=2019 AND f.is_stockout=1;` | Exact match |
| c | `Slow-Moving Value` | `2019-12-31` | `SELECT SUM(closing_value) FROM dw.fact_inventory_daily WHERE date_key=20191231 AND days_since_last_movement>=90;` | `0.00` diff |
| d | `Transfer Expedite Cost` | `2010-2019` | `SELECT SUM(expedite_cost) FROM dw.fact_stock_transfer;` | `0.00` diff |
