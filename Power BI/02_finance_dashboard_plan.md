# Financial Performance Dashboard Plan

**Purpose:**

a. Provide a **6-page** (+ 1 hidden drill-through page + 1 custom tooltip page) finance dashboard covering Profit & Loss, Gross Margin drivers, Operating Expenses, Freight/Expedite costs, Budget vs Actual & Committed Spending, AR/AP Ageing, Working Capital, and Cash Flow.

b. Implement all 15 finance KPIs (`KPI-FIN-01` through `KPI-FIN-15`) from [kpi_dictionary.csv](../docs/requirements/kpi_dictionary.csv) without a general ledger, aggregating multi-fact metrics (`Gross Profit`, `Net Profit`) cleanly at the monthly grain.

c. Demonstrate advanced Power BI modeling: **Waterfall P&L bridge**, **What-If price/discount simulation**, **Field Parameter metric/axis switching**, **semi-additive AR/AP month-end ageing**, **DSO/DPO cycle analytics**, and **account drill-through**.

Part of the [Power BI Master Plan](README.md). Sections labelled **Task** require action. Every other section is reference.

| Metadata | Value |
|---|---|
| Owner Role | Finance lead |
| Pages | 6 visible + 1 hidden drill-through (`DT_Finance_Open_Items`) + 1 tooltip (`TT_Finance_Dept`) |
| Measure Table | `_Measures_Finance` |
| Fact Tables Used | `Fact Sales Order Line`, `Fact Inventory Movement`, `Fact Shipment`, `Fact Purchase Order`, `Fact Stock Transfer`, `Fact Operating Expense`, `Fact Budget`, `Fact Supplier Invoice Line`, `Fact Procure To Pay`, `Fact Open Item Monthly`, `Fact Customer Invoice`, `Fact Customer Receipt`, `Fact Supplier Payment` |

---

## 1. Page Architecture

| # | Page Name | Tab Visibility | Primary Business Question | Key Visuals |
|---|---|---|---|---|
| 1 | `Fin 01 - P&L Overview` | Visible | What did the company earn, spend, and keep as net profit? | 6 KPI cards (`Revenue`, `COGS`, `Gross Profit`, `Gross Margin %`, `OpEx`, `Net Profit`), **P&L Waterfall Chart** (Revenue -> COGS -> Freight -> Expedite -> OpEx -> Net Profit), Monthly Revenue vs Net Profit combo chart, Yearly P&L Matrix with `CG Time Intelligence` (`Current / PY / YoY % / YTD`) |
| 2 | `Fin 02 - Margin Drivers` | Visible | Which products, regions, and customer segments drive margin — and what if discounts shift? | **What-If Margin Simulator** slider (`Discount Shift %`), Clustered Bar by `FP_Fin_Dimension`, Scatter Plot (`Revenue` vs `Gross Margin %` by Item), Revenue & Margin % Trend, Margin Contribution Matrix with conditional heatmaps |
| 3 | `Fin 03 - Costs & OpEx` | Visible | Where are operating expenses, outbound freight, and expedite costs going? | Stacked Column Chart (`OpEx` by `expense_category`: `SALARIES`, `RENT`, `UTILITIES`, `OTHER`), Department Cost Breakdown Bar, Freight + Expedite Trend Line, **Cost % of Revenue** Matrix |
| 4 | `Fin 04 - Budget vs Actual` | Visible | Is every department within its operating budget, and is Procurement within purchasing budget counting commitments? | Operating Budget vs Actual Variance Bullet/Clustered Bar (`6 departments`), **Purchasing Budget + Actual + Open Commitments Stacked Chart**, Variance % Trend Line, Department Variance Table (favorable green / unfavorable red) |
| 5 | `Fin 05 - AR AP Ageing` | Visible | How much do customers owe us, how much do we owe suppliers, and how old are those balances? | Toggle button (`AR` vs `AP` or side-by-side panels), **Ageing Bucket Stacked Column** (`Current`, `1-30 Days`, `31-60 Days`, `61-90 Days`, `90+ Days`), Overdue Balance Trend (monthly), Top 10 Customers / Suppliers with overdue balances (right-click drill-through to `DT_Finance_Open_Items`) |
| 6 | `Fin 06 - Cash Flow` | Visible | How much cash flowed in vs out each month, and how fast do we collect and pay? | 4 KPI cards (`Cash Received`, `Cash Paid`, `Net Cash Flow`, `DSO` / `DPO`), Monthly Cash In vs Cash Out Clustered Bar + Cumulative Cash Line, **DSO vs DPO Comparison Trend**, Customer Receipt Timing by Segment (`CONSUMER` immediate vs `BUSINESS`/`INSTITUTION` 30-day terms) |
| 7 | `DT_Finance_Open_Items` | Hidden (`Drill-through`) | Which specific invoices make up this customer's or supplier's open balance? | Drill-through on `Dim Customer[customer_code]` or `Dim Supplier[supplier_code]`; displays Invoice ID, Ageing Bucket, Days Past Due, Open Amount, and Back button |
| 8 | `TT_Finance_Dept` | Hidden (`Tooltip`) | Quick department budget & cost snapshot on hover | Compact `320 x 240` tooltip with Budget, Actual, Committed, Variance $, Variance %, and tiny 4-category bar |

