# Financial Performance Dashboard Plan (As Built)

**Purpose:**

a. A **6-page** finance dashboard plus **1 hidden drill-through page**. It covers Profit & Loss, Gross Margin drivers, Operating Expenses, Freight and Expedite costs, Budget vs Actual and Committed Spending, AR/AP Ageing, Working Capital and Cash Flow.

b. It implements the 15 finance KPIs (`KPI-FIN-01` to `KPI-FIN-15`) from [kpi_dictionary.csv](../docs/requirements/kpi_dictionary.csv) without a general ledger. Multi-fact metrics (`Gross Profit`, `Net Profit`) are combined at company scope.

c. Modeling features built: **Waterfall P&L bridge**, **semi-additive AR/AP month-end balances**, **DSO/DPO cycle analytics** and **customer drill-through**. The What-If simulator, field parameters, calculation group and tooltip page from the first draft are not built yet; they are listed in §7.

Part of the [Power BI Master Plan](README.md). This document records the report **as built** in `DataForge - Financial.pbix`. Where the build differs from the first draft, the build wins; §8 lists the differences.

| Metadata | Value |
|---|---|
| Owner Role | Finance lead |
| Report File | `DataForge - Financial.pbix` |
| Pages | 6 visible + 1 hidden drill-through (`DT_Finance_Open_Items`) |
| Measure Table | `Measures_Finance` |
| Naming | Model tables keep the warehouse view names in snake_case without the `rpt.vw_` prefix (`fact_sales_order_line`, `dim_date`, ...). All DAX in this document uses those names. |
| Source | Import mode from `DF_DW` `rpt.vw_*` views (local SQL Server) |
| Report Filter | `dim_date[is_operating_period] = "2010-2019 Operating"` on all pages (team decision D2; §2.4) |
| Supplier Spend Rule | Supplier spend **excludes duplicate (`-DUP`) invoices** (team decision D1). `[Total Procurement Spend]` applies the rule. |
| Theme | [DataForge_theme.json](DataForge_theme.json) |

---

## 1. Page Architecture

| # | Page Tab | Header Text | Visibility | Business Question | Key Visuals |
|---|---|---|---|---|---|
| 1 | `P&L Overview` | Profit & Loss Overview | Visible | What did the company earn, spend and keep as net profit? | 6 KPI cards, P&L Waterfall, Revenue / Net Profit / Net Profit Margin % combo by year, P&L Statement matrix by year |
| 2 | `Margin Drivers` | Margin Drivers | Visible | Which departments, products, regions and segments drive margin? | Revenue & Gross Profit by department bar, Product Profitability scatter, Gross Margin % trend, Gross Margin % heatmap (department × year), Region and Segment slicers |
| 3 | `Costs & OpEx` | Costs & OpEx | Visible | Where are operating expenses, outbound freight and expedite costs going? | 4 KPI cards, OpEx by Category stacked column, OpEx by Department bar, Freight vs Expedite trend, OpEx by Department matrix, Year slicer |
| 4 | `Budget vs Actual` | Budget vs Actual | Visible | Is every department within its operating budget, and is Procurement within its purchasing budget counting commitments? | 4 KPI cards, Budget vs Actual by department bar, Purchasing Budget vs Spend + Commitments combo, Variance % and Utilization % trend, Department Variance Scorecard |
| 5 | `AR AP Ageing` | AR AP Ageing | Visible | How much do customers owe us, how much do we owe suppliers, and how old are those balances? | Left column with Year and Month slicers, 4 KPI cards, AR Ageing by segment, AP Ageing, Monthly Overdue Trend, Top 10 Customers by Overdue Balance (drill-through source) |
| 6 | `Cash Flow` | Cash Flow | Visible | How much cash came in and went out, and how fast do we collect and pay? | 5 KPI cards, Cash In vs Cash Out with Cumulative Net Cash combo, DSO vs DPO trend, Avg Days to Collect by segment, Yearly Cash Flow Summary table |
| 7 | `DT_Finance_Open_Items` | (none) | Hidden, drill-through | Which invoices make up this customer's open balance? | Back button, AR Outstanding card, Selected Customer card, Open Invoices table |

---

## 2. Task — Load Tables, Relationships and Helper Tables

| Field | Value |
|---|---|
| Owner | Finance lead |
| Consumes | `DF_DW` `rpt.vw_dim_*` and `rpt.vw_fact_*` views |
| Produces | 12 dimensions, 11 facts, 2 helper tables, 48 relationships |

### 2.1 Tables Loaded

Load each view with **Get data → SQL Server → DF_DW**, tick the view, click **OK** (not Load) and rename the query to the name below. Load tables page by page, not all at once (§2.6).

