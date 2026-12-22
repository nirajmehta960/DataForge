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
| Fact Tables Used | `Fact Sales Order Line` (733,982 rows; 248,812 orders), `Fact Shipment` (219,550 rows; one shipment per shipped order) |

---

## 1. Page Architecture

| # | Page Name | Tab Visibility | Primary Business Question | Key Visuals |
|---|---|---|---|---|
| 1 | `SC 01 - Overview` | Visible | Are customer orders being fulfilled completely, delivered on time, and shipped cost-effectively? | 6 KPI cards (`Total Orders`, `Order Fulfillment %`, `Customer OTD %`, `Avg Delivery Days`, `Delivery Variance`, `Total Freight Cost`), Monthly OTD % & Volume Combo Chart, Delivery Status Donut (`ON_TIME`, `ADVANCE`, `LATE`), Ship-from DC Scorecard Matrix |
| 2 | `SC 02 - Fulfillment Funnel` | Visible | How many orders are placed vs shipped vs canceled vs flagged as suspected fraud? | **Order Status Funnel Chart** (`Order Status Group`: `Shipped` vs `Open` vs `Canceled` vs `Fraud`), Cancellation & Fraud Rate Trend, Lost Revenue Estimate Card (non-recognised orders, including open orders), Root Breakdown Bar (`Segment` / `Payment Type` via the `FP_SC_Breakdown` Field Parameter, §2.4) |
| 3 | `SC 03 - Delivery & Ship Mode` | Visible | How do ship modes compare against promised delivery windows, and what drives late shipments? | **Actual vs Scheduled Ship Days Clustered Bar** (`by ship_mode`), Delivery Days Variance Histogram (`variance_band` from the view), Monthly Late Share % Trend, **Key Influencers AI Visual** (drivers of `is_late`) |
| 4 | `SC 04 - Regional Map` | Visible | Which US states and regions have the strongest demand, fastest delivery, or longest distances? | **US State Filled Map / Azure Map** (colored by `Customer OTD %`, `Revenue`, or `Avg Freight/Shipment` via Field Parameter), Region Summary Bar (`Region -> State` drill-down), **Distance vs Delivery Days Scatter Plot** (`Dim Geography[distance_miles]`), Serving DC Coverage Matrix |
| 5 | `SC 05 - Freight Economics` | Visible | What does outbound delivery cost per shipment and per unit across modes and routes? | 4 KPI cards (`Freight Cost`, `Freight per Shipment`, `Freight per Unit`, `Freight % of Revenue`), Freight Cost per Shipment by `ship_mode` & `region` Matrix, Monthly Freight Cost & Unit Rate Combo Chart, Top 10 Costliest States Bar |
| 6 | `SC 06 - Demand & Seasonality` | Visible | How does product demand move seasonally across months, years, and customer segments? | **12-Month x 10-Year Seasonality Heatmap Matrix**, Units & Orders Trend by `Dim Customer[segment]` Stacked Area, Product Department Demand Share Treemap, Top/Bottom 10 SKUs Growth Table (with YoY % & right-click drill-through to Inventory's `DT_Item_Movement_History`) |
| 7 | `DT_Order_Detail` | Hidden (`Drill-through`) | Complete order-level lifecycle: lines, items, ship mode, promised vs actual days, freight | Drill-through on `Fact Sales Order Line[order_number]`; shows Order header measures, Delivery Status badge, Shipping details (via `TREATAS`, §4.7), and Order Line items table |
| 8 | `TT_Region_OTIF` | Hidden (`Tooltip`) | Hover summary over any US state or region on the map | Compact `320 x 240` tooltip with Orders, Revenue, Fulfillment %, OTD %, Avg Ship Days, and Freight/Shipment |

---

## 2. Task — Create Calculated Columns, Geography Sorting, and Field Parameters

**Purpose:** Set up delivery variance histogram sorting, order status grouping, geographic data categories for mapping, interactive metric/dimension selectors, and the default date filter.

| Field | Value |
|---|---|
| Owner | Supply chain lead |
| Files | `bi/powerbi/DataForge.SemanticModel/tables/` |
| Consumes | a. `Dim Geography`, `Dim Order Profile`, `Dim Date`, `Fact Shipment` from [README.md](README.md) task 4.2 |
| Produces | a. Map-ready data categories on `Dim Geography`<br>b. `variance_band` sorted by `variance_band_sort` on `Fact Shipment`<br>c. `Order Status Group` calculated column on `Dim Order Profile`<br>d. `FP_SC_Map_Metric` and `FP_SC_Breakdown` Field Parameters<br>e. Default report filter on `'Dim Date'[is_operating_period]` |

### 2.1 Set Data Categories on `Dim Geography`

In **Table View / Column tools**, set:
- `Dim Geography[state_name]` -> **State or Province**
- `Dim Geography[state_code]` -> **State or Province**
- `Dim Geography[region]` -> **Region**
- (Optional: if using postal code pins on `Dim Customer`, set `postal_code` -> **Postal Code**, prefixed with `US` via helper column so Power BI never maps US ZIP codes internationally.)

### 2.2 Sort `variance_band` on `Fact Shipment` (Histogram Distribution)

`rpt.vw_fact_shipment` already provides `variance_band` and `variance_band_sort`. Do not add a calculated column. Sort `variance_band` by `variance_band_sort`.

The bands in the data are `1 Day Early` (2), `Exact On Time` (3), `1 Day Late` (4), `2 Days Late` (5), and `3+ Days Late` (6). There is no `2+ Days Early` row: the minimum `ship_days_variance` is `-1`.

### 2.3 Create `Order Status Group` on `Dim Order Profile`

`order_status` has 9 values. Group them so the funnel reads cleanly:

```dax
Order Status Group =
SWITCH (
    TRUE (),
    'Dim Order Profile'[order_status] IN { "CLOSED", "COMPLETE" }, "Shipped",
    'Dim Order Profile'[order_status] = "CANCELED", "Canceled",
    'Dim Order Profile'[order_status] = "SUSPECTED_FRAUD", "Fraud",
    "Open"    // PENDING, ON_HOLD, PAYMENT_REVIEW, PROCESSING, PENDING_PAYMENT
)

Order Status Group Sort =
SWITCH (
    'Dim Order Profile'[Order Status Group],
    "Shipped",  1,
    "Open",     2,
    "Canceled", 3,
    4
)
```

Sort `Order Status Group` by `Order Status Group Sort`. The 5 open statuses are 265 orders, all placed in Dec 2019.

### 2.4 Create Field Parameters: `FP_SC_Map_Metric` and `FP_SC_Breakdown`

`FP_SC_Map_Metric` includes:
- `"Customer OTD %"` -> `[Customer OTD %]`
- `"Revenue"` -> `[Revenue]`
- `"Shipments"` -> `[Shipment Count]`
- `"Freight per Shipment"` -> `[Freight per Shipment]`
- `"Avg Delivery Days"` -> `[Avg Actual Ship Days]`

`FP_SC_Breakdown` (fields, used on Page 2) includes:
- `"Segment"` -> `'Dim Customer'[segment]`
- `"Payment Type"` -> `'Dim Order Profile'[payment_type]`

### 2.5 Set the Default Date Filter

Add a report-level filter `'Dim Date'[is_operating_period] = "2010-2019 Operating"`. This keeps 2010-01-01 to 2019-12-31 and hides the `Boundary Date` rows (2009 and 2020).

### 2.6 Verification

a. Check the US Filled Map plots all **51 geographies** (50 states + DC) inside the United States with zero misplaced pins in Europe/Asia.

b. Confirm `variance_band` orders left-to-right from `1 Day Early` to `3+ Days Late`.

c. Confirm `Order Status Group` shows `Shipped` 219,550, `Open` 265, `Canceled` 26,537, `Fraud` 2,460 orders by order date (total 248,812).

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

All funnel measures below count orders by **order date** (`USERELATIONSHIP` on `order_date_key`). The active relationship on both facts is `ship_date_key`, and canceled / suspected-fraud orders never ship (`ship_date_key = -1`, which `rpt.vw_dim_date` does not expose). Without `USERELATIONSHIP` those orders drop out under any date filter, pushing cancellation and fraud rates to ~0% and fulfillment to ~100%.

```dax
Total Orders Placed =
CALCULATE (
    DISTINCTCOUNT ( 'Fact Sales Order Line'[order_number] ),
    USERELATIONSHIP ( 'Fact Sales Order Line'[order_date_key], 'Dim Date'[date_key] )
)

Fulfilled Orders =
CALCULATE (
    DISTINCTCOUNT ( 'Fact Shipment'[order_number] ),
    'Fact Shipment'[is_fulfilled] = TRUE (),
    USERELATIONSHIP ( 'Fact Shipment'[order_date_key], 'Dim Date'[date_key] )
)

// KPI-SCO-01: Order Fulfillment Rate % (orders placed in the period that shipped)
Order Fulfillment Rate % =
DIVIDE ( [Fulfilled Orders], [Total Orders Placed] )

Canceled Orders =
CALCULATE (
    DISTINCTCOUNT ( 'Fact Sales Order Line'[order_number] ),
    'Fact Sales Order Line'[is_canceled] = TRUE (),
    USERELATIONSHIP ( 'Fact Sales Order Line'[order_date_key], 'Dim Date'[date_key] )
)

Suspected Fraud Orders =
CALCULATE (
    DISTINCTCOUNT ( 'Fact Sales Order Line'[order_number] ),
    'Fact Sales Order Line'[is_suspected_fraud] = TRUE (),
    USERELATIONSHIP ( 'Fact Sales Order Line'[order_date_key], 'Dim Date'[date_key] )
)

Cancellation Rate % =
DIVIDE ( [Canceled Orders], [Total Orders Placed] )

Suspected Fraud Rate % =
DIVIDE ( [Suspected Fraud Orders], [Total Orders Placed] )

// Revenue value not recognised (by order date): canceled, suspected fraud,
// and the 265 open Dec-2019 orders that had not shipped by the data cut-off
Non-Recognised Order Value =
CALCULATE (
    SUM ( 'Fact Sales Order Line'[net_amount] ),
    'Fact Sales Order Line'[is_revenue_recognised] = FALSE (),
    USERELATIONSHIP ( 'Fact Sales Order Line'[order_date_key], 'Dim Date'[date_key] )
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

`[Units Ordered]` is true demand by **order date**. On the active ship-date relationship, the 1,087,622 units on unshipped lines (`ship_date_key = -1`) would drop out under any date filter. For order-date order counts use `[Total Orders Placed]` (§3.1).

```dax
// True demand: all ordered units by order date (total 7,039,099)
Units Ordered =
CALCULATE (
    SUM ( 'Fact Sales Order Line'[quantity] ),
    USERELATIONSHIP ( 'Fact Sales Order Line'[order_date_key], 'Dim Date'[date_key] )
)

// Recognised (shipped) units by ship date, matching [Revenue]'s date basis (total 5,951,477)
Units Sold =
CALCULATE (
    SUM ( 'Fact Sales Order Line'[quantity] ),
    'Fact Sales Order Line'[is_revenue_recognised] = TRUE ()
)

// Orders shipped in the period (active ship-date relationship), matching [Revenue]'s date basis
Shipped Orders =
CALCULATE (
    DISTINCTCOUNT ( 'Fact Shipment'[order_number] ),
    'Fact Shipment'[is_fulfilled] = TRUE ()
)

// Recognised orders counted on the order lines, so Dim Item filters it.
// Equals [Shipped Orders] at order level; per SKU it counts orders that contain the SKU.
Recognised Orders (Lines) =
CALCULATE (
    DISTINCTCOUNT ( 'Fact Sales Order Line'[order_number] ),
    'Fact Sales Order Line'[is_revenue_recognised] = TRUE ()
)

Avg Order Value (AOV) =
DIVIDE ( [Revenue], [Recognised Orders (Lines)] )

Avg Units per Order =
DIVIDE ( [Total Shipped Units], [Shipped Orders] )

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

a. Check `[Late Delivery Share %]` across 2010–2019 matches **`~10.1%`** (22,097 / 219,550).

b. Check `[Customer OTD %]` + `[Late Delivery Share %]` equals exactly **`100.0%`**.

c. Check `[Units Ordered]` = 7,039,099 and `[Units Sold]` = 5,951,477 for 2010–2019.

d. Dec-2019 `[Order Fulfillment Rate %]` is about 85.0%. The month is right-censored: the 265 open orders had not shipped by the data cut-off. Read the last month with care.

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
| a | **Funnel Chart** | Category: `Dim Order Profile[Order Status Group]` (`Shipped`, `Open`, `Canceled`, `Fraud`); Values: `[Total Orders Placed]` | Displays share of orders shipped vs still open vs canceled vs suspected fraud. `Open` exists only in Dec 2019. |
| b | **4 KPI Cards** | `[Order Fulfillment Rate %]`, `[Cancellation Rate %]`, `[Suspected Fraud Rate %]`, `[Non-Recognised Order Value]` | Highlights revenue leakage from unfulfilled orders. `[Non-Recognised Order Value]` includes open Dec-2019 orders. |
| c | **Line Chart** | X-axis: `Dim Date[year_month]`; Y-axis: `[Cancellation Rate %]`, `[Suspected Fraud Rate %]` | Tracks stability over 2010–2019. |
| d | **Clustered Bar** | Y-axis: `FP_SC_Breakdown` (`Dim Customer[segment]` / `Dim Order Profile[payment_type]`); X-axis: `[Cancellation Rate %]`, `[Suspected Fraud Rate %]` | Cross-filters funnel and card strip. |

### 4.3 Page 3: `SC 03 - Delivery & Ship Mode` (`KPI-SCO-02`, `KPI-SCO-03`, `KPI-SCO-04`)

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **Clustered Bar Chart** | Y-axis: `Dim Ship Mode[ship_mode]`; X-axis: `[Avg Scheduled Ship Days]` (`#6C7A89`), `[Avg Actual Ship Days]` (`#1B365D`) | Immediate visual check of promise vs reality per ship mode! |
| b | **Distribution Histogram (Column Chart)** | X-axis: `Fact Shipment[variance_band]` (sorted by `variance_band_sort`, `2..6`); Y-axis: `[Shipment Count]` | Diverging palette: Teal/Green (early/on-time) -> Amber (`1 Day Late`) -> Red (`3+ Days Late`). |
| c | **Line Chart** | X-axis: `Dim Date[year_month]`; Y-axis: `[Late Delivery Share %]`; Legend: `Dim Ship Mode[ship_mode]` | Reveals whether specific ship modes spike seasonally. |
| d | **Key Influencers (AI Visual)** | Analyze: `Fact Shipment[is_late]` (Explained by: `Dim Ship Mode[ship_mode]`, `Dim Geography[region]`, `Dim Location[location_code]` (ship-from DC), `Dim Customer[segment]`) | Automatic statistical segmentation of late deliveries. |

### 4.4 Page 4: `SC 04 - Regional Map`

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **Metric Field Parameter Slicer** | `FP_SC_Map_Metric` (horizontal button chips) | Switches map coloring, bar chart metric, and dynamic map title live. |
| b | **US Filled Map (or Shape Map)** | Location: `Dim Geography[state_name]`; Saturation / Color: `FP_SC_Map_Metric`; Tooltip: **`TT_Region_OTIF`** | Zoom to Continental US (`AK` and `HI` toggle note). |
| c | **Scatter Chart (Distance Impact)** | Details: `Dim Geography[state_name]`; X-axis: `Dim Geography[distance_miles]`; Y-axis: `[Freight per Shipment]`; Size: `[Shipment Count]`; Legend: `Dim Geography[serving_dc_code]` | Visually confirms freight rate-card relationship with distance from serving DC! |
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
| a | **Seasonality Heatmap Matrix** | Rows: `Dim Date[year]`; Columns: `Dim Date[month_name]` (sorted `1..12`); Values: `[Units Ordered]` (demand by order date); Tooltip: `[Demand Seasonality Index]` | Color scale white -> teal -> deep navy instantly highlights peak retail months (Q4 / sporting seasons)! The tooltip shows each month against its year's monthly average (= 100). |
| b | **Stacked Area Chart** | X-axis: `Dim Date[year_month]`; Y-axis: `[Units Ordered]`; Legend: `Dim Customer[segment]` | Visualizes `CONSUMER`, `BUSINESS`, and `INSTITUTION` demand shares over 10 years. |
| c | **Treemap** | Group: `Dim Item[product_department_name]`; Details: `category_name`; Values: `[Units Ordered]` | Click category to inspect seasonal rhythm inside the heatmap. |
| d | **SKU Velocity Table** | `item_code`, `item_name`, `category_name`, `[Units Ordered]`, `[Units Sold]`, `[Revenue]`, `YoY %` (via `CG Time Intelligence`), `[Avg Order Value (AOV)]` (revenue per recognised order containing the SKU, §3.4) | Right-click drill-through to Inventory's **`DT_Item_Movement_History`**! |

### 4.7 Hidden Drill-Through Page: `DT_Order_Detail`

Target field: **`Fact Sales Order Line[order_number]`**.

`Fact Shipment` has its own `order_number` and no relationship to `Fact Sales Order Line`. The drill-through filter does not reach it on its own, so shipment measures on this page use `TREATAS`. The data has one shipment per order (219,550 shipments = 219,550 shipped orders), so each value is a single shipment. Header values are measures, not raw columns.

Canceled and fraud orders have `ship_date_key = -1`. The default `is_operating_period` filter hides their lines on the active ship-date relationship, so page measures use `REMOVEFILTERS ( 'Dim Date' )`.

```dax
// Shipment values for the drilled order
DT Freight Cost =
CALCULATE (
    [Total Freight Cost],
    TREATAS ( VALUES ( 'Fact Sales Order Line'[order_number] ), 'Fact Shipment'[order_number] )
)
// Same pattern for [Avg Scheduled Ship Days], [Avg Actual Ship Days],
// [Avg Ship Days Variance], and MAX ( 'Fact Shipment'[delivery_status] )

// Header values (same MAXX + RELATED pattern for Dim Geography[state_name] / [region],
// Dim Location[location_code], Dim Ship Mode[ship_mode],
// Dim Order Profile[order_status] / [payment_type])
DT Customer Segment =
CALCULATE (
    MAXX ( 'Fact Sales Order Line', RELATED ( 'Dim Customer'[segment] ) ),
    REMOVEFILTERS ( 'Dim Date' )
)

DT Order Date =
CALCULATE (
    LOOKUPVALUE (
        'Dim Date'[full_date],
        'Dim Date'[date_key], MAX ( 'Fact Sales Order Line'[order_date_key] )
    ),
    REMOVEFILTERS ( 'Dim Date' )
)
// DT Ship Date: same pattern on ship_date_key (BLANK for unshipped orders)
```

- Header card: `[DT Order Date]`, `[DT Ship Date]`, `[DT Customer Segment]`, `[DT State]` / `[DT Region]`, `[DT Ship-From DC]`, `[DT Ship Mode]`, `[DT Order Status]`, `[DT Payment Type]`
- Delivery KPIs: `[DT Scheduled Days]`, `[DT Actual Days]`, `[DT Variance]`, `[DT Freight Cost]`, `[DT Delivery Status]`
- Order Lines Table: `Dim Item[item_code]`, `Dim Item[item_name]`, and `quantity`, `unit_price`, `discount_amount`, `net_amount`, `cogs_amount`, `gross_profit` as `SUM` measures wrapped in `REMOVEFILTERS ( 'Dim Date' )`

---

## 5. Verification & SQL Tie-Out

| # | Check | Sample Period | SQL Query (`DF_DW`) | Expected Result |
|---|---|---|---|---|
| a | `Total Orders Placed` | `2019` | `SELECT COUNT(DISTINCT order_number) FROM dw.fact_sales_order_line f JOIN dw.dim_date d ON d.date_key=f.order_date_key WHERE d.year=2019;` | Exact match (`29,378`) |
| b | `Customer OTD %` | `2010-2019` | `SELECT 100.0 * SUM(CASE WHEN delivery_status IN ('ON_TIME','ADVANCE') THEN 1 ELSE 0 END) / COUNT(*) FROM dw.fact_shipment;` | Exact match (`~89.9%`, 197,453 / 219,550) |
| c | `Total Freight Cost` | `2014-06`, `2017-11`, `2019-12` | `SELECT SUM(freight_cost) FROM dw.fact_shipment f JOIN dw.dim_date d ON d.date_key=f.ship_date_key WHERE d.year_month IN ('2014-06','2017-11','2019-12');` | `0.00` diff |
| d | `Distance vs Freight` | All states | Visually verify the Page 4 Scatter Plot (one point per state) | Positive slope across states (state-level correlation ~0.90). Shipment-level correlation is only ~0.07, so do not expect it per shipment. |
| e | `Units Ordered` | `2019` | `SELECT SUM(quantity) FROM dw.fact_sales_order_line f JOIN dw.dim_date d ON d.date_key=f.order_date_key WHERE d.year=2019;` | Exact match (`827,322`) |