---

## 2. Task — Create Calculated Tables, Columns, and Parameters

**Purpose:** Set up disconnected tables powering the P&L Waterfall bridge, What-If sensitivity slider, and dynamic dimension slicer.

| Field | Value |
|---|---|
| Owner | Finance lead |
| Files | `bi/powerbi/DataForge.SemanticModel/tables/` |
| Consumes | a. Base star-schema tables from [README.md](README.md) task 4.2 |
| Produces | a. `Ref P&L Bridge` table<br>b. `P_Discount_Shift` What-If parameter<br>c. `FP_Fin_Dimension` Field Parameter |

### 2.1 Create Disconnected Table: `Ref P&L Bridge` (for Waterfall & Structured P&L Matrix)

Using **Modeling -> New table**:

```dax
Ref P&L Bridge =
DATATABLE (
    "Line Item", STRING,
    "Sort Order", INTEGER,
    "Line Type", STRING,
    {
        { "Revenue",            1, "INFLOW" },
        { "COGS",               2, "OUTFLOW" },
        { "Gross Profit",       3, "SUBTOTAL" },
        { "Freight Cost",       4, "OUTFLOW" },
        { "Expedite Cost",      5, "OUTFLOW" },
        { "Operating Expenses", 6, "OUTFLOW" },
        { "Net Profit",         7, "TOTAL" }
    }
)
```

Sort `"Line Item"` by `"Sort Order"`. (Use a **Stacked Column / Waterfall workaround** with invisible spacer or native Waterfall **Category = `Line Item` (rows 1,2,4,5,6)** with Net Profit as built-in Total bar — both are clearly documented in Section 4.1.)

### 2.2 Create What-If Parameter: `P_Discount_Shift`

Using **Modeling -> New parameter -> Numeric range**:
- Name: `P_Discount_Shift`
- Data type: `Decimal number`
- Minimum: `-0.05` (`-5%`)
- Maximum: `0.05` (`+5%`)
- Increment: `0.005` (`0.5%`)
- Default: `0`

### 2.3 Create Field Parameter: `FP_Fin_Dimension`

Include:
- `"Product Department"` -> `'Dim Item'[product_department_name]`
- `"Category"` -> `'Dim Item'[category_name]`
- `"Customer Segment"` -> `'Dim Customer'[segment]`
- `"Region"` -> `'Dim Geography'[region]`
- `"State"` -> `'Dim Geography'[state_name]`
- `"Payment Type"` -> `'Dim Order Profile'[payment_type]`

### 2.4 Verification

a. Confirm `Ref P&L Bridge` contains 7 rows sorted cleanly from `1` to `7`.

b. Move `P_Discount_Shift` slider from `0%` to `2%` and confirm `P_Discount_Shift Value` returns `0.02`.

---

## 3. Task — Create Finance DAX Measures (`_Measures_Finance`)

**Purpose:** Author all 15 KPIs (`KPI-FIN-01` to `KPI-FIN-15`), P&L bridge switching logic, variance formulas, ageing shares, DSO, DPO, and What-If sensitivity measures.