| Group | Model Table | Source View | Rows | Loaded For |
|---|---|---|---|---|
| Dimension | `dim_date` | `rpt.vw_dim_date` | 4,383 | All pages |
| Dimension | `dim_item` | `rpt.vw_dim_item` | | Pages 1–2 |
| Dimension | `dim_customer` | `rpt.vw_dim_customer` | | Pages 1, 2, 5, 6, 7 |
| Dimension | `dim_geography` | `rpt.vw_dim_geography` | | Pages 1–2, 5–6 |
| Dimension | `dim_order_profile` | `rpt.vw_dim_order_profile` | | Page 1 (`Is Company Scope`) |
| Dimension | `dim_location` | `rpt.vw_dim_location` | | Pages 1, 4 |
| Dimension | `dim_supplier` | `rpt.vw_dim_supplier` | | Pages 4–6 |
| Dimension | `dim_purchase_profile` | `rpt.vw_dim_purchase_profile` | | Pages 3–4 |
| Dimension | `dim_department` | `rpt.vw_dim_department` | | Pages 3–4 |
| Dimension | `dim_expense_category` | `rpt.vw_dim_expense_category` | | Page 3 |
| Dimension | `dim_budget_type` | `rpt.vw_dim_budget_type` | 3 | Page 4 |
| Dimension | `dim_ageing_bucket` | `rpt.vw_dim_ageing_bucket` | 6 | Page 5 |
| Fact | `fact_sales_order_line` | `rpt.vw_fact_sales_order_line` | | Pages 1–2 |
| Fact | `fact_shipment` | `rpt.vw_fact_shipment` | | Pages 1, 3 |
| Fact | `fact_purchase_order` | `rpt.vw_fact_purchase_order` | 8,853 | Pages 1, 3 |
| Fact | `fact_stock_transfer` | `rpt.vw_fact_stock_transfer` | | Pages 1, 3 |
| Fact | `fact_operating_expense` | `rpt.vw_fact_operating_expense` | | Pages 1, 3, 4, 6 |
| Fact | `fact_budget` | `rpt.vw_fact_budget` | 840 | Page 4 |
| Fact | `fact_supplier_invoice_line` | `rpt.vw_fact_supplier_invoice_line` | 11,308 | Pages 4, 6 |
| Fact | `fact_procure_to_pay` | `rpt.vw_fact_procure_to_pay` | 9,988 | Page 4 |
| Fact | `fact_open_item_monthly` | `rpt.vw_fact_open_item_monthly` | 105,388 | Pages 5–7 |
| Fact | `fact_customer_receipt` | `rpt.vw_fact_customer_receipt` | 218,598 | Page 6 |
| Fact | `fact_supplier_payment` | `rpt.vw_fact_supplier_payment` | 10,286 | Page 6 |

Not loaded: `fact_inventory_movement`, `dim_movement_type` and `dim_ship_mode`. `fact_shipment[ship_mode_key]` stays unlinked.

### 2.2 Relationships

All relationships are **many-to-one, single direction**, from the fact's `*_key` column to the dimension's key. Link date roles on the integer **`*_date_key`** column, never on a date column: linking `fact_purchase_order[po_date]` to `dim_date[date_key]` made `[PO Expedite Cost]` blank until it was fixed to `po_date_key`. There are no dimension-to-dimension relationships.

| Fact | Active relationships | Inactive (use with `USERELATIONSHIP`) |
|---|---|---|
| `fact_sales_order_line` | `ship_date_key` → `dim_date`, `item_key`, `customer_key`, `geography_key`, `ship_from_location_key` → `dim_location`, `order_profile_key` | `order_date_key` → `dim_date` |
| `fact_shipment` | `ship_date_key` → `dim_date`, `customer_key`, `geography_key`, `ship_from_location_key` → `dim_location`, `order_profile_key` | `order_date_key` → `dim_date` |
| `fact_purchase_order` | `po_date_key` → `dim_date`, `supplier_key`, `location_key`, `purchase_profile_key` | `expected_date_key` → `dim_date` |
| `fact_stock_transfer` | `ship_date_key` → `dim_date`, `item_key`, `to_location_key` → `dim_location` | `receipt_date_key` → `dim_date`, `from_location_key` → `dim_location` |
| `fact_operating_expense` | `expense_date_key` → `dim_date`, `department_key`, `expense_category_key` | |
| `fact_budget` | `budget_date_key` → `dim_date`, `department_key`, `budget_type_key` | |
| `fact_supplier_invoice_line` | `invoice_date_key` → `dim_date`, `supplier_key`, `item_key`, `location_key` | |
| `fact_procure_to_pay` | `po_date_key` → `dim_date`, `supplier_key`, `item_key`, `location_key`, `purchase_profile_key` | |
| `fact_open_item_monthly` | `month_end_date_key` → `dim_date`, `customer_key`, `supplier_key`, `geography_key`, `ageing_bucket_key` | |
| `fact_customer_receipt` | `receipt_date_key` → `dim_date`, `customer_key`, `geography_key` | |
| `fact_supplier_payment` | `payment_date_key` → `dim_date`, `supplier_key` | |

That is 48 relationships: 43 active and 5 inactive. `ship_mode_key` is left unlinked because `dim_ship_mode` is not loaded.

### 2.3 Helper Tables and Column Settings

Create each helper table with **Modeling → New table**.

