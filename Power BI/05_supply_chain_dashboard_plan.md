# Supply Chain & Order Fulfillment Dashboard Plan

**Purpose:**

a. Provide a **6-page** (+ 1 hidden drill-through page + 1 custom tooltip page) supply chain, logistics, and demand dashboard covering Order Fulfillment Rate, Customer On-Time Delivery (OTIF / OTD), Delivery Days Variance, Ship-Mode performance, US Regional & State mapping, Freight economics, and Product Demand & Seasonality.

b. Implement `KPI-SCO-01` through `KPI-SCO-05` plus outbound Freight Cost (`KPI-FIN-06`) from [kpi_dictionary.csv](../docs/requirements/kpi_dictionary.csv), and demonstrate rich regional and demand analytics.

c. Demonstrate **US Filled Map / Shape Map**, **Key Influencers AI visual**, **Field Parameters**, **dynamic cancellation/fraud funnel**, **120-month seasonality heatmap**, and **Order Fulfillment drill-through**.

Part of the [Power BI Master Plan](README.md). Sections labelled **Task** require action. Every other section is reference.

| Metadata | Value |
|---|---|
| Owner Role | Supply chain lead |
| Pages | 6 visible + 1 hidden drill-through (`DT_Order_Detail`) + 1 tooltip (`TT_Region_OTIF`) |
| Measure Table | `_Measures_SupplyChain` |
| Fact Tables Used | `Fact Sales Order Line` (734K rows), `Fact Shipment` (225K rows) |

---

## 1. Page Architecture