| Field | Value |
|---|---|
| Owner | Finance lead |
| Files | `bi/powerbi/DataForge.SemanticModel/tables/_Measures_Finance.tmdl` |
| Consumes | a. `Fact Sales Order Line`, `Fact Inventory Movement`, `Fact Shipment`, `Fact Purchase Order`, `Fact Stock Transfer`, `Fact Operating Expense`, `Fact Budget`, `Fact Supplier Invoice Line`, `Fact Procure To Pay`, `Fact Open Item Monthly`, `Fact Customer Receipt`, `Fact Supplier Payment` |
| Produces | a. Governed DAX measures organized in 6 display folders |

### 3.1 Display Folder: `01 Revenue & Margin`

```dax
// KPI-FIN-01: Revenue recognised strictly at shipment (excludes canceled & fraud)
Revenue =
CALCULATE (
    SUM ( 'Fact Sales Order Line'[net_amount] ),
    'Fact Sales Order Line'[is_revenue_recognised] = TRUE ()
)

Gross Sales =
CALCULATE (
    SUM ( 'Fact Sales Order Line'[gross_amount] ),
    'Fact Sales Order Line'[is_revenue_recognised] = TRUE ()
)

Total Discounts =
CALCULATE (
    SUM ( 'Fact Sales Order Line'[discount_amount] ),
    'Fact Sales Order Line'[is_revenue_recognised] = TRUE ()
)

Discount Rate % =
DIVIDE ( [Total Discounts], [Gross Sales] )

// KPI-FIN-02: COGS from inventory movement ledger (moving weighted average cost)
COGS =
ABS (
    CALCULATE (
        SUM ( 'Fact Inventory Movement'[movement_value] ),
        'Dim Movement Type'[movement_type_code] = "SALES_SHIPMENT"
    )
)

// KPI-FIN-03: Two facts at different grains; keep separate in filter context
// Note: when slicing by Customer/Geography (not present on Fact Inventory Movement),
// fall back cleanly to line-level cogs_amount carried on Fact Sales Order Line.
Gross Profit =
IF (
    ISFILTERED ( 'Dim Customer' ) || ISFILTERED ( 'Dim Geography' ) || ISFILTERED ( 'Dim Ship Mode' ),
    [Revenue] - CALCULATE (
        SUM ( 'Fact Sales Order Line'[cogs_amount] ),
        'Fact Sales Order Line'[is_revenue_recognised] = TRUE ()
    ),
    [Revenue] - [COGS]
)

// KPI-FIN-04
Gross Margin % =
DIVIDE ( [Gross Profit], [Revenue] )

// What-If Scenario: Simulated Revenue & Margin under Discount Shift slider
Simulated Revenue =
[Revenue] - ( [Gross Sales] * 'P_Discount_Shift'[P_Discount_Shift Value] )

Simulated Gross Profit =
[Simulated Revenue] - [COGS]

Simulated Gross Margin % =
DIVIDE ( [Simulated Gross Profit], [Simulated Revenue] )
```

### 3.2 Display Folder: `02 Costs & Net Profit`

```dax
// KPI-FIN-05
Operating Expenses =
SUM ( 'Fact Operating Expense'[expense_amount] )

// KPI-FIN-06
Freight Cost =
SUM ( 'Fact Shipment'[freight_cost] )

Freight % of Revenue =
DIVIDE ( [Freight Cost], [Revenue] )

// KPI-FIN-07: PO expedite + Plant-to-DC transfer expedite
PO Expedite Cost =
SUM ( 'Fact Purchase Order'[expedite_cost] )

Transfer Expedite Cost =
SUM ( 'Fact Stock Transfer'[expedite_cost] )

Expedite Cost =
[PO Expedite Cost] + [Transfer Expedite Cost]

// KPI-FIN-08: Net Profit (no GL in scope)
Net Profit =
[Revenue] - [COGS] - [Freight Cost] - [Expedite Cost] - [Operating Expenses]

Net Profit Margin % =
DIVIDE ( [Net Profit], [Revenue] )

// Waterfall Chart & Matrix Measure (signed amounts for waterfall steps)
P&L Waterfall Amount =
VAR _Item = SELECTEDVALUE ( 'Ref P&L Bridge'[Line Item] )
RETURN
    SWITCH (
        _Item,
        "Revenue",            [Revenue],
        "COGS",               -[COGS],
        "Freight Cost",       -[Freight Cost],
        "Expedite Cost",      -[Expedite Cost],
        "Operating Expenses", -[Operating Expenses],
        BLANK ()
    )

P&L Matrix Value =
VAR _Item = SELECTEDVALUE ( 'Ref P&L Bridge'[Line Item] )
RETURN
    SWITCH (
        _Item,
        "Revenue",            [Revenue],
        "COGS",               [COGS],
        "Gross Profit",       [Gross Profit],
        "Freight Cost",       [Freight Cost],
        "Expedite Cost",      [Expedite Cost],
        "Operating Expenses", [Operating Expenses],
        "Net Profit",         [Net Profit]
    )
```