```dax
// Row counts at refresh time. Calculated tables are not subject to RLS, so [Is Company Scope]
// compares them with the rows visible now to detect a Region_Manager or Location_Manager role.
model_constants =
ROW (
    "Geography Rows", COUNTROWS ( dim_geography ),
    "Location Rows",  COUNTROWS ( dim_location )
)

// Rows of the P&L waterfall and P&L matrix
ref_pl_bridge =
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

| Setting | Where | Why |
|---|---|---|
| **Mark as date table**: `dim_date`, date column `full_date` | Table view → Table tools | Time-intelligence functions (`SAMEPERIODLASTYEAR`, `DATESINPERIOD`) work correctly when relationships use the integer `date_key` |
| `ref_pl_bridge[Line Item]` sort by `Sort Order` | Table view → Column tools → Sort by column | Waterfall and matrix rows in P&L order |
| `dim_ageing_bucket[bucket_name]` sort by `sort_order` | Same | Buckets in order Current → 90+ Days |
| `dim_date[month_name]` sort by `month` | Same | Month slicer January → December |
| Hide `model_constants` and `[_Selected Month End Key]` | Right-click → Hide in report view | Helpers, not for report users |

### 2.4 Report Filter

Add the report-level filter `dim_date[is_operating_period] = "2010-2019 Operating"` (team decision D2) in **Filters on all pages**. Its only other value is `"Boundary Date"` (`2009` and `2020`).

`dim_date` runs to `2020-12-31`, but the last open-item month end is `2019-12-31` (`20191231`). The AR/AP measures in §3.4 take the end key from the fact's own data, so they work even if the filter is removed.

### 2.5 Measure Table

`Measures_Finance` is a table with no data rows that holds every finance measure. Create it with **Home → Enter data**, name it `Measures_Finance`, load it, move the measures in with **Measure tools → Home table**, and delete its placeholder column. Group measures with **Model view → select measure → Properties → Display folder**.

### 2.6 Loading on a Low-Memory PC

Refreshing about 20 queries at once on an 8 GB PC failed with *"There is insufficient system memory in resource pool 'default'"* and left SQL Server unable to accept logins. Settings that fixed it:

| Setting | Value |
|---|---|
| File → Options → Current file → Data Load → Parallel loading of tables | **One (disable parallel loading)** |
| File → Options → Current file → Data Load → Allow data previews to download in the background | Off |
| File → Options → Global → Data Load → Maximum number of simultaneous evaluations | **2** |

If a load fails part-way, every table is marked as pending, and the next **Apply changes** reloads all of them once. If SQL Server stops answering (*Connection Timeout Expired … pre-login handshake*), save and close Power BI, restart the **SQL Server (MSSQLSERVER)** service, then reopen.

### 2.7 Verification

a. `ref_pl_bridge` has 7 rows sorted `1` to `7`.

b. `dim_date` shows the date-table icon in the Data pane.

c. The report filter in §2.4 is on, and date axes start at `2010` and end at `2019`.

---

## 3. Task — Create Finance DAX Measures (`Measures_Finance`)

| Field | Value |
|---|---|
| Owner | Finance lead |
| Consumes | Tables in §2.1 |
| Produces | 47 measures in 5 display folders (rename the folders in your file to match, or update this table) |

### 3.1 Display Folder: `01 Revenue & Margin`

```dax
// KPI-FIN-01: Revenue recognised at shipment (excludes canceled and fraud lines)
Revenue =
CALCULATE (
    SUM ( fact_sales_order_line[net_amount] ),
    fact_sales_order_line[is_revenue_recognised] = TRUE ()
)

// KPI-FIN-02: COGS at moving weighted average cost. cogs_amount comes from each line's
// SALES_SHIPMENT ledger movements (sql/dw/05), so Revenue and COGS share one filter context.
COGS =
CALCULATE (
    SUM ( fact_sales_order_line[cogs_amount] ),
    fact_sales_order_line[is_revenue_recognised] = TRUE ()
)

// KPI-FIN-03
Gross Profit =
[Revenue] - [COGS]

// KPI-FIN-04
Gross Margin % =
DIVIDE ( [Gross Profit], [Revenue] )
```

### 3.2 Display Folder: `02 Costs & Net Profit`

```dax
// KPI-FIN-05
Operating Expenses =
SUM ( fact_operating_expense[expense_amount] )

// Share of all OpEx in the selected period (all departments and expense categories)
% of Total OpEx =
DIVIDE (
    [Operating Expenses],
    CALCULATE (
        [Operating Expenses],
        REMOVEFILTERS ( dim_department ),
        REMOVEFILTERS ( dim_expense_category )
    )
)

// Needs dim_date marked as a date table (§2.3)
OpEx YoY % =
VAR _PY = CALCULATE ( [Operating Expenses], SAMEPERIODLASTYEAR ( dim_date[full_date] ) )
RETURN
    DIVIDE ( [Operating Expenses] - _PY, ABS ( _PY ) )

// KPI-FIN-06
Freight Cost =
SUM ( fact_shipment[freight_cost] )

// KPI-FIN-07: PO expedite + plant-to-DC transfer expedite
PO Expedite Cost =
SUM ( fact_purchase_order[expedite_cost] )

Transfer Expedite Cost =
SUM ( fact_stock_transfer[expedite_cost] )

Expedite Cost =
[PO Expedite Cost] + [Transfer Expedite Cost]

// Net Profit mixes facts with different dimensions. OpEx and Expedite are company-level, and
// Freight has no item_key. Subtracting those totals from one region's or category's revenue
// would be wrong, so Net Profit is returned only at company scope (date filters only).
// Supplier, Purchase Profile and Expense Category are in the list because they filter a cost
// but not revenue. dim_ship_mode is not loaded, so it is not in the list.
// The model_constants comparison detects RLS, which ISCROSSFILTERED cannot see.
Is Company Scope =
VAR _RlsGeo =
    CALCULATE ( COUNTROWS ( dim_geography ), REMOVEFILTERS ( dim_geography ) )
        < MAX ( model_constants[Geography Rows] )
VAR _RlsLoc =
    CALCULATE ( COUNTROWS ( dim_location ), REMOVEFILTERS ( dim_location ) )
        < MAX ( model_constants[Location Rows] )
RETURN
    NOT (
        _RlsGeo || _RlsLoc
            || ISCROSSFILTERED ( dim_customer )
            || ISCROSSFILTERED ( dim_geography )
            || ISCROSSFILTERED ( dim_location )
            || ISCROSSFILTERED ( dim_item )
            || ISCROSSFILTERED ( dim_order_profile )
            || ISCROSSFILTERED ( dim_department )
            || ISCROSSFILTERED ( dim_supplier )
            || ISCROSSFILTERED ( dim_purchase_profile )
            || ISCROSSFILTERED ( dim_expense_category )
    )

// KPI-FIN-08: Net Profit (no GL; company scope only, BLANK otherwise)
Net Profit =
IF (
    [Is Company Scope],
    [Revenue] - [COGS] - [Freight Cost] - [Expedite Cost] - [Operating Expenses]
)

