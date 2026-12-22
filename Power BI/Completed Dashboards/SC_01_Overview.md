# SC 01 - Overview

| Field | Value |
|---|---|
| Dashboard | Supply Chain & Order Fulfillment |
| Page | `SC 01 - Overview` (page 1 of 6) |
| Plan reference | a. [05_supply_chain_dashboard_plan.md](../05_supply_chain_dashboard_plan.md), section 4.1 (visual specification)<br>b. [07_supply_chain_and_procurement_build_plan.md](../07_supply_chain_and_procurement_build_plan.md), section 4.3 (measures) and section 4.4 a (page order) |
| KPIs | `KPI-SCO-01`, `KPI-SCO-02`, `KPI-SCO-03`, `KPI-SCO-04`, `KPI-SCO-05` (headline values) |
| Business question | Q2: Do we deliver when we promised? The page also gives the headline figures for Q1 (fulfillment) and Q5 (freight cost) |
| Audience | Supply chain and operations managers |
| Status | Built; every value tied out against `DF_DW` |

## 1. Screenshot

<!-- Save the screenshot of the whole page, with no slicer selected, as screenshots/SC_01_Overview.png -->

![SC 01 - Overview](screenshots/SC_01_Overview.png)

## 2. List the visuals and their significance

| # | Visual type | Fields and measures | Question it answers | Why this visual type |
|---|---|---|---|---|
| a | 2 slicers (dropdown) | `Dim Date[year]` (2010–2019); `Dim Customer[segment]` | Which year and which customer segment am I looking at? | Filters every visual on the page at once. The year filters order measures by order date and shipment measures by ship date |
| b | 6 KPI cards | `Total Orders Placed`, `Order Fulfillment Rate %`, `Customer OTD %`, `Avg Actual Ship Days`, `Avg Ship Days Variance`, `Total Freight Cost` | Is the operation healthy right now: volume, fulfillment, punctuality, speed, cost? | A card shows one number in large type, so a manager reads the six headline figures in seconds before looking at any detail |
| c | Line and clustered column chart (combo) | X-axis: `year` → `quarter_name` → `month_name`; columns: `Shipment Count`; line: `Customer OTD %` | Has on-time delivery held up as volume grew? | Puts volume (columns, left axis) and a rate (line, right axis) on one time axis, so a fall in on-time delivery can be read against a rise in volume. Drill-down goes from year to quarter to month |
| d | Donut chart | Legend: `Fact Shipment[delivery_status]`; values: `Shipment Count` | What share of shipments arrives early, on time and late? | Shows parts of one whole. With only three categories, the share of late shipments (red) stands out at once |
| e | Matrix with icons | Rows: `Dim Location[location_code]`; values: `Shipment Count`, `Customer OTD %`, `Avg Actual Ship Days`, `Freight per Shipment` | Which distribution centre is slowest, least punctual or most expensive? | Compares the four DCs side by side on four measures. Icon rules on OTD % flag a DC that falls below the threshold |

## 3. Record the findings

a. 89.6% of shipments arrive on time or early and 10.4% arrive late. The rate stays between 87.5% and 90.7% in every year, while shipments grow from 19,636 in 2010 to 28,253 in 2019, so growth has not hurt delivery.

b. 90.4% of orders ship; the remaining orders are canceled or stopped as suspected fraud. The detail is on `SC 02`.

c. `DC_EAST` ships the most (70,525) at the lowest cost per shipment ($203.86). `DC_CENTRAL` and `DC_WEST` are the slowest (about 3.0 days) and the most expensive (about $220 per shipment).

## 4. Check the tie-out

No slicer selected, values from SQL on `DF_DW`:

| Visual | Measure | Expected | Result |
|---|---|---|---|
| b | Total Orders Placed | 248,812 | Pass |
| b | Order Fulfillment Rate % | 90.36% | Pass |
| b | Customer OTD % | 89.57% | Pass |
| b | Avg Actual Ship Days | 2.93 | Pass |
| b | Avg Ship Days Variance | 0.01 | Pass |
| b | Total Freight Cost | $47,653,279.74 | Pass |
| c | Shipment Count, 2010 and 2019 | 19,636 and 28,253 | Pass |
| d | Delivery status share | LATE 10.43%, ON_TIME 46.36%, ADVANCE 43.21% | Pass |
| e | DC_CENTRAL | 47,608 · 89.02% · 3.03 · $220.16 | Pass |
| e | DC_EAST | 70,525 · 89.89% · 2.84 · $203.86 | Pass |
| e | DC_SOUTHEAST | 58,626 · 89.82% · 2.90 · $206.76 | Pass |
| e | DC_WEST | 48,058 · 89.33% · 3.02 · $222.09 | Pass |
| e | Total | 224,817 · 89.57% · 2.93 · $211.96 | Pass |
| a | Segment = BUSINESS only | 52,292 shipments, $19,028,987.96 freight | Pass |

## 5. Record the model decisions made while building this page

a. Deleted the auto-detected relationship between `Fact Sales Order Line` and `Fact Shipment` on `order_id`. It made Power BI deactivate the date, geography and ship mode relationships of `Fact Shipment`, so every year showed the same shipment count.

b. Deleted the auto-detected relationship between `Dim Customer` and `Dim Geography`. It created a second path from `Fact Shipment` to `Dim Geography`.

c. Turned off **Autodetect new relationships after data is loaded**, so a refresh does not create them again.

d. Removed two visuals that answered no question on this page: a gauge of `Demand Seasonality Index` and `Avg Order Value`, and a KPI visual of gross amount against gross profit. Seasonality belongs on `SC 06`; revenue and gross profit belong on the Finance dashboard.