### 3.3 Display Folder: `03 Budget & Variance`

```dax
// KPI-FIN-09: Operating Budget vs Actual
Operating Budget =
CALCULATE (
    SUM ( 'Fact Budget'[budget_amount] ),
    'Dim Budget Type'[budget_type] = "OPERATING"
)

Operating Variance $ =
[Operating Budget] - [Operating Expenses]  -- Positive = Under Budget (favorable)

Operating Variance % =
DIVIDE ( [Operating Variance $], [Operating Budget] )

// KPI-FIN-11: Open PO committed spending
Committed Spending =
CALCULATE (
    SUM ( 'Fact Procure To Pay'[committed_value] ),
    'Dim Purchase Profile'[is_open] = TRUE ()
)

// KPI-FIN-10: Purchasing Budget vs Invoiced Spend + Committed
Purchasing Budget =
CALCULATE (
    SUM ( 'Fact Budget'[budget_amount] ),
    'Dim Budget Type'[budget_type] = "PURCHASING"
)

Purchasing Actual + Committed =
SUM ( 'Fact Supplier Invoice Line'[line_amount] ) + [Committed Spending]

Purchasing Remaining Budget =
[Purchasing Budget] - [Purchasing Actual + Committed]

Purchasing Utilization % =
DIVIDE ( [Purchasing Actual + Committed], [Purchasing Budget] )
```

### 3.4 Display Folder: `04 AR AP & Ageing`

```dax
// Helper: latest month-end date in current filter context (semi-additive guard!)
_Selected Month End Key =
VAR _MaxEnd =
    CALCULATE (
        MAX ( 'Fact Open Item Monthly'[month_end_date_key] ),
        ALLSELECTED ( 'Dim Date' )
    )
RETURN
    COALESCE ( MAX ( 'Fact Open Item Monthly'[month_end_date_key] ), _MaxEnd )

// KPI-FIN-12: AP Outstanding (snapshot at selected month end)
AP Outstanding =
VAR _EndKey =
    CALCULATE ( MAX ( 'Dim Date'[date_key] ), 'Dim Date'[is_month_end] = TRUE () )
RETURN
    CALCULATE (
        SUM ( 'Fact Open Item Monthly'[open_amount] ),
        'Fact Open Item Monthly'[item_class] = "AP",
        'Dim Date'[date_key] = _EndKey
    )

// KPI-FIN-13: AR Outstanding (snapshot at selected month end)
AR Outstanding =
VAR _EndKey =
    CALCULATE ( MAX ( 'Dim Date'[date_key] ), 'Dim Date'[is_month_end] = TRUE () )
RETURN
    CALCULATE (
        SUM ( 'Fact Open Item Monthly'[open_amount] ),
        'Fact Open Item Monthly'[item_class] = "AR",
        'Dim Date'[date_key] = _EndKey
    )

// Share of total AR/AP in each ageing bucket
AR Ageing Share % =
DIVIDE (
    [AR Outstanding],
    CALCULATE ( [AR Outstanding], ALL ( 'Dim Ageing Bucket' ) )
)

AP Ageing Share % =
DIVIDE (
    [AP Outstanding],
    CALCULATE ( [AP Outstanding], ALL ( 'Dim Ageing Bucket' ) )
)

// Overdue amounts (> 0 days past due)
AR Overdue =
CALCULATE ( [AR Outstanding], 'Dim Ageing Bucket'[min_days_past_due] > 0 )

AP Overdue =
CALCULATE ( [AP Outstanding], 'Dim Ageing Bucket'[min_days_past_due] > 0 )
```