Net Profit Margin % =
DIVIDE ( [Net Profit], [Revenue] )

// Profit that can be sliced: Revenue - COGS - Freight. Freight cannot be split by item,
// so BLANK when an item or category filter is active.
Contribution Margin =
IF (
    NOT ISCROSSFILTERED ( dim_item ),
    [Gross Profit] - [Freight Cost]
)

// Signed amounts for the waterfall steps. The waterfall's built-in Total bar is Net Profit.
// Company-level steps are BLANK below company scope.
P&L Waterfall Amount =
VAR _Item = SELECTEDVALUE ( ref_pl_bridge[Line Item] )
VAR _Company = [Is Company Scope]
RETURN
    SWITCH (
        _Item,
        "Revenue",            [Revenue],
        "COGS",               -[COGS],
        "Freight Cost",       IF ( NOT ISCROSSFILTERED ( dim_item ), -[Freight Cost] ),
        "Expedite Cost",      IF ( _Company, -[Expedite Cost] ),
        "Operating Expenses", IF ( _Company, -[Operating Expenses] ),
        BLANK ()
    )

// Unsigned amounts for the P&L Statement matrix (all 7 rows)
P&L Matrix Value =
VAR _Item = SELECTEDVALUE ( ref_pl_bridge[Line Item] )
VAR _Company = [Is Company Scope]
RETURN
    SWITCH (
        _Item,
        "Revenue",            [Revenue],
        "COGS",               [COGS],
        "Gross Profit",       [Gross Profit],
        "Freight Cost",       IF ( NOT ISCROSSFILTERED ( dim_item ), [Freight Cost] ),
        "Expedite Cost",      IF ( _Company, [Expedite Cost] ),
        "Operating Expenses", IF ( _Company, [Operating Expenses] ),
        "Net Profit",         [Net Profit]
    )
```

### 3.3 Display Folder: `03 Budget & Variance`

```dax
// KPI-FIN-09: Operating Budget vs Actual
Operating Budget =
CALCULATE ( SUM ( fact_budget[budget_amount] ), dim_budget_type[budget_type] = "OPERATING" )

// Positive = under budget (favorable)
Operating Variance $ =
[Operating Budget] - [Operating Expenses]

Operating Variance % =
DIVIDE ( [Operating Variance $], [Operating Budget] )

// KPI-FIN-10
Purchasing Budget =
CALCULATE ( SUM ( fact_budget[budget_amount] ), dim_budget_type[budget_type] = "PURCHASING" )

// KPI-PRO-01, team decision D1: excludes duplicate (-DUP) invoices. Owned by the Procurement
// dashboard (03 plan §3.1); kept here until that dashboard has its own measure table, then moved
// with Measure tools → Home table.
Total Procurement Spend =
CALCULATE (
    SUM ( fact_supplier_invoice_line[line_amount] ),
    fact_supplier_invoice_line[is_duplicate_invoice] = FALSE ()
)

// KPI-FIN-11: committed value of open POs
Committed Spending =
CALCULATE ( SUM ( fact_procure_to_pay[committed_value] ), dim_purchase_profile[is_open] = TRUE () )

Purchasing Actual + Committed =
[Total Procurement Spend] + [Committed Spending]

Purchasing Remaining Budget =
[Purchasing Budget] - [Purchasing Actual + Committed]

Purchasing Utilization % =
DIVIDE ( [Purchasing Actual + Committed], [Purchasing Budget] )
```

### 3.4 Display Folder: `04 AR AP Ageing`

```dax
// Helper (hidden): latest month end that has open items inside the current date filter.
// The key comes from the fact's own data, not from dim_date, so it never lands on an empty
// 2020 month. ALLEXCEPT keeps only the dim_date filters, so a bucket, customer or supplier
// filter cannot move the snapshot to an earlier month.
_Selected Month End Key =
CALCULATE (
    MAX ( fact_open_item_monthly[month_end_date_key] ),
    ALLEXCEPT ( fact_open_item_monthly, dim_date )
)

// KPI-FIN-13: AR balance at the selected month end (semi-additive: never summed across months)
AR Outstanding =
VAR _EndKey = [_Selected Month End Key]
RETURN
    CALCULATE (
        SUM ( fact_open_item_monthly[open_amount] ),
        fact_open_item_monthly[item_class] = "AR",
        dim_date[date_key] = _EndKey
    )

// KPI-FIN-12: AP balance at the selected month end
AP Outstanding =
VAR _EndKey = [_Selected Month End Key]
RETURN
    CALCULATE (
        SUM ( fact_open_item_monthly[open_amount] ),
        fact_open_item_monthly[item_class] = "AP",
        dim_date[date_key] = _EndKey
    )

// Anything past due. In practice only the 1-30 Days bucket: no item is ever more than 30 days late.
AR Overdue =
CALCULATE ( [AR Outstanding], dim_ageing_bucket[min_days_past_due] > 0 )

AP Overdue =
CALCULATE ( [AP Outstanding], dim_ageing_bucket[min_days_past_due] > 0 )

AR Overdue % =
DIVIDE ( [AR Overdue], [AR Outstanding] )

AP Overdue % =
DIVIDE ( [AP Overdue], [AP Outstanding] )

AR Ageing Share % =
DIVIDE ( [AR Outstanding], CALCULATE ( [AR Outstanding], ALL ( dim_ageing_bucket ) ) )

AP Ageing Share % =
DIVIDE ( [AP Outstanding], CALCULATE ( [AP Outstanding], ALL ( dim_ageing_bucket ) ) )