| # | Page Name | Tab Visibility | Primary Business Question | Key Visuals |
|---|---|---|---|---|
| 1 | `SC 01 - Overview` | Visible | Are customer orders being fulfilled completely, delivered on time, and shipped cost-effectively? | 6 KPI cards (`Total Orders`, `Order Fulfillment %`, `Customer OTD %`, `Avg Delivery Days`, `Delivery Variance`, `Total Freight Cost`), Monthly OTD % & Volume Combo Chart, Delivery Status Donut (`ON_TIME`, `ADVANCE`, `LATE`), Ship-from DC Scorecard Matrix |
| 2 | `SC 02 - Fulfillment Funnel` | Visible | How many orders are placed vs shipped vs canceled vs flagged as suspected fraud? | **Order Status Funnel Chart** (`Total -> Completed/Shipped vs Canceled vs Suspected Fraud`), Cancellation & Fraud Rate Trend, Lost Revenue Estimate Card (non-recognised orders), Root Breakdown Bar (`Segment` / `Payment Type` via Field Parameter) |
| 3 | `SC 03 - Delivery & Ship Mode` | Visible | How do ship modes compare against promised delivery windows, and what drives late shipments? | **Actual vs Scheduled Ship Days Clustered Bar** (`by ship_mode`), Delivery Days Variance Histogram (`ship_days_variance` bins!), Monthly Late Share % Trend, **Key Influencers AI Visual** (drivers of `is_late`) |
| 4 | `SC 04 - Regional Map` | Visible | Which US states and regions have the strongest demand, fastest delivery, or longest distances? | **US State Filled Map / Azure Map** (colored by `Customer OTD %`, `Revenue`, or `Avg Freight/Shipment` via Field Parameter), Region Summary Bar (`Region -> State` drill-down), **Distance vs Delivery Days Scatter Plot** (`Dim Geography[distance_miles]`), Serving DC Coverage Matrix |
| 5 | `SC 05 - Freight Economics` | Visible | What does outbound delivery cost per shipment and per unit across modes and routes? | 4 KPI cards (`Freight Cost`, `Freight per Shipment`, `Freight per Unit`, `Freight % of Revenue`), Freight Cost per Shipment by `ship_mode` & `region` Matrix, Monthly Freight Cost & Unit Rate Combo Chart, Top 10 Costliest States Bar |
| 6 | `SC 06 - Demand & Seasonality` | Visible | How does product demand move seasonally across months, years, and customer segments? | **12-Month x 10-Year Seasonality Heatmap Matrix**, Units & Orders Trend by `Dim Customer[segment]` Stacked Area, Product Department Demand Share Treemap, Top/Bottom 10 SKUs Growth Table (with YoY % & right-click drill-through to Inventory's `DT_Item_Movement_History`) |
| 7 | `DT_Order_Detail` | Hidden (`Drill-through`) | Complete order-level lifecycle: lines, items, ship mode, promised vs actual days, freight | Drill-through on `order_number`; shows Order header KPIs, Delivery Status badge, Shipping details, and Order Line items table |
| 8 | `TT_Region_OTIF` | Hidden (`Tooltip`) | Hover summary over any US state or region on the map | Compact `320 x 240` tooltip with Orders, Revenue, Fulfillment %, OTD %, Avg Ship Days, and Freight/Shipment |

---

## 2. Task — Create Calculated Columns, Geography Sorting, and Field Parameters

**Purpose:** Set up delivery variance histogram bins, geographic data categories for mapping, and interactive metric/dimension selectors.

| Field | Value |
|---|---|
| Owner | Supply chain lead |
| Files | `bi/powerbi/DataForge.SemanticModel/tables/` |
| Consumes | a. `Dim Geography`, `Fact Shipment` from [README.md](README.md) task 4.2 |
| Produces | a. Map-ready data categories on `Dim Geography`<br>b. `Variance Band` calculated column on `Fact Shipment`<br>c. `FP_SC_Map_Metric` Field Parameter |

### 2.1 Set Data Categories on `Dim Geography`

In **Table View / Column tools**, set:
- `Dim Geography[state_name]` -> **State or Province**
- `Dim Geography[state_code]` -> **State or Province**
- `Dim Geography[region]` -> **Region**
- (Optional: if using postal code pins on `Dim Customer`, set `postal_code` -> **Postal Code**, prefixed with `US` via helper column so Power BI never maps US ZIP codes internationally.)

### 2.2 Create `Variance Band` on `Fact Shipment` (Histogram Distribution)

```dax
// Groups ship_days_variance (actual - scheduled) into clean distribution bins
Variance Band =
VAR _V = 'Fact Shipment'[ship_days_variance]
RETURN
    SWITCH (
        TRUE (),
        _V <= -2, "2+ Days Early",
        _V = -1,  "1 Day Early",
        _V = 0,   "Exact On Time",
        _V = 1,   "1 Day Late",
        _V = 2,   "2 Days Late",
        "3+ Days Late"
    )

Variance Band Sort =
SWITCH (
    'Fact Shipment'[Variance Band],
    "2+ Days Early", 1,
    "1 Day Early",   2,
    "Exact On Time", 3,
    "1 Day Late",    4,
    "2 Days Late",   5,
    6
)
```

Sort `Variance Band` by `Variance Band Sort`.

### 2.3 Create Field Parameter: `FP_SC_Map_Metric`

Include:
- `"Customer OTD %"` -> `[Customer OTD %]`
- `"Revenue"` -> `[Revenue]`
- `"Shipments"` -> `[Shipment Count]`
- `"Freight per Shipment"` -> `[Freight per Shipment]`
- `"Avg Delivery Days"` -> `[Avg Actual Ship Days]`

### 2.4 Verification

a. Check the US Filled Map plots all **51 geographies** (50 states + DC) inside the United States with zero misplaced pins in Europe/Asia.

b. Confirm `Variance Band` orders left-to-right from `2+ Days Early` to `3+ Days Late`.

---

## 3. Task — Create Supply Chain DAX Measures (`_Measures_SupplyChain`)

**Purpose:** Implement `KPI-SCO-01` through `KPI-SCO-05`, cancellation/fraud metrics, freight efficiency ratios, and demand seasonality indices.

| Field | Value |
|---|---|
| Owner | Supply chain lead |
| Files | `bi/powerbi/DataForge.SemanticModel/tables/_Measures_SupplyChain.tmdl` |
| Consumes | a. `Fact Sales Order Line`, `Fact Shipment` |
| Produces | a. Governed DAX measures organized in 4 display folders |

### 3.1 Display Folder: `01 Fulfillment`

```dax
Total Orders Placed =
DISTINCTCOUNT ( 'Fact Sales Order Line'[order_number] )

Fulfilled Orders =
CALCULATE (
    DISTINCTCOUNT ( 'Fact Shipment'[order_number] ),
    'Fact Shipment'[is_fulfilled] = TRUE ()
)

// KPI-SCO-01: Order Fulfillment Rate %
Order Fulfillment Rate % =
DIVIDE ( [Fulfilled Orders], [Total Orders Placed] )

Canceled Orders =
CALCULATE (
    DISTINCTCOUNT ( 'Fact Sales Order Line'[order_number] ),
    'Fact Sales Order Line'[is_canceled] = TRUE ()
)

Suspected Fraud Orders =
CALCULATE (
    DISTINCTCOUNT ( 'Fact Sales Order Line'[order_number] ),
    'Fact Sales Order Line'[is_suspected_fraud] = TRUE ()
)

Cancellation Rate % =
DIVIDE ( [Canceled Orders], [Total Orders Placed] )

Suspected Fraud Rate % =
DIVIDE ( [Suspected Fraud Orders], [Total Orders Placed] )

// Revenue value never recognised due to cancellation or suspected fraud
Non-Recognised Order Value =
CALCULATE (
    SUM ( 'Fact Sales Order Line'[net_amount] ),
    'Fact Sales Order Line'[is_revenue_recognised] = FALSE ()
)
```

### 3.2 Display Folder: `02 Delivery & OTIF`

```dax
Shipment Count =
COUNTROWS ( 'Fact Shipment' )

On-Time or Advance Shipments =
CALCULATE (
    COUNTROWS ( 'Fact Shipment' ),
    'Fact Shipment'[delivery_status] IN { "ON_TIME", "ADVANCE" }
)

// KPI-SCO-02: Customer On-Time Delivery %
Customer OTD % =
DIVIDE ( [On-Time or Advance Shipments], [Shipment Count] )

Late Delivery Share % =
DIVIDE (
    CALCULATE (
        COUNTROWS ( 'Fact Shipment' ),
        'Fact Shipment'[is_late] = TRUE ()
    ),
    [Shipment Count]
)

// KPI-SCO-03: Actual vs Scheduled Delivery Days
Avg Actual Ship Days =
AVERAGE ( 'Fact Shipment'[actual_ship_days] )

Avg Scheduled Ship Days =
AVERAGE ( 'Fact Shipment'[scheduled_ship_days] )

// KPI-SCO-04: Positive = late
Avg Ship Days Variance =
AVERAGE ( 'Fact Shipment'[ship_days_variance] )
```

### 3.3 Display Folder: `03 Freight` (`KPI-SCO-05` & `KPI-FIN-06`)

```dax
Total Freight Cost =
SUM ( 'Fact Shipment'[freight_cost] )

Total Shipped Units =
SUM ( 'Fact Shipment'[shipped_quantity] )

Freight per Shipment =
DIVIDE ( [Total Freight Cost], [Shipment Count] )

Freight per Unit =
DIVIDE ( [Total Freight Cost], [Total Shipped Units] )

Freight % of Revenue SC =
DIVIDE ( [Total Freight Cost], [Revenue] )
```

### 3.4 Display Folder: `04 Demand & Mix`

```dax
Units Ordered =
SUM ( 'Fact Sales Order Line'[quantity] )

Avg Order Value (AOV) =
DIVIDE ( [Revenue], [Fulfilled Orders] )

Avg Units per Order =
DIVIDE ( [Total Shipped Units], [Fulfilled Orders] )

// Order-date demand view (activates inactive order_date_key relationship!)
Orders by Order Date =
CALCULATE (
    DISTINCTCOUNT ( 'Fact Sales Order Line'[order_number] ),
    USERELATIONSHIP ( 'Dim Date'[date_key], 'Fact Sales Order Line'[order_date_key] )
)

// Seasonality Index (Month demand relative to overall monthly average = 100)
Demand Seasonality Index =
VAR _MonthAvg =
    CALCULATE (
        AVERAGEX ( VALUES ( 'Dim Date'[year_month] ), [Units Ordered] ),
        ALL ( 'Dim Date'[month_name], 'Dim Date'[month] )
    )
RETURN
    DIVIDE ( [Units Ordered], _MonthAvg ) * 100
```

### 3.5 Verification

a. Check `[Late Delivery Share %]` across 2010–2019 matches **`~10.9%`** (verified during dataset validation).

b. Check `[Customer OTD %]` + `[Late Delivery Share %]` equals exactly **`100.0%`**.

---

## 4. Visual-by-Visual Page Layout Specification

### 4.1 Page 1: `SC 01 - Overview`

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **6 New KPI Cards** | `[Total Orders Placed]`, `[Order Fulfillment Rate %]`, `[Customer OTD %]`, `[Avg Actual Ship Days]`, `[Avg Ship Days Variance]`, `[Total Freight Cost]` | YoY % reference labels; invert color on Variance and Freight. |
| b | **Combo Chart** | X-axis: `Dim Date` hierarchy; Column: `[Shipment Count]`; Line: `[Customer OTD %]` | Drill-down enabled (`Year -> Quarter -> Month`). |
| c | **Donut Chart** | Legend: `Fact Shipment[delivery_status]` (`ADVANCE`, `ON_TIME`, `LATE`); Values: `[Shipment Count]` | Colors: `#008080`, `#2E7D32`, `#B91C1C`. |
| d | **DC Scorecard Matrix** | Rows: `Dim Location[location_code]` (`DC_WEST`, `DC_CENTRAL`, `DC_EAST`, `DC_SOUTHEAST`); Values: `[Shipment Count]`, `[Customer OTD %]`, `[Avg Actual Ship Days]`, `[Freight per Shipment]` | Conditional color dot icons on OTD %. |

### 4.2 Page 2: `SC 02 - Fulfillment Funnel` (`KPI-SCO-01`)

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **Funnel Chart** | Category: `Dim Order Profile[order_status]`; Values: `[Total Orders Placed]` | Displays share of orders reaching shipped/complete vs canceled vs suspected fraud. |
| b | **4 KPI Cards** | `[Order Fulfillment Rate %]`, `[Cancellation Rate %]`, `[Suspected Fraud Rate %]`, `[Non-Recognised Order Value]` | Highlights revenue leakage from unfulfilled orders. |
| c | **Line Chart** | X-axis: `Dim Date[year_month]`; Y-axis: `[Cancellation Rate %]`, `[Suspected Fraud Rate %]` | Tracks stability over 2010–2019. |
| d | **Clustered Bar** | Y-axis: `Dim Customer[segment]` / `Dim Order Profile[payment_type]`; X-axis: `[Cancellation Rate %]`, `[Suspected Fraud Rate %]` | Cross-filters funnel and card strip. |

### 4.3 Page 3: `SC 03 - Delivery & Ship Mode` (`KPI-SCO-02`, `KPI-SCO-03`, `KPI-SCO-04`)

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **Clustered Bar Chart** | Y-axis: `Dim Ship Mode[ship_mode]`; X-axis: `[Avg Scheduled Ship Days]` (`#6C7A89`), `[Avg Actual Ship Days]` (`#1B365D`) | Immediate visual check of promise vs reality per ship mode! |
| b | **Distribution Histogram (Column Chart)** | X-axis: `Fact Shipment[Variance Band]` (sorted `1..6`); Y-axis: `[Shipment Count]` | Diverging palette: Teal/Green (early/on-time) -> Amber (`1 Day Late`) -> Red (`3+ Days Late`). |
| c | **Line Chart** | X-axis: `Dim Date[year_month]`; Y-axis: `[Late Delivery Share %]`; Legend: `Dim Ship Mode[ship_mode]` | Reveals whether specific ship modes spike seasonally. |
| d | **Key Influencers (AI Visual)** | Analyze: `Fact Shipment[is_late]` (Explained by: `ship_mode`, `region`, `ship_from_dc`, `segment`) | Automatic statistical segmentation of late deliveries. |

### 4.4 Page 4: `SC 04 - Regional Map`

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **Metric Field Parameter Slicer** | `FP_SC_Map_Metric` (horizontal button chips) | Switches map coloring, bar chart metric, and dynamic map title live. |
| b | **US Filled Map (or Shape Map)** | Location: `Dim Geography[state_name]`; Saturation / Color: `FP_SC_Map_Metric`; Tooltip: **`TT_Region_OTIF`** | Zoom to Continental US (`AK` and `HI` toggle note). |
| c | **Scatter Chart (Distance Impact)** | Details: `Dim Geography[state_name]`; X-axis: `Dim Geography[distance_miles]`; Y-axis: `[Freight per Shipment]`; Size: `[Shipment Count]`; Legend: `serving_dc_code` | Visually confirms freight rate-card relationship with distance from serving DC! |
| d | **Drill-Down Region Table** | Rows: `Dim Geography[region] -> state_name`; Values: `[Shipment Count]`, `[Customer OTD %]`, `[Avg Actual Ship Days]`, `[Freight per Shipment]` | Conditional color scale on OTD % and Freight. |

### 4.5 Page 5: `SC 05 - Freight Economics` (`KPI-SCO-05`, `KPI-FIN-06`)

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **4 KPI Cards** | `[Total Freight Cost]`, `[Freight per Shipment]`, `[Freight per Unit]`, `[Freight % of Revenue SC]` | Displays unit-economics efficiency. |
| b | **Combo Chart** | X-axis: `Dim Date` hierarchy; Column: `[Total Freight Cost]`; Line: `[Freight per Unit]` | Checks whether rising total freight is volume-driven or unit-rate drift. |
| c | **Clustered Column Matrix** | Rows: `Dim Geography[region]`; Columns: `Dim Ship Mode[ship_mode]`; Values: `[Freight per Shipment]` | Color heatmap highlighting expensive long-haul rush lanes. |
| d | **Top 10 States Bar** | Y-axis: `Dim Geography[state_name]`; X-axis: `[Total Freight Cost]` | Clicking a state filters cost-per-unit trend. |

### 4.6 Page 6: `SC 06 - Demand & Seasonality`

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **Seasonality Heatmap Matrix** | Rows: `Dim Date[year]`; Columns: `Dim Date[month_name]` (sorted `1..12`); Values: `[Units Ordered]` | Color scale white -> teal -> deep navy instantly highlights peak retail months (Q4 / sporting seasons)! |
| b | **Stacked Area Chart** | X-axis: `Dim Date[year_month]`; Y-axis: `[Units Ordered]`; Legend: `Dim Customer[segment]` | Visualizes `CONSUMER`, `BUSINESS`, and `INSTITUTION` demand shares over 10 years. |
| c | **Treemap** | Group: `Dim Item[product_department_name]`; Details: `category_name`; Values: `[Units Ordered]` | Click category to inspect seasonal rhythm inside the heatmap. |
| d | **SKU Velocity Table** | `item_code`, `item_name`, `category_name`, `[Units Ordered]`, `[Revenue]`, `YoY %` (via `CG Time Intelligence`), `[Avg Order Value (AOV)]` | Right-click drill-through to Inventory's **`DT_Item_Movement_History`**! |

### 4.7 Hidden Drill-Through Page: `DT_Order_Detail`

Target field: **`Fact Sales Order Line[order_number]`**:
- Header card: Order Date, Ship Date, Customer Segment, State / Region, Ship-From DC, Ship Mode, Order Status, Payment Type
- Delivery KPIs: Scheduled Days, Actual Days, Variance, Freight Cost
- Order Lines Table: `item_code`, `item_name`, `quantity`, `unit_price`, `discount_amount`, `net_amount`, `cogs_amount`, `gross_profit`

---

## 5. Verification & SQL Tie-Out

| # | Check | Sample Period | SQL Query (`DF_DW`) | Expected Result |
|---|---|---|---|---|
| a | `Total Orders Placed` | `2019` | `SELECT COUNT(DISTINCT order_number) FROM dw.fact_sales_order_line f JOIN dw.dim_date d ON d.date_key=f.ship_date_key WHERE d.year=2019;` | Exact match |
| b | `Customer OTD %` | `2010-2019` | `SELECT 100.0 * SUM(CASE WHEN delivery_status IN ('ON_TIME','ADVANCE') THEN 1 ELSE 0 END) / COUNT(*) FROM dw.fact_shipment;` | Exact match (`~89.1%`) |
| c | `Total Freight Cost` | `2014-06`, `2017-11`, `2019-12` | `SELECT SUM(freight_cost) FROM dw.fact_shipment f JOIN dw.dim_date d ON d.date_key=f.ship_date_key WHERE d.year_month IN ('2014-06','2017-11','2019-12');` | `0.00` diff |
| d | `Distance vs Freight` | All states | Visually verify positive slope on Page 4 Scatter Plot | Clean correlation by ship mode |