### 3.5 Display Folder: `05 Cash Flow & Cycle`

```dax
// KPI-FIN-14: Monthly Cash Paid (supplier payments + OpEx paid same date)
Monthly Cash Paid =
SUM ( 'Fact Supplier Payment'[payment_amount] ) + [Operating Expenses]

// KPI-FIN-15: Monthly Cash Received
Monthly Cash Received =
SUM ( 'Fact Customer Receipt'[receipt_amount] )

Net Cash Flow =
[Monthly Cash Received] - [Monthly Cash Paid]

Cumulative Net Cash Flow =
CALCULATE (
    [Net Cash Flow],
    FILTER (
        ALLSELECTED ( 'Dim Date'[full_date] ),
        'Dim Date'[full_date] <= MAX ( 'Dim Date'[full_date] )
    )
)

// Average collection & payment cycle metrics
Avg Days to Collect (Customer) =
AVERAGE ( 'Fact Customer Receipt'[days_to_pay] )

Avg Days to Pay (Supplier) =
AVERAGE ( 'Fact Supplier Payment'[days_to_pay] )

// Working-capital ratio metrics (DSO and DPO annualized over R12M)
DSO (Days) =
VAR _R12Rev =
    CALCULATE (
        [Revenue],
        DATESINPERIOD ( 'Dim Date'[full_date], MAX ( 'Dim Date'[full_date] ), -12, MONTH )
    )
RETURN
    DIVIDE ( [AR Outstanding], _R12Rev ) * 365

DPO (Days) =
VAR _R12Spend =
    CALCULATE (
        SUM ( 'Fact Supplier Invoice Line'[line_amount] ),
        DATESINPERIOD ( 'Dim Date'[full_date], MAX ( 'Dim Date'[full_date] ), -12, MONTH )
    )
RETURN
    DIVIDE ( [AP Outstanding], _R12Spend ) * 365
```

*(Note: when `Fact Customer Receipt` is joined to `Dim Customer`, `CONSUMER` rows show `0` days to pay while `BUSINESS` and `INSTITUTION` reflect 30-day credit terms.)*

### 3.6 Verification

a. Compare `[Gross Profit]` with and without `Dim Geography` filtered — both match `sql/dw/09_reconciliation_checks.sql` Grid 4 (`33.8%` to `46.5%` margin across all product department-years).

b. Verify `[AR Outstanding]` and `[AP Outstanding]` return only **single month-end balances** (never cumulative sums across 12 months when `Year = 2019` is selected).

---

## 4. Visual-by-Visual Page Layout Specification

### 4.1 Page 1: `Fin 01 - P&L Overview`

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **6 New KPI Cards** | `[Revenue]`, `[COGS]`, `[Gross Profit]`, `[Gross Margin %]`, `[Operating Expenses]`, `[Net Profit]` | Show `YoY %` reference label via `CG Time Intelligence`; invert color rules on cost cards (`COGS`, `Operating Expenses`: increase = red, decrease = green). |
| b | **Waterfall Chart (P&L Bridge)** | Category: `Ref P&L Bridge[Line Item]`; Y-axis: `[P&L Waterfall Amount]` | Increase = `#2E7D32`, Decrease = `#B91C1C`, Total (`Net Profit`) = `#1B365D`; clean data labels `$M`. |
| c | **Combo Chart** | X-axis: `Dim Date` hierarchy; Columns: `[Revenue]`, `[Net Profit]`; Line: `[Net Profit Margin %]` | Drill-down enabled (`Year -> Quarter -> Month`). |
| d | **Structured P&L Matrix** | Rows: `Ref P&L Bridge[Line Item]`; Columns: `CG Time Intelligence` (`Current`, `PY`, `YoY Abs`, `YoY %`, `YTD`); Values: `[P&L Matrix Value]` | Bold formatting on `Gross Profit` and `Net Profit` rows; subtle top border separator lines. |