// Drill-through table: one row per invoice at the selected month end
// (the fact holds one row per invoice per month)
Open Item Amount =
VAR _EndKey = [_Selected Month End Key]
RETURN
    CALCULATE ( SUM ( fact_open_item_monthly[open_amount] ), dim_date[date_key] = _EndKey )

Open Item Days Past Due =
VAR _EndKey = [_Selected Month End Key]
RETURN
    CALCULATE ( MAX ( fact_open_item_monthly[days_past_due] ), dim_date[date_key] = _EndKey )

// Drill-through card. The new Card visual lists every code when given the column itself.
Selected Customer =
SELECTEDVALUE ( dim_customer[customer_code], "All customers" )

// Page 5 label: tells the reader which month end the balances are for
As Of Date Label =
VAR _Key = [_Selected Month End Key]
RETURN
    "Balances as of "
        & FORMAT ( LOOKUPVALUE ( dim_date[full_date], dim_date[date_key], _Key ), "dd MMM yyyy" )
```

### 3.5 Display Folder: `05 Cash Flow & Cycle`

```dax
// KPI-FIN-15
Monthly Cash Received =
SUM ( fact_customer_receipt[receipt_amount] )

// KPI-FIN-14: supplier payments + OpEx (paid on the day it is booked)
Monthly Cash Paid =
SUM ( fact_supplier_payment[payment_amount] ) + [Operating Expenses]

Net Cash Flow =
[Monthly Cash Received] - [Monthly Cash Paid]

Cumulative Net Cash Flow =
CALCULATE (
    [Net Cash Flow],
    FILTER (
        ALLSELECTED ( dim_date[full_date] ),
        dim_date[full_date] <= MAX ( dim_date[full_date] )
    )
)

Avg Days to Collect (Customer) =
AVERAGE ( fact_customer_receipt[days_to_pay] )

Avg Days to Pay (Supplier) =
AVERAGE ( fact_supplier_payment[days_to_pay] )

// DSO over the 12 months ending at the AR snapshot month. Credit revenue only: consumers pay at
// order, so their invoices never sit in AR. KEEPFILTERS keeps a segment slicer working.
DSO (Days) =
VAR _EndDate =
    LOOKUPVALUE ( dim_date[full_date], dim_date[date_key], [_Selected Month End Key] )
VAR _R12CreditRev =
    CALCULATE (
        [Revenue],
        KEEPFILTERS ( dim_customer[segment] <> "CONSUMER" ),
        REMOVEFILTERS ( dim_date ),
        DATESINPERIOD ( dim_date[full_date], _EndDate, -12, MONTH )
    )
RETURN
    DIVIDE ( [AR Outstanding], _R12CreditRev ) * 365

// DPO over the 12 months ending at the AP snapshot month (duplicate invoices excluded, D1)
DPO (Days) =
VAR _EndDate =
    LOOKUPVALUE ( dim_date[full_date], dim_date[date_key], [_Selected Month End Key] )
VAR _R12Spend =
    CALCULATE (
        [Total Procurement Spend],
        REMOVEFILTERS ( dim_date ),
        DATESINPERIOD ( dim_date[full_date], _EndDate, -12, MONTH )
    )
RETURN
    DIVIDE ( [AP Outstanding], _R12Spend ) * 365
```

`CONSUMER` receipts show `0` days to pay: consumers pay at order, a few days before the invoice is issued at shipment, and `sql/dw/05` floors `days_to_pay` at `0`. `BUSINESS` and `INSTITUTION` are on 30-day terms.

### 3.6 Number Formats

| Format | Measures |
|---|---|
| Currency, 2 decimals | All money measures |
| Percentage, 2 decimals | Every measure ending in `%` |
| Decimal, 1 decimal | `DSO (Days)`, `DPO (Days)`, `Avg Days to Collect (Customer)`, `Avg Days to Pay (Supplier)` |
| Whole number | `Open Item Days Past Due` |

### 3.7 Verification

a. `[AR Outstanding]` and `[AP Outstanding]` return single month-end balances: with `year = 2019` selected they show December 2019, not a sum of 12 months.

b. Slice by `dim_supplier`, `dim_purchase_profile` or `dim_expense_category`: `[Net Profit]` goes BLANK.

c. Turn the report filter off on a test page: `[AR Outstanding]`, `[AP Outstanding]`, `[DSO (Days)]` and `[DPO (Days)]` still show the `2019-12` values in §5.

---

## 4. Visual Layout (As Built)

Copilot drafted most pages. Its template allows **2 cards + 4 visuals** per prompt, so the remaining cards and slicers were added by hand. Check every Copilot visual: it swapped axes, sorted by value instead of date, added unrequested visuals and left out charts on several pages.

### 4.1 Page 1: `P&L Overview`

| # | Visual | Fields | Formatting |
|---|---|---|---|
| a | **6 KPI cards** | `[Revenue]`, `[Operating Expenses]`, `[Net Profit]`, `[COGS]`, `[Gross Profit]`, `[Gross Margin %]` | Titles carry "(2010–2019)" where useful |
| b | **Waterfall** "P&L Bridge: Revenue to Net Profit" | Category: `ref_pl_bridge[Line Item]`; Y-axis: `[P&L Waterfall Amount]`; nothing in Breakdown | Sorted by `Line Item` (Sort by column = `Sort Order`). Increase `#2E7D32`, Decrease `#B91C1C`, Total `#1B365D`. The built-in **Total** bar is Net Profit; Power BI cannot rename it. |
| c | **Line and clustered column** "Revenue, Net Profit and Net Profit Margin % by year" | X-axis: `dim_date[year]`; Columns: `[Revenue]`, `[Net Profit]`; Line: `[Net Profit Margin %]` | |
| d | **Matrix** "P&L Statement by Year" | Rows: `ref_pl_bridge[Line Item]`; Columns: `dim_date[year]`; Values: `[P&L Matrix Value]` | Rows sorted by `Sort Order`; row subtotals off; data bars off |

### 4.2 Page 2: `Margin Drivers`

| # | Visual | Fields | Formatting |
|---|---|---|---|
| a | **Slicers** | `dim_geography[region]`, `dim_customer[segment]` | Dropdown, top right |
| b | **Clustered bar** "Revenue and Gross Profit by Department" | Y-axis: `dim_item[product_department_name]`; X-axis: `[Revenue]`, `[Gross Profit]` | |
| c | **Scatter** "Product Profitability" | X-axis: `[Revenue]`; Y-axis: `[Gross Margin %]`; Values: `dim_item` products; Legend: `product_department_name` | |
| d | **Line** "Gross Margin % Trend" | X-axis: `dim_date[year_month]`; Y-axis: `[Gross Margin %]` | X-axis sorted by `year_month` ascending |
| e | **Matrix** "Gross Margin % Heatmap: Department × Year" | Rows: `product_department_name → category_name`; Columns: `dim_date[year]`; Values: `[Gross Margin %]` | Data bars off. Background gradient `#FEE2E2` (lowest) → `#FFFFFF` (middle) → `#DCFCE7` (highest) |

### 4.3 Page 3: `Costs & OpEx`

| # | Visual | Fields | Formatting |
|---|---|---|---|
| a | **Year slicer** | `dim_date[year]` | Dropdown, top right |
| b | **4 KPI cards** | `[Operating Expenses]`, `[Freight Cost]`, `[PO Expedite Cost]`, `[Transfer Expedite Cost]` | |
| c | **Stacked column** "OpEx by Category" | X-axis: `dim_date[year]`; Y-axis: `[Operating Expenses]`; Legend: `dim_expense_category[expense_category]` | |
| d | **Bar** "OpEx by Department" | Y-axis: `dim_department[department_name]`; X-axis: `[Operating Expenses]` | |
| e | **Line** "Freight Cost vs Expedite Cost" | X-axis: `dim_date[year_month]`; Y-axis: `[Freight Cost]`, `[Expedite Cost]` | |
| f | **Matrix** "OpEx by Department: Growth & Share" | Rows: `department_name → expense_category`; Values: `[Operating Expenses]`, `[OpEx YoY %]`, `[% of Total OpEx]` | Data bars off |

### 4.4 Page 4: `Budget vs Actual`

| # | Visual | Fields | Formatting |
|---|---|---|---|
| a | **4 KPI cards** | `[Operating Budget]`, `[Operating Expenses]`, `[Operating Variance %]`, `[Purchasing Utilization %]` | |
| b | **Clustered bar** "Operating Budget vs Actual by Department" | Y-axis: `dim_department[department_name]`; X-axis: `[Operating Budget]`, `[Operating Expenses]` | |
| c | **Line and stacked column** "Purchasing Budget vs Spend + Commitments" | X-axis: `dim_date[year]`; Columns: `[Total Procurement Spend]`, `[Committed Spending]`; Line: `[Purchasing Budget]` | Committed Spending appears mainly in 2019 (open POs) |
| d | **Line** "Operating Variance % and Purchasing Utilization % Trend" | X-axis: `dim_date[year]`; Y-axis: `[Purchasing Utilization %]`; Secondary Y-axis: `[Operating Variance %]` | Analytics → Y-axis constant line at `1` (100%) |
| e | **Table** "Department Budget Variance Scorecard" | `department_name`, `[Operating Budget]`, `[Operating Expenses]`, `[Operating Variance $]`, `[Operating Variance %]` | |

The year axis replaces the draft's `year_month`: 120 monthly points were too crowded.

### 4.5 Page 5: `AR AP Ageing`

| # | Visual | Fields | Formatting |
|---|---|---|---|
| a | **Year slicer** (left column, top) | `dim_date[year]` | Dropdown, single select, header **Year** |
| b | **Month slicer** (left column, rest of height) | `dim_date[month_name]` | Tile style, single select, one tile per row, header **Month** |
| c | **4 KPI cards** | `[AR Outstanding]`, `[AR Overdue]`, `[AP Outstanding]`, `[AP Overdue]` | |
| d | **As-of card** | `[As Of Date Label]` | Under the header; no title or background |
| e | **Stacked column** "AR Ageing by Customer Segment" | X-axis: `dim_ageing_bucket[bucket_name]`; Y-axis: `[AR Outstanding]`; Legend: `dim_customer[segment]` | X-axis: **Show items with no data**; visual filter excludes `Unknown` |
| f | **Column** "AP Ageing" | X-axis: `bucket_name`; Y-axis: `[AP Outstanding]` | Same as e |
| g | **Line** "Monthly Overdue Trend" | X-axis: `dim_date[year_month]`; Y-axis: `[AR Overdue]`, `[AP Overdue]` | **Edit interactions**: both slicers set to **None** on this chart, so it always shows the full history |
| h | **Table** "Top 10 Customers by Overdue Balance" | `customer_code`, `segment`, `region`, `[AR Outstanding]`, `[AR Overdue]`, `[AR Overdue %]` | Visual filter: `customer_code` **Top N 10 by `[AR Overdue]`**. Drill-through source for page 7. |

How the slicers pick the balance date (`[_Selected Month End Key]`):

| Year | Month | Balances as of |
|---|---|---|
| none | none | 31 Dec 2019 |
| none | February | 28 Feb 2019 (latest February) |
| 2016 | none | 31 Dec 2016 |
| 2016 | February | 29 Feb 2016 |