### 4.2 Page 2: `Fin 02 - Margin Drivers`

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **Controls Strip** | `FP_Fin_Dimension` button slicer + `P_Discount_Shift` What-If slider | Live comparison callout card: `[Simulated Gross Margin %]` vs `[Gross Margin %]`. |
| b | **Clustered Bar Chart** | Y-axis: `FP_Fin_Dimension`; X-axis: `[Revenue]`, `[Gross Profit]` | Click a bar to cross-filter the Scatter Plot and Trend. |
| c | **Scatter Chart (SKU Profitability)** | Details: `Dim Item[item_name]`; Legend: `product_department_name`; X-axis: `[Revenue]`; Y-axis: `[Gross Margin %]`; Size: `[Gross Profit]` | Quadrant medians via Analytics tab constant lines; flags low-margin high-volume SKUs. |
| d | **Line Chart** | X-axis: `Dim Date[year_month]`; Y-axis: `[Gross Margin %]`, `[Simulated Gross Margin %]` (dashed) | Demonstrates impact of pricing/discount changes over time. |
| e | **Heatmap Matrix** | Rows: `Dim Item[product_department_name] -> category_name`; Columns: `Dim Date[year]`; Values: `[Gross Margin %]` | Color scale: `#FEE2E2` (33%) -> `#FFFFFF` (40%) -> `#DCFCE7` (47%). |

### 4.3 Page 3: `Fin 03 - Costs & OpEx`

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **4 KPI Cards** | `[Operating Expenses]`, `[Freight Cost]`, `[PO Expedite Cost]`, `[Transfer Expedite Cost]` | Subtitle shows `% of Revenue` for each cost bucket. |
| b | **Stacked Column Chart** | X-axis: `Dim Date[year_month]` (or `year`); Y-axis: `[Operating Expenses]`; Legend: `Dim Expense Category[expense_category]` | Color-coded (`SALARIES`, `RENT`, `UTILITIES`, `OTHER`). |
| c | **Horizontal Bar Chart** | Y-axis: `Dim Department[department_name]`; X-axis: `[Operating Expenses]` | Tooltip page `TT_Finance_Dept` attached on hover. |
| d | **Dual-Line Chart** | X-axis: `Dim Date` hierarchy; Y-axis: `[Freight Cost]`, `[Expedite Cost]` | Highlights rush-shipping spikes vs baseline outbound freight. |
| e | **Cost Efficiency Matrix** | Rows: `Dim Department[department_name] -> Dim Expense Category[expense_category]`; Values: `[Operating Expenses]`, `YoY %`, `% of Total OpEx` | Data bars inside `% of Total OpEx`. |

### 4.4 Page 4: `Fin 04 - Budget vs Actual`

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **Operating Variance Bar Chart** | Y-axis: `Dim Department[department_name]`; X-axis: `[Operating Budget]`, `[Operating Expenses]` | Overlaid variance labels; conditional bar color (`Over Budget` = `#B91C1C`, `Under Budget` = `#2E7D32`). |
| b | **Stacked Column + Line (Purchasing — `KPI-FIN-10`)** | X-axis: `Dim Date[year_month]`; Stacked Columns: `Supplier Spend` (`#1B365D`) + `[Committed Spending]` (`#D97706`); Line: `[Purchasing Budget]` (`#6C7A89`) | Visually answers whether invoiced + open PO commitments exceed the monthly purchasing budget! |
| c | **Line Chart** | X-axis: `Dim Date[year_month]`; Y-axis: `[Operating Variance %]`, `[Purchasing Utilization %]` | Reference lines at `0%` variance and `100%` utilization. |
| d | **Variance Scorecard Table** | `department_name`, `[Operating Budget]`, `[Operating Expenses]`, `[Operating Variance $]`, `[Operating Variance %]`, Status icon | Icon rules: Green (`>=0%`), Amber (`-5% to 0%`), Red (`<-5%`). |