Clear a slicer with the eraser icon, which shows only when the slicer header is on. `dim_customer` has no name column, so customers are identified by `customer_code`. `CONSUMER` never appears in AR because consumers pay at order.

**Ageing note:** only two buckets ever hold rows. AR has `82,300` rows in `Current` and `6,023` in `1-30 Days`; AP has `16,827` and `238`. `31-60 Days`, `61-90 Days` and `90+ Days` are always empty, which shows that nothing is seriously overdue.

### 4.6 Page 6: `Cash Flow`

| # | Visual | Fields | Formatting |
|---|---|---|---|
| a | **5 KPI cards** | `[Monthly Cash Received]` (title "Cash Received"), `[Monthly Cash Paid]` (title "Cash Paid"), `[Net Cash Flow]`, `[DSO (Days)]`, `[DPO (Days)]` | |
| b | **Line and clustered column** "Cash In vs Cash Out with Cumulative Net Cash" | X-axis: `dim_date[year]`; Columns: `[Monthly Cash Received]`, `[Monthly Cash Paid]`; Line: `[Cumulative Net Cash Flow]` | Axis sorted by year ascending |
| c | **Line** "Working Capital Cycle: DSO vs DPO" | X-axis: `dim_date[year_month]`; Y-axis: `[DSO (Days)]`, `[DPO (Days)]` | Axis sorted by `year_month` ascending. Visual filter `dim_date[year] >= 2011`: in 2010 the 12-month window is incomplete and the ratios spike to about 350 days. |
| d | **Clustered bar** "Average Days to Collect by Customer Segment" | Y-axis: `dim_customer[segment]`; X-axis: `[Avg Days to Collect (Customer)]` | `CONSUMER` ≈ 0, `BUSINESS` / `INSTITUTION` ≈ 32 |
| e | **Table** "Yearly Cash Flow Summary" | `dim_date[year]`, `[Monthly Cash Received]`, `[Monthly Cash Paid]`, `[Net Cash Flow]`, `[Avg Days to Collect (Customer)]`, `[Avg Days to Pay (Supplier)]` | Sorted by year ascending |

### 4.7 Page 7: `DT_Finance_Open_Items` (hidden)

| # | Item | Setting |
|---|---|---|
| a | Drill-through field | `dim_customer[customer_code]`; **Keep all filters** on (carries the page 5 Year and Month selection) |
| b | Page filter | `fact_open_item_monthly[item_class]` = `AR` |
| c | Back button | Added automatically; Ctrl+click in Desktop |
| d | Cards | `[AR Outstanding]`, `[Selected Customer]` |
| e | Table "Open Invoices for Selected Customer" | `fact_open_item_monthly[invoice_id]` (**Don't summarize**), `dim_ageing_bucket[bucket_name]`, `[Open Item Days Past Due]`, `[Open Item Amount]`; sorted by amount descending |

Use: on page 5, right-click a customer in the Top 10 table → **Drill through → DT_Finance_Open_Items**. Example: `C0060607` shows invoice `216664`, `1-30 Days`, 6 days past due, `21,667.48`.

---

## 5. Verification & SQL Tie-Out

All values below were checked in Power BI against `DF_DW` and match. Default context: report filter on, no slicers.

| # | Check | Context | Expected |
|---|---|---|---|
| a | `[Revenue]` | All years | `452,295,941.34` |
| b | `[COGS]` / `[Gross Profit]` / `[Gross Margin %]` | All years | `274,860,609.80` / `177,435,331.54` / `39.23%` |
| c | `[Operating Expenses]` / `[Freight Cost]` | All years | `52,830,600.04` / `45,710,179.92` |
| d | `[PO Expedite Cost]` / `[Transfer Expedite Cost]` / `[Expedite Cost]` | All years | `1,005,972.13` / `748,352.85` / `1,754,324.98` |
| e | `[Net Profit]` | All years; 2019 | `77,140,226.60`; `9,520,076.56` |
| f | `[Operating Budget]` / `[Operating Variance $]` / `[Operating Variance %]` | All years | `52,366,628.85` / `-463,971.19` / `-0.89%` |
| g | `[Purchasing Budget]` / `[Total Procurement Spend]` | All years | `242,597,154.61` / `243,917,186.29` |
| h | `[Committed Spending]` / `[Purchasing Utilization %]` | All open POs; all years | `2,577,982.66` / `101.61%` |
| i | `[AR Outstanding]` / `[AR Overdue]` | 2019-12 | `4,768,797.23` / `295,150.54` (`6.19%`) |
| j | `[AP Outstanding]` / `[AP Overdue]` | 2019-12 | `4,449,370.66` / `4,500.06` |
| k | `[Monthly Cash Received]` / `[Monthly Cash Paid]` / `[Net Cash Flow]` | All years | `447,527,144.11` / `293,422,738.01` / `154,104,406.10` |
| l | `[Avg Days to Collect (Customer)]` / `[Avg Days to Pay (Supplier)]` | All years | `12.14` / `49.80` |
| m | `[DSO (Days)]` / `[DPO (Days)]` | 2019-12 | `31.9` / `51.4` |

SQL for the main checks (run in `DF_DW`):

```sql
-- a. Revenue
SELECT SUM(net_amount) FROM rpt.vw_fact_sales_order_line WHERE is_revenue_recognised = 1;

-- g. Supplier spend (D1: excludes duplicates). sql/dw/09 includes them (245,041,508.63).
SELECT SUM(line_amount) FROM rpt.vw_fact_supplier_invoice_line WHERE is_duplicate_invoice = 0;

-- h. Committed spending
SELECT SUM(p.committed_value)
FROM rpt.vw_fact_procure_to_pay p
JOIN rpt.vw_dim_purchase_profile pp ON pp.purchase_profile_key = p.purchase_profile_key
WHERE pp.is_open = 1;

-- i, j. AR and AP at 2019-12
SELECT item_class, SUM(open_amount) AS total,
       SUM(CASE WHEN days_past_due > 0 THEN open_amount END) AS overdue
FROM rpt.vw_fact_open_item_monthly
WHERE month_end_date_key = 20191231
GROUP BY item_class;

-- f, g. Budgets inside the operating period
SELECT bt.budget_type, SUM(b.budget_amount)
FROM rpt.vw_fact_budget b
JOIN rpt.vw_dim_budget_type bt ON bt.budget_type_key = b.budget_type_key
JOIN rpt.vw_dim_date d ON d.date_key = b.budget_date_key
WHERE d.is_operating_period = '2010-2019 Operating'
GROUP BY bt.budget_type;
```

---

## 6. Design System

| Element | Setting |
|---|---|
| Theme file | [DataForge_theme.json](DataForge_theme.json): **View → Themes → Browse for themes** |
| Colors | Navy `#1B365D` (main), gold `#F2A93B` (accent), teal `#008080` (third series), grey `#6C7A89` (reference lines). Green `#2E7D32` and red `#B91C1C` only for good and bad values. |
| Fonts | Segoe UI Semibold for titles, Segoe UI for labels, DIN for KPI numbers. Header text box: Segoe UI Bold, 32, centered. |
| Visual containers | White background, light border `#E2E8F0`, radius 10, soft shadow, page background `#EEF1F5` |
| Tables and matrices | Navy header with white text, light striped rows, grey total row. **Turn data bars off**: they take the theme's navy and hide the numbers. |
| Page header | Text box across the top of every page with the page name |

The theme sets defaults only. Settings Copilot saved on a visual (fonts, subtitles, data bars) override it; use **Format → Reset to default** on that visual, or fix one and copy it with **Format painter**.

---

## 7. Not Built Yet (Backlog)

| Item | From the first draft | Notes |
|---|---|---|
| What-If parameter `P_Discount_Shift` (−5% to +5%, step 0.5%) with `Gross Sales`, `Total Discounts`, `Discount Rate %`, `Simulated Revenue`, `Simulated Gross Profit`, `Simulated Gross Margin %` | Page 2 | `Simulated Revenue = [Revenue] - ( [Gross Sales] * P_Discount_Shift[P_Discount_Shift Value] )`, using `fact_sales_order_line[gross_amount]` and `[discount_amount]` |
| Field parameter `FP_Fin_Dimension` (product department, category, segment, region, state, payment type) | Page 2 | Drives the bar chart axis |
| Calculation group `CG Time Intelligence` (Current, PY, YoY Abs, YoY %, YTD) | Page 1 matrix and card YoY labels | Shared with the Executive dashboard |
| Tooltip page `TT_Finance_Dept` (320 × 240: budget, actual, committed, variance) | Page 3 department bar | |
| AP drill-through on `dim_supplier[supplier_code]` and a Top 10 Suppliers table | Pages 5 and 7 | Only the AR path is built |
| `COGS (Ledger)` reconciliation measure | §3.1 | Needs `fact_inventory_movement` and `dim_movement_type` |
| `Freight % of Revenue`, `Contribution Margin %` | §3.2 | |
| Conditional colors: budget bars over/under, variance status icons, Net Cash Flow card green/red, ageing color ramp | Pages 4–6 | |
| Month Start date column for cleaner monthly axes | Pages 2, 3, 5, 6 | `Month Start = DATE ( dim_date[year], dim_date[month], 1 )`, continuous X-axis |
| RLS roles (`Region_Manager`, `Location_Manager`) | Model | `[Is Company Scope]` already detects them |

---

## 8. Differences From the First Draft

| Area | First draft | As built |
|---|---|---|
| Table names | `'Fact Sales Order Line'`, `'Dim Date'`, ... | `fact_sales_order_line`, `dim_date`, ... (snake_case) |
| Helper tables | `'Ref P&L Bridge'`, `'Model Constants'` | `ref_pl_bridge`, `model_constants` |
| Measure table | `_Measures_Finance` | `Measures_Finance` |
| Page names | `Fin 01 - P&L Overview` ... `Fin 06 - Cash Flow` | `P&L Overview`, `Margin Drivers`, `Costs & OpEx`, `Budget vs Actual`, `AR AP Ageing`, `Cash Flow` |
| `[Total Procurement Spend]` | Referenced from `_Measures_Procurement` | Defined in `Measures_Finance` until the Procurement measure table exists |
| `[Is Company Scope]` | Includes `'Dim Ship Mode'` | `dim_ship_mode` not loaded, so removed |
| New measures | | `AR Overdue %`, `AP Overdue %`, `Open Item Amount`, `Open Item Days Past Due`, `Selected Customer`, `As Of Date Label` |
| P&L matrix columns | `CG Time Intelligence` | `dim_date[year]` |
| Page 2 | What-If slider, field-parameter bar, SKU scatter, simulated margin line | Region and Segment slicers, department bar, product scatter, actual margin line |
| Page 4 axes | `year_month` | `year` |
| Page 5 | Bookmark AR/AP toggle, `year_month` dropdown, AR and AP Top 10 | Year dropdown + Month tile slicer column, AR Top 10 only, As-of label |
| Page 6 | 4 cards, drill-down hierarchy axis | 5 cards (DPO added), year axis, DSO/DPO from 2011 |
| Tooltip page | `TT_Finance_Dept` | Not built (§7) |