### 4.5 Page 5: `Fin 05 - AR AP Ageing`

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **Bookmark Toggle (`AR View` / `AP View`)** | Switch visual focus cleanly or display side-by-side KPI header cards (`[AR Outstanding]`, `[AR Overdue]`, `[AP Outstanding]`, `[AP Overdue]`) | Single-month selector (`Dim Date[year_month]`, defaults to `2019-12`). |
| b | **AR Ageing Stacked Column** | X-axis: `Dim Ageing Bucket[bucket_name]` (sorted `1..5`); Y-axis: `[AR Outstanding]`; Legend: `Dim Customer[segment]` | Color progression: Green (`Current`) -> Yellow -> Amber -> Orange -> Crimson (`90+ Days`). |
| c | **AP Ageing Column Chart** | X-axis: `Dim Ageing Bucket[bucket_name]`; Y-axis: `[AP Outstanding]` | Companion view using identical color ramp. |
| d | **Monthly Overdue Trend Line** | X-axis: `Dim Date[year_month]`; Y-axis: `[AR Overdue]`, `[AP Overdue]` | Tracks working-capital collections health across 2010–2019. |
| e | **Top 10 Overdue Accounts Table** | `customer_code` / `supplier_name`, `Total Open`, `90+ Days`, `Overdue %` | **Right-click Drill-through** enabled to `DT_Finance_Open_Items`. |

### 4.6 Page 6: `Fin 06 - Cash Flow`

| # | Visual Type | Fields / Measures | Interactivity & Formatting |
|---|---|---|---|
| a | **4 KPI Cards** | `[Monthly Cash Received]`, `[Monthly Cash Paid]`, `[Net Cash Flow]`, `[DSO (Days)]` (with `DPO (Days)` reference label) | Net Cash Flow card colored green/red dynamically. |
| b | **Combo Chart (Cash Flow & Cumulative)** | X-axis: `Dim Date` hierarchy; Clustered Columns: `[Monthly Cash Received]` (`#2E7D32`), `[Monthly Cash Paid]` (`#B91C1C`); Line: `[Cumulative Net Cash Flow]` (`#1B365D`) | Drill-down enabled (`Year -> Quarter -> Month`). |
| c | **Line Chart (Working Capital Cycle)** | X-axis: `Dim Date[year_month]`; Y-axis: `[DSO (Days)]`, `[DPO (Days)]` | Highlights gap between how fast customers pay us vs how fast we pay suppliers. |
| d | **Box / Clustered Column (Collection Speed by Segment)** | X-axis: `Dim Customer[segment]`; Y-axis: `[Avg Days to Collect (Customer)]` | Clearly validates `CONSUMER` = `0` days (pay at order) vs `BUSINESS` / `INSTITUTION` ~30-day terms. |

---

## 5. Verification & SQL Tie-Out

| # | Check | Sample Period | SQL Query (`DF_DW`) | Expected Result |
|---|---|---|---|---|
| a | `Revenue` | `2014-06`, `2017-11`, `2019-12` | `SELECT SUM(amount) FROM DF_ERP.fin.customer_invoice i JOIN dw.dim_date d ON d.full_date = i.invoice_date WHERE d.year_month IN ('2014-06','2017-11','2019-12');` | `0.00` diff vs `[Revenue]` |
| b | `COGS` | `2014-06`, `2017-11`, `2019-12` | `SELECT SUM(ABS(movement_value)) FROM dw.fact_inventory_movement m JOIN dw.dim_date d ON d.date_key=m.movement_date_key WHERE m.movement_type_code='SALES_SHIPMENT' AND d.year_month IN ('2014-06','2017-11','2019-12');` | `0.00` diff |
| c | `Operating Expenses` | `2019-12` | `SELECT SUM(expense_amount) FROM dw.fact_operating_expense oe JOIN dw.dim_date d ON d.date_key=oe.expense_date_key WHERE d.year_month='2019-12';` | `0.00` diff |
| d | `AR` & `AP` Outstanding | `2019-12` | `SELECT item_class, SUM(open_amount) FROM dw.fact_open_item_monthly WHERE month_end_date_key=20191231 GROUP BY item_class;` | `0.00` diff |
| e | `Committed Spending` | All open POs | `SELECT SUM(committed_value) FROM dw.fact_procure_to_pay p JOIN dw.dim_purchase_profile pp ON pp.purchase_profile_key=p.purchase_profile_key WHERE pp.is_open=1;` | `0.00` diff |
| f | `Net Profit` | `2019` full year | Manual sum of Revenue - COGS - Freight - Expedite - OpEx in SQL | `0.00` diff |
