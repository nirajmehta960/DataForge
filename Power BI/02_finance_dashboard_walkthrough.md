# Financial Performance Dashboard: Page-by-Page Walkthrough

**Purpose:**

a. Explain each of the six visible pages of the finance dashboard (`P&L Overview`, `Margin Drivers`, `Costs & Operating Expenses`, `Budget vs Actual`, `AR AP Ageing`, `Cash Flow`): the business question the page answers, every chart on the page, the fact and dimension tables behind each chart, and what each chart shows in plain words.

b. State the outcome each page shows for the 2010 to 2019 operating period, with the figures read from the built report.

c. Record three reconciliations that tie the pages to each other, so a reviewer can confirm the numbers are consistent without opening SQL.

d. List the differences between the built report and [02_finance_dashboard_plan.md](02_finance_dashboard_plan.md), with a suggested fix for each.

e. For every chart, give the chart type, what is on each axis, and why that chart was chosen, plus short notes on what to say when presenting each page (subsections 3.3 to 8.5).

f. Describe the data behind the dashboard (section 11), how the data was prepared and checked before it reached Power BI (section 12), and the issues met while building the report, with how each was solved (section 13).

Part of the [Power BI Master Plan](README.md). Every section is reference; nothing here requires action except the suggested fixes in section 10.

| # | Metadata | Value |
|---|---|---|
| a | Owner role | Finance lead (reviewer: supply chain lead for the freight, expedite and inventory items) |
| b | Source plan | [02_finance_dashboard_plan.md](02_finance_dashboard_plan.md) |
| c | Period shown | 2010 to 2019, set by the report filter `dim_date[is_operating_period] = "2010-2019 Operating"` |
| d | Measure table | `Measures_Finance` |
| e | Amounts | US dollars. `M` means millions and `K` means thousands. |

---

## Table of Contents

- [1. Terms and tables used on the dashboard](#1-terms-and-tables-used-on-the-dashboard)
  - [1.1 How the data is organised](#11-how-the-data-is-organised)
  - [1.2 Fact tables used by the finance dashboard](#12-fact-tables-used-by-the-finance-dashboard)
  - [1.3 Dimension tables used by the finance dashboard](#13-dimension-tables-used-by-the-finance-dashboard)
  - [1.4 Helper table](#14-helper-table)
  - [1.5 Terms](#15-terms)
- [2. Headline story across the six pages](#2-headline-story-across-the-six-pages)
- [3. Page 1: Profit & Loss Overview](#3-page-1-profit--loss-overview)
  - [3.1 Visuals on the page](#31-visuals-on-the-page)
  - [3.2 Outcome](#32-outcome)
  - [3.3 How each chart is built, and why that chart](#33-how-each-chart-is-built-and-why-that-chart)
  - [3.4 What to say when presenting](#34-what-to-say-when-presenting)
- [4. Page 2: Margin Drivers](#4-page-2-margin-drivers)
  - [4.1 Visuals on the page](#41-visuals-on-the-page)
  - [4.2 Outcome](#42-outcome)
  - [4.3 How each chart is built, and why that chart](#43-how-each-chart-is-built-and-why-that-chart)
  - [4.4 What to say when presenting](#44-what-to-say-when-presenting)
- [5. Page 3: Costs & Operating Expenses](#5-page-3-costs--operating-expenses)
  - [5.1 Visuals on the page](#51-visuals-on-the-page)
  - [5.2 Outcome](#52-outcome)
  - [5.3 How each chart is built, and why that chart](#53-how-each-chart-is-built-and-why-that-chart)
  - [5.4 What to say when presenting](#54-what-to-say-when-presenting)
- [6. Page 4: Budget vs Actual](#6-page-4-budget-vs-actual)
  - [6.1 Visuals on the page](#61-visuals-on-the-page)
  - [6.2 Outcome](#62-outcome)
  - [6.3 How each chart is built, and why that chart](#63-how-each-chart-is-built-and-why-that-chart)
  - [6.4 What to say when presenting](#64-what-to-say-when-presenting)
- [7. Page 5: AR AP Ageing](#7-page-5-ar-ap-ageing)
  - [7.1 Visuals on the page](#71-visuals-on-the-page)
  - [7.2 Outcome](#72-outcome)
  - [7.3 How each chart is built, and why that chart](#73-how-each-chart-is-built-and-why-that-chart)
  - [7.4 Drill-through page: open invoices for one customer](#74-drill-through-page-open-invoices-for-one-customer)
  - [7.5 What to say when presenting](#75-what-to-say-when-presenting)
- [8. Page 6: Cash Flow](#8-page-6-cash-flow)
  - [8.1 Visuals on the page](#81-visuals-on-the-page)
  - [8.2 Outcome](#82-outcome)
  - [8.3 How each chart is built, and why that chart](#83-how-each-chart-is-built-and-why-that-chart)
  - [8.4 What to say when presenting](#84-what-to-say-when-presenting)
  - [8.5 Closing the presentation](#85-closing-the-presentation)
- [9. Reconciliations across pages](#9-reconciliations-across-pages)
  - [9.1 Revenue, cash received and closing AR agree exactly](#91-revenue-cash-received-and-closing-ar-agree-exactly)
  - [9.2 Supplier payments include the duplicate invoices](#92-supplier-payments-include-the-duplicate-invoices)
  - [9.3 Net profit bridges to net cash flow](#93-net-profit-bridges-to-net-cash-flow)
- [10. Differences from the dashboard plan, and suggested fixes](#10-differences-from-the-dashboard-plan-and-suggested-fixes)
- [11. The data behind the dashboard](#11-the-data-behind-the-dashboard)
  - [11.1 Where the data comes from](#111-where-the-data-comes-from)
  - [11.2 Dimension tables: size and content](#112-dimension-tables-size-and-content)
  - [11.3 Fact tables: size and grain](#113-fact-tables-size-and-grain)
  - [11.4 How the tables are joined in Power BI](#114-how-the-tables-are-joined-in-power-bi)
- [12. How the data was prepared and checked](#12-how-the-data-was-prepared-and-checked)
  - [12.1 What "cleaning" means in this project](#121-what-cleaning-means-in-this-project)
  - [12.2 Business rules applied in the warehouse load](#122-business-rules-applied-in-the-warehouse-load)
  - [12.3 The planted data-quality issues (for the Phase 4 ETL)](#123-the-planted-data-quality-issues-for-the-phase-4-etl)
  - [12.4 How the numbers were proved correct](#124-how-the-numbers-were-proved-correct)
- [13. Issues faced during the build, and how each was solved](#13-issues-faced-during-the-build-and-how-each-was-solved)
  - [13.1 Data and modelling issues](#131-data-and-modelling-issues)
  - [13.2 Power BI and Copilot issues](#132-power-bi-and-copilot-issues)
  - [13.3 Environment issues (7.9 GB RAM PC, local SQL Server)](#133-environment-issues-79-gb-ram-pc-local-sql-server)
  - [13.4 Data design difficulties](#134-data-design-difficulties)

---

## 1. Terms and tables used on the dashboard

### 1.1 How the data is organised

The dashboard reads a star schema: a set of **fact tables** surrounded by **dimension tables**.

a. A **fact table** records business events and holds the numbers that get added up, such as an order line's sales amount or a payment's amount.

b. A **dimension table** describes the who, what, where and when of each event, such as the product, the customer, the department or the date. Charts use dimension columns to slice and filter the numbers.

c. In Power BI each table keeps the warehouse name in snake_case (`fact_sales_order_line`, `dim_date`) and reads the matching reporting view (`rpt.vw_fact_sales_order_line`). Measures live in the `Measures_Finance` table, in five display folders.

d. Section 11 gives the source systems, row counts and grain of every table; section 12 explains how the data was prepared.

### 1.2 Fact tables used by the finance dashboard

| # | Fact table | One row is | Numbers used on the dashboard |
|---|---|---|---|
| a | `fact_sales_order_line` | One customer order line | Revenue, COGS, gross profit, discounts |
| b | `fact_shipment` | One shipped customer order | Freight cost |
| c | `fact_purchase_order` | One purchase order to a supplier | PO expedite cost |
| d | `fact_stock_transfer` | One stock transfer from a plant to a distribution centre | Transfer expedite cost |
| e | `fact_operating_expense` | One department, month and expense category | Operating expenses |
| f | `fact_budget` | One department, month and budget type | Operating budget and purchasing budget |
| g | `fact_supplier_invoice_line` | One supplier invoice line | Supplier spend (duplicate invoices excluded) |
| h | `fact_procure_to_pay` | One purchase order line, with its receipts and invoices to date | Committed spending (orders placed but not yet invoiced) |
| i | `fact_open_item_monthly` | One unpaid invoice at one month end (`AR` for customers, `AP` for suppliers) | AR and AP outstanding, overdue amounts, ageing, DSO and DPO |
| j | `fact_customer_receipt` | One payment received from a customer | Cash received, days to collect |
| k | `fact_supplier_payment` | One payment made to a supplier | Cash paid to suppliers, days to pay |

### 1.3 Dimension tables used by the finance dashboard

| # | Dimension table | Describes | Columns used on the dashboard |
|---|---|---|---|
| a | `dim_date` | The calendar | `year`, `month_name`, `year_month`, `is_operating_period` |
| b | `dim_item` | Products | `item_name`, `category_name`, `product_department_name` |
| c | `dim_customer` | Customers | `customer_code`, `segment` (`CONSUMER`, `BUSINESS`, `INSTITUTION`), `region` |
| d | `dim_geography` | US states and regions where orders ship | `region` |
| e | `dim_department` | The six internal departments | `department_name` |
| f | `dim_expense_category` | Kinds of operating expense | `expense_category` (`SALARIES`, `RENT`, `UTILITIES`, `OTHER`) |
| g | `dim_budget_type` | Kinds of budget | `budget_type` (`OPERATING`, `PURCHASING`) |
| h | `dim_purchase_profile` | Purchase order status | `is_open` (used to find orders not yet invoiced) |
| i | `dim_ageing_bucket` | How late an unpaid invoice is | `bucket_name` (`Current`, `1-30 Days`, `31-60 Days`, `61-90 Days`, `90+ Days`) |

### 1.4 Helper table

a. `ref_pl_bridge` is a small table built inside Power BI, not loaded from the warehouse. The table lists the income-statement steps (Revenue, COGS, Gross Profit, Freight Cost, Expedite Cost, Operating Expenses, Net Profit) in order, so the waterfall chart and the P&L matrix can show one row per step.

### 1.5 Terms

Every term below appears on at least one page. The measure name in the report is given in brackets.

| # | Term | Meaning |
|---|---|---|
| a | Revenue (`[Revenue]`) | Net sales value of order lines, recognised when the goods ship. Canceled and fraud-flagged orders are excluded. |
| b | COGS (`[COGS]`) | Cost of goods sold: what the sold items cost the company, valued at moving weighted average cost (the average purchase cost of the units on hand, recalculated after every receipt). |
| c | Gross profit and gross margin % | Gross profit is Revenue minus COGS. Gross margin % is gross profit divided by Revenue. |
| d | Freight cost (`[Freight Cost]`) | Outbound shipping cost paid to deliver customer orders. |
| e | Expedite cost (`[Expedite Cost]`) | Extra charges for rushing goods: PO expedite cost (rushing a supplier purchase order) plus transfer expedite cost (rushing a stock transfer from a plant to a distribution centre). |
| f | Operating expenses, OpEx (`[Operating Expenses]`) | Monthly running costs of the six departments: salaries, rent, utilities and other. |
| g | Net profit (`[Net Profit]`) | Revenue minus COGS, freight, expedite and OpEx. Shown only at company level, because OpEx and expedite cost cannot be split by product or region. |
| h | Operating budget and variance | The planned OpEx per department and month. Operating variance is budget minus actual, so a **negative** variance means the department spent **more** than planned (unfavourable). |
| i | Purchasing budget, committed spending and purchasing utilization % | The purchasing budget is the planned supplier spend. Committed spending is the value of purchase orders that are open (ordered but not yet invoiced). Purchasing utilization % is (supplier spend plus committed spending) divided by the purchasing budget; above 100% means over budget. |
| j | AR and AP | Accounts receivable (AR) is money customers owe the company. Accounts payable (AP) is money the company owes suppliers. Both are snapshot balances at a month end, so they are never summed across months (a semi-additive measure). |
| k | Overdue and ageing bucket | An invoice is overdue when its due date has passed. Ageing buckets group open invoices by days past due: `Current`, `1-30 Days`, `31-60 Days`, `61-90 Days`, `90+ Days`. |
| l | DSO and DPO | Days sales outstanding (DSO) is AR divided by the last 12 months of credit revenue, times 365: how many days of sales are waiting to be collected. Days payables outstanding (DPO) is AP divided by the last 12 months of supplier spend, times 365: how many days of purchases are waiting to be paid. |
| m | Customer segments | `CONSUMER` customers pay when they order. `BUSINESS` and `INSTITUTION` customers buy on 30-day credit terms, so only the `BUSINESS` and `INSTITUTION` segments ever hold AR. |

---

## 2. Headline story across the six pages

a. **The company grew but kept less of each dollar.** Revenue grew 51% from 38.96M in 2010 to 58.93M in 2019 (4.7% a year), while net profit margin fell from 21.6% to 16.2%.

b. **Gross margin erosion is the main cause.** Gross margin fell from 42.2% to 38.2% (minus 4.0 points), and every one of the four product departments lost margin in every period. Freight and OpEx each took about another 0.8 to 0.9 points of revenue.

c. **Costs are mostly people and operations.** Salaries are about 71% of OpEx, and Manufacturing plus Warehouse and Inventory are 52% of OpEx.

d. **Spending runs slightly over plan.** OpEx finished 0.89% (463,971.19) over the operating budget, every department was over, and supplier spend plus open commitments used 101.61% of the purchasing budget.

e. **Cash and credit are healthy.** Customers are collected about 20 days faster than suppliers are paid (DSO 31.93 days versus DPO 51.41 days), no invoice is ever more than 30 days past due, and every recognised sale is either collected or still in closing AR (section 9.1).

---

## 3. Page 1: Profit & Loss Overview

**Business question:** What did the company earn, spend and keep as net profit over 2010 to 2019?

### 3.1 Visuals on the page

| # | Chart | Chart type | Fact tables (where the numbers come from) | Dimension tables (how the numbers are sliced) | What the chart shows |
|---|---|---|---|---|---|
| a | Six headline cards | Card | `fact_sales_order_line` (Revenue, COGS, Gross Profit, Gross Margin %); `fact_operating_expense` (OpEx); Net Profit also uses `fact_shipment`, `fact_purchase_order` and `fact_stock_transfer` | `dim_date` | The six ten-year totals at a glance: what came in, what the goods cost, what the company spent and what was left. |
| b | P&L Bridge: Revenue to Net Profit | Waterfall chart | `fact_sales_order_line` (Revenue, COGS), `fact_shipment` (freight), `fact_purchase_order` and `fact_stock_transfer` (expedite), `fact_operating_expense` (OpEx) | `dim_date`; `ref_pl_bridge` (helper table that lists the steps) | Starts with revenue (green) and subtracts each cost (red) to land on net profit (navy). The taller a red bar, the bigger the cost. |
| c | Revenue, Net Profit and Net Profit Margin % by year | Combo chart (columns and a line) | Same facts as the waterfall | `dim_date` (year) | Bars: revenue and net profit each year. Line: the share of revenue kept as profit, so the reader sees whether profit keeps pace with sales. |
| d | Line items by years matrix | Matrix | Same facts as the waterfall | `dim_date` (year); `ref_pl_bridge` (rows) | A small income statement: every line item for every year, with exact figures. |

### 3.2 Outcome

a. **Full-period result:** Revenue 452,295,941.34, COGS 274,860,609.80, gross profit 177,435,331.54 (gross margin 39.23%), freight 45,710,179.92, expedite 1,754,324.98, OpEx 52,830,600.04 and net profit 77,140,226.60 (net margin 17.06%).

b. **Where each revenue dollar goes (waterfall):** COGS takes 60.8 cents, OpEx 11.7 cents, freight 10.1 cents and expedite 0.4 cents, leaving 17.1 cents of net profit. Freight is almost as large as all six departments' OpEx, so freight is a cost lever as important as overhead.

c. **Revenue trend (combo chart):** Revenue dipped 3.5% in 2011, recovered slowly to 2013, then grew every year, with the fastest growth in 2018 and 2019 (about 9.9% each year).

d. **Profitability trend:** Net profit margin fell from 21.6% in 2010 to 18.8% in 2011, then drifted down to a low of 15.6% in 2018 before a small recovery to 16.2% in 2019. Net profit in dollars did not pass the 2010 level (8.43M) until 2019 (9.52M), although revenue was 38% higher by 2018.

e. **Margin bridge 2010 to 2019:** net margin fell 5.4 points. Gross margin explains 4.0 points, freight 0.9 points (9.6% to 10.5% of revenue) and OpEx 0.8 points (10.5% to 11.3% of revenue); lower expedite cost gave back 0.25 points.


### 3.3 How each chart is built, and why that chart

| # | Chart | Chart type | X axis / Rows / Category | Y axis / Values | Legend, columns and settings | Why this chart |
|---|---|---|---|---|---|---|
| a | Six headline cards | Card | None | `[Revenue]`, `[Operating Expenses]`, `[Net Profit]`, `[COGS]`, `[Gross Profit]`, `[Gross Margin %]` | Titles carry "(2010–2019)" | A single number needs no axis. The cards give the size of the business before any detail. |
| b | P&L Bridge: Revenue to Net Profit | Waterfall | Category: `ref_pl_bridge[Line Item]`, sorted by `Sort Order` (Revenue, COGS, Freight Cost, Expedite Cost, Operating Expenses) | `[P&L Waterfall Amount]` (revenue positive, costs negative) | Increase green, Decrease red, Total navy. The built-in Total bar is net profit; Power BI cannot rename it | A waterfall shows how a starting amount is reduced step by step to an end amount, so the reader sees which cost takes the biggest bite. A plain bar chart would not show the running total. |
| c | Revenue, Net Profit and Net Profit Margin % by year | Line and clustered column (combo) | `dim_date[year]` | Columns (left axis): `[Revenue]`, `[Net Profit]`. Line (right axis): `[Net Profit Margin %]` | Two value axes | Dollars and percentages need different scales. The combo puts both on one chart, so the reader sees revenue rising while the margin line falls. |
| d | Line items × years matrix | Matrix | Rows: `ref_pl_bridge[Line Item]`. Columns: `dim_date[year]` | `[P&L Matrix Value]` | Row subtotals off (the value measure has no meaning on a total row); data bars off | Charts show the shape; the matrix gives the exact figures in the familiar income-statement layout. |

### 3.4 What to say when presenting

a. **Cards:** "Over ten years we sold 452.3M. The products cost 274.9M, leaving 177.4M of gross profit, a 39.2% gross margin. After 52.8M of running costs, net profit is 77.1M."

b. **Waterfall:** "Read it from left to right. COGS takes 61 cents of every dollar. Then operating expenses (52.8M) and freight (45.7M): freight is almost as large as all our overhead. Rush charges are tiny (1.8M). We keep 77.1M, about 17 cents per dollar."

c. **Combo chart:** "Revenue grew from 39M to 59M, about 51%. But the margin line falls from about 22% to about 16%. We are growing, but keeping less of each dollar. That is the main story of the whole dashboard."

d. **Matrix:** "These are the exact numbers behind the charts. Net profit stayed between 6.7M and 8.4M from 2011 to 2018 while revenue kept rising, and only passed the 2010 level in 2019 (9.52M)."

---

## 4. Page 2: Margin Drivers

**Business question:** Which product departments and products drive gross margin, and is margin improving or declining?

### 4.1 Visuals on the page

| # | Chart | Chart type | Fact tables (where the numbers come from) | Dimension tables (how the numbers are sliced) | What the chart shows |
|---|---|---|---|---|---|
| a | Region and segment slicers | Dropdown slicer | None | `dim_geography` (region), `dim_customer` (segment) | Filters every chart on the page to one region or one customer type. |
| b | Revenue and Gross Profit by Department | Clustered bar chart | `fact_sales_order_line` | `dim_item` (product department) | Sales and gross profit side by side for each of the four product departments. |
| c | Product Profitability | Scatter chart | `fact_sales_order_line` | `dim_item` (product, product department as colour) | One dot per product. Further right means the product sells more; higher means the product keeps more margin. Dots low and to the right are big sellers with thin margins. |
| d | Gross Margin % by year_month | Line chart | `fact_sales_order_line` | `dim_date` (year_month) | Gross margin % every month, showing the long-term trend and month-to-month swings. |
| e | Gross margin % by department and year | Matrix with colour scale (heatmap) | `fact_sales_order_line` | `dim_item` (department, then category), `dim_date` (year) | Margin % per department per year. Red cells are low margin and green cells high margin. |

### 4.2 Outcome

a. **Volume and margin do not line up.** American Team Sports is the largest department (about 156M revenue) but has the lowest margin (34.84%, about 54M gross profit). Strength Equipment sells about 39M less (about 117M) yet earns almost the same gross profit (about 52M) at the highest margin, 44.20%. Athletic Footwear and Apparel (38.77%) and Cardio and Fitness Accessories (40.85%) each bring in about 90M of revenue.

b. **Every department lost margin over the decade (heatmap):** American Team Sports 37.81% to 34.05% (minus 3.8 points), Athletic Footwear and Apparel 42.65% to 37.72% (minus 4.9 points), Cardio and Fitness Accessories 42.81% to 40.18% (minus 2.6 points) and Strength Equipment 46.47% to 42.92% (minus 3.6 points). The company total fell from 42.21% to 38.20%. Because the decline appears in all departments, the cause is broad (purchase cost inflation or discounting), not one product line.

c. **Monthly trend:** Gross margin started near 45% in early 2010, dropped below 40% within 2010, and since then moves between about 38% and 42% with swings of up to 2 points between months.

d. **Product-level view (scatter):** most products sell under 5M over the period and earn 30% to 48% margin. Two products sell over 20M at about 43% to 44% margin (one Strength Equipment, one Cardio and Fitness Accessories) and are the most valuable items. Several American Team Sports products sit at 26% to 33% margin while selling 3M to 18M; the low-margin American Team Sports products are the first candidates for a price or supplier-cost review.


### 4.3 How each chart is built, and why that chart

| # | Chart | Chart type | X axis / Rows / Category | Y axis / Values | Legend, columns and settings | Why this chart |
|---|---|---|---|---|---|---|
| a | Region and segment slicers | Dropdown slicer | `dim_geography[region]`, `dim_customer[segment]` | None | Top right | Dropdowns save space and filter the whole page with one click. |
| b | Revenue and Gross Profit by Department | Clustered bar (horizontal) | Y axis (categories): `dim_item[product_department_name]` | X axis: `[Revenue]`, `[Gross Profit]` | Two bars per department | Compares two amounts across a few categories. Horizontal bars keep the long department names readable. |
| c | Product Profitability | Scatter | X axis: `[Revenue]` | Y axis: `[Gross Margin %]` | One dot per product (`dim_item[item_name]` in Values); colour by `product_department_name` | Shows the relationship between two measures for 104 products at once. The position of a dot tells the story: right means big seller, high means good margin. |
| d | Gross Margin % by year_month | Line | `dim_date[year_month]`, sorted ascending | `[Gross Margin %]` | Scroll bar on the axis | A line is the clearest way to show a trend over continuous time. |
| e | Gross margin % by department and year | Matrix with background colour scale (heatmap) | Rows: `product_department_name`, expandable to `category_name`. Columns: `dim_date[year]` | `[Gross Margin %]` | Background colour scale red (low) to white to green (high); data bars off | Two dimensions at once (department and year). Colour shows the pattern faster than reading 40 numbers, while the numbers stay visible. |

### 4.4 What to say when presenting

a. **Slicers:** "We can look at any region or customer type on its own; every chart follows."

b. **Department bars:** "American Team Sports sells the most, about 156M, but keeps the least margin. Strength Equipment sells about 39M less and earns almost the same gross profit. Bigger sales do not always mean bigger profit."

c. **Scatter:** "Each dot is a product. High dots are our best products; low dots on the right sell a lot at a thin margin. The two dots on the far right are the star products at about 43%. Several American Team Sports products sit near 27% to 31%: they are the first candidates for a price or supplier review."

d. **Line:** "Margin started near 45% in early 2010, dropped below 40% within the year, and has moved between 38% and 42% ever since."

e. **Heatmap:** "Every department loses margin every year: the colours fade from green on the left to red on the right. The company fell from 42.2% to 38.2%. Because it happens everywhere, the cause is broad, most likely rising purchase costs, not one bad product line."

---

## 5. Page 3: Costs & Operating Expenses

**Business question:** Where are operating expenses, outbound freight and expedite costs going?

### 5.1 Visuals on the page

| # | Chart | Chart type | Fact tables (where the numbers come from) | Dimension tables (how the numbers are sliced) | What the chart shows |
|---|---|---|---|---|---|
| a | Year slicer | Dropdown slicer | None | `dim_date` (year) | Narrows the page to one year. |
| b | Four cost cards | Card | `fact_operating_expense` (OpEx), `fact_shipment` (freight), `fact_purchase_order` (PO expedite), `fact_stock_transfer` (transfer expedite) | `dim_date` | Totals of the four cost pools that sit below gross profit. |
| c | OpEx by Category | Stacked column chart | `fact_operating_expense` | `dim_date` (year), `dim_expense_category` | Each year's OpEx as one bar, split into salaries, rent, utilities and other. |
| d | Operating Expenses by department_name | Bar chart | `fact_operating_expense` | `dim_department` | Ranks the six departments from most to least expensive. |
| e | Freight Cost and Expedite Cost by year_month | Line chart (two lines) | `fact_shipment` (freight); `fact_purchase_order` and `fact_stock_transfer` (expedite) | `dim_date` (year_month) | Monthly shipping cost against monthly rush charges. Spikes in the gold line are months with many rushed orders. |
| f | Department cost matrix | Matrix | `fact_operating_expense` | `dim_department`, `dim_expense_category`, `dim_date` | Each department's OpEx, its growth against the previous year and its share of total OpEx. |

### 5.2 Outcome

a. **Cost pools 2010 to 2019:** OpEx 52.83M, freight 45.71M, PO expedite 1.01M and transfer expedite 748.35K. Expedite is small (0.4% of revenue), so rush charges are not a material profit issue.

b. **Salaries dominate OpEx.** In 2013, salaries were 3,410,755.35 of 4,796,112.24 OpEx (71%). Rent is the second category, followed by other and utilities. Salaries also grow fastest, which drives the 63% rise in total OpEx from 4.10M (2010) to 6.68M (2019).

c. **Department ranking:** Manufacturing 15,013,024.11 (28.42%), Warehouse and Inventory 12,650,365.92 (23.95%), Sales 8,964,204.54 (16.97%), Finance 5,808,231.70 (10.99%), Supply Chain and Logistics 5,599,388.95 (10.60%) and Procurement 4,795,384.82 (9.08%). The two operational departments together are 52% of OpEx.

d. **Freight and expedite trend:** monthly freight runs between about 0.25M and 0.45M with peaks in high-demand months; expedite cost stays near zero with short spikes, which matches occasional rushed purchase orders and transfers.

e. **Read the `OpEx YoY %` column with care.** With the year slicer on `All`, every department shows about 14% to 15%. The figure compares 2010 to 2019 with 2010 to 2018, not one year with the previous year (see section 10, item b). Select a single year to read real year-over-year growth.


### 5.3 How each chart is built, and why that chart

| # | Chart | Chart type | X axis / Rows / Category | Y axis / Values | Legend, columns and settings | Why this chart |
|---|---|---|---|---|---|---|
| a | Year slicer | Dropdown slicer | `dim_date[year]` | None | Top right | Lets the reader narrow every chart to one year. |
| b | Four cost cards | Card | None | `[Operating Expenses]`, `[Freight Cost]`, `[PO Expedite Cost]`, `[Transfer Expedite Cost]` | | The four cost pools below gross profit, at a glance. |
| c | OpEx by Category | Stacked column | `dim_date[year]` | `[Operating Expenses]` | Legend: `dim_expense_category[expense_category]` | One bar per year shows the total, and the stacked colours show what it is made of. Both the growth and the mix are visible together. |
| d | Operating Expenses by department_name | Bar (horizontal) | Y axis: `dim_department[department_name]` | X axis: `[Operating Expenses]` | Sorted largest first | A sorted bar chart is the simplest way to rank categories. |
| e | Freight Cost and Expedite Cost by year_month | Line (two lines) | `dim_date[year_month]` | `[Freight Cost]`, `[Expedite Cost]` | Scroll bar on the axis | Monthly trends of two costs on the same dollar scale; spikes stand out. |
| f | Department cost matrix | Matrix | Rows: `department_name`, expandable (+) to `expense_category` | `[Operating Expenses]`, `[OpEx YoY %]`, `[% of Total OpEx]` | Data bars off | Exact values, growth and share in one place, with drill-down into categories. |

### 5.4 What to say when presenting

a. **Cards:** "Operating expenses (52.8M) and freight (45.7M) are the two big cost pools. Rush charges together are under 1% of revenue, so they are not a profit problem."

b. **Stacked column:** "The teal block is salaries, about 70% of operating expenses and the fastest-growing part. That is why operating expenses rose 63%, from 4.1M to 6.7M a year."

c. **Department bars:** "Manufacturing (15.0M) and Warehouse and Inventory (12.7M) are 52% of operating expenses. Running the operation costs more than the head office."

d. **Line chart:** "Freight is steady at 0.25M to 0.45M a month. Expedite stays near zero with a few short spikes in months when orders were rushed."

e. **Matrix:** "Exact cost and share per department; click + to see the categories. OpEx YoY % only means something with one year selected; with All it shows about 14.5%, which is not a yearly growth rate."

---

## 6. Page 4: Budget vs Actual

**Business question:** Is every department within its operating budget, and is purchasing within its budget once open commitments are counted?

### 6.1 Visuals on the page

| # | Chart | Chart type | Fact tables (where the numbers come from) | Dimension tables (how the numbers are sliced) | What the chart shows |
|---|---|---|---|---|---|
| a | Four cards | Card | `fact_budget`, `fact_operating_expense`, `fact_supplier_invoice_line` (supplier spend), `fact_procure_to_pay` (open orders) | `dim_budget_type`, `dim_purchase_profile`, `dim_date` | The budget position in one row: planned OpEx, actual OpEx, the gap in %, and how much of the purchasing budget was used. |
| b | Operating Budget and Operating Expenses by department_name | Clustered bar chart | `fact_budget`, `fact_operating_expense` | `dim_department`, `dim_budget_type` (operating only) | Planned (navy) against actual (gold) OpEx per department. A gold bar longer than its navy bar means over budget. |
| c | Purchasing Budget vs Spend + Commitments | Stacked column chart with a line | `fact_supplier_invoice_line` (spend), `fact_procure_to_pay` (committed), `fact_budget` (budget) | `dim_date` (year), `dim_purchase_profile` (open orders only), `dim_budget_type` (purchasing only) | Bars: money already billed by suppliers plus orders not yet billed. Line: the purchasing budget. A bar above the line means over budget. |
| d | Operating Variance % and Purchasing Utilization % Trend | Line chart (two axes, 100% reference line) | Same facts as visuals b and c | `dim_date` (year) | Year by year, how far OpEx was from plan (gold) and how much of the purchasing budget was used (navy). |
| e | Department variance table | Table | `fact_budget`, `fact_operating_expense` | `dim_department` | Exact budget, actual and gap for each department. Negative numbers mean overspend. |

### 6.2 Outcome

a. **Operating budget:** budget 52,366,628.85 against actual 52,830,600.04, a variance of minus 463,971.19 (minus 0.89%). The overspend is small but consistent.

b. **Every department is over budget:** Procurement minus 1.30%, Finance minus 1.24%, Supply Chain and Logistics minus 1.23%, Sales minus 1.19%, Manufacturing minus 0.66% and Warehouse and Inventory minus 0.47%. The largest overspend in dollars is Sales (minus 105,521.31) and Manufacturing (minus 98,202.31).

c. **Trend:** 2010 is the only year under the operating budget (about plus 1%). From 2011 the variance stays between about minus 0.4% and minus 1.8%, with the worst year in 2018.

d. **Purchasing:** supplier spend plus commitments used 101.61% of the purchasing budget across the period. Utilization swings between about 93% (2012) and about 108% (2019). Committed spending appears only in 2019, because open purchase orders exist only at the end of the data period; the 2019 column rises above the budget line.

e. **Implication:** budgets are set close to actual spend, so variances are small. The pattern of every department overspending every year from 2011 suggests the budget growth assumption is slightly lower than real cost growth (mainly salaries, section 5.2 b).


### 6.3 How each chart is built, and why that chart

| # | Chart | Chart type | X axis / Rows / Category | Y axis / Values | Legend, columns and settings | Why this chart |
|---|---|---|---|---|---|---|
| a | Four cards | Card | None | `[Operating Budget]`, `[Operating Expenses]`, `[Operating Variance %]`, `[Purchasing Utilization %]` | | The budget position in one row. |
| b | Operating Budget and Operating Expenses by department_name | Clustered bar (horizontal) | Y axis: `dim_department[department_name]` | X axis: `[Operating Budget]` (navy), `[Operating Expenses]` (gold) | | Plan and actual side by side for each department; a longer gold bar is an overspend. |
| c | Purchasing Budget vs Spend + Commitments | Line and stacked column (combo) | `dim_date[year]` | Columns (stacked): `[Total Procurement Spend]`, `[Committed Spending]`. Line: `[Purchasing Budget]` | Same dollar axis for bars and line | Stacking adds spend and commitments into one total, and the line is the limit: a bar above the line is over budget. |
| d | Operating Variance % and Purchasing Utilization % Trend | Line (two value axes) | `dim_date[year]` | Left axis: `[Purchasing Utilization %]`. Right axis: `[Operating Variance %]` | Constant line at 100% (the budget) | Two ratios with different ranges; two axes keep both readable, and the reference line marks the budget. A yearly axis replaced 120 crowded monthly points. |
| e | Department variance table | Table | Rows: `department_name` | `[Operating Budget]`, `[Operating Expenses]`, `[Operating Variance $]`, `[Operating Variance %]` | Sorted by budget, largest first | Exact figures; negative numbers are overspends. |

### 6.4 What to say when presenting

a. **Cards:** "We planned 52.37M and spent 52.83M: 464K, or 0.89%, over budget. Purchasing used 101.6% of its budget."

b. **Department bars:** "Wherever the gold bar is longer than the navy one, the department overspent. All six did, by 0.5% to 1.3%."

c. **Purchasing combo:** "A bar above the line is over budget. 2019 goes over, and its gold top is orders placed but not yet invoiced."

d. **Trend lines:** "2010 is the only year under the operating budget. From 2011 we overspend every year, worst in 2018. Purchasing climbs to about 108% in 2019."

e. **Table and conclusion:** "Sales (−105.5K) and Manufacturing (−98.2K) are the biggest gaps in dollars; Procurement is the biggest in percent (−1.30%). Budgets grow more slowly than real costs, mainly salaries, so next year's budget should use a higher growth rate."

---

## 7. Page 5: AR AP Ageing

**Business question:** How much do customers owe the company, how much does the company owe suppliers, and how old are the open balances?

### 7.1 Visuals on the page

| # | Chart | Chart type | Fact tables (where the numbers come from) | Dimension tables (how the numbers are sliced) | What the chart shows |
|---|---|---|---|---|---|
| a | Year and month slicers | Dropdown and tile slicers | None | `dim_date` (year, month) | Picks the month end at which balances are read. |
| b | Four cards | Card | `fact_open_item_monthly` (one row per unpaid invoice per month end; `AR` rows for customers, `AP` rows for suppliers) | `dim_date`, `dim_ageing_bucket` | What customers owe the company, what the company owes suppliers, and how much of each is late, at the chosen month end. |
| c | AR Ageing by Customer Segment | Stacked column chart | `fact_open_item_monthly` (AR rows) | `dim_ageing_bucket`, `dim_customer` (segment), `dim_date` | Money owed by customers, grouped by how late the money is, and split by customer type. |
| d | AP Ageing | Column chart | `fact_open_item_monthly` (AP rows) | `dim_ageing_bucket`, `dim_date` | Money owed to suppliers, grouped by how late the money is. |
| e | AR Overdue and AP Overdue by year_month | Line chart | `fact_open_item_monthly` | `dim_date` (year_month), `dim_ageing_bucket` | Late money at every month end from 2010 to 2019: customers (navy) against suppliers (gold). |
| f | Top 10 Customers by Overdue Balance | Table (Top N filter) | `fact_open_item_monthly` (AR rows) | `dim_customer` (code, segment, region), `dim_ageing_bucket` | The ten customers with the most late money: the accounts to chase first. |

### 7.2 Outcome

With no year or month selected, AR and AP are read at the latest month end in the data, **31 December 2019**. Selecting a year and a month moves every card and ageing chart to that month end; the trend line always shows the full history.

a. **AR:** 4.77M outstanding (4,768,797.23), of which 295.15K (6.19%) is overdue. About 2.0M is owed by `BUSINESS` customers and about 2.5M by `INSTITUTION` customers in the `Current` bucket. `CONSUMER` customers never appear because they pay when they order.

b. **AP:** 4.45M outstanding (4,449,370.66), of which only 4.50K is overdue. The company pays suppliers more reliably than customers pay the company.

c. **Ageing:** only the `Current` and `1-30 Days` buckets hold balances. No customer or supplier invoice is ever more than 30 days past due in the data period, so there is no bad-debt risk to report. The three older buckets stay on the axis on purpose, to show they are empty.

d. **Trend:** AR overdue moves between about 0.1M and 0.35M per month end, with no upward drift. AP overdue is lower (0 to about 0.15M) and is zero in some months, which shows as gaps in the gold line.

e. **Concentration:** the top 10 customers hold 137,783.99 of overdue AR, 47% of all overdue AR at 31 December 2019, and 97% of their open balance is overdue. Most are `INSTITUTION` customers. The largest is `C0060607` (Midwest, 21,667.48, all overdue).

### 7.3 How each chart is built, and why that chart

| # | Chart | Chart type | X axis / Rows / Category | Y axis / Values | Legend, columns and settings | Why this chart |
|---|---|---|---|---|---|---|
| a | Year slicer | Dropdown slicer, single select | `dim_date[year]` | None | Left column, header "Year" | A balance is read at one date, so the reader picks one year. |
| b | Month slicer | Tile slicer, single select, one tile per row | `dim_date[month_name]`, sorted by month number | None | Fills the rest of the left column; slicer header off, text title "Month" | Twelve tiles are faster to click than a dropdown and show the selected month clearly. |
| c | Four cards | Card | None | `[AR Outstanding]`, `[AR Overdue]`, `[AP Outstanding]`, `[AP Overdue]` | | Both sides of the balance sheet at the selected month end. |
| d | AR Ageing by Customer Segment | Stacked column | `dim_ageing_bucket[bucket_name]`, sorted by `sort_order`; "Show items with no data" on | `[AR Outstanding]` | Legend: `dim_customer[segment]`; visual filter excludes `Unknown` | Ageing buckets are ordered categories, so columns read left (new) to right (old). Stacking shows which customer type holds the money. |
| e | AP Ageing | Column | `dim_ageing_bucket[bucket_name]`, same settings as d | `[AP Outstanding]` | | The same view for supplier bills, so AR and AP can be compared side by side. |
| f | AR Overdue and AP Overdue by year_month | Line (two lines) | `dim_date[year_month]` | `[AR Overdue]`, `[AP Overdue]` | **Edit interactions** set to None for both slicers, so the line always shows 2010 to 2019 | Shows whether late money is growing over time, which a single month cannot show. |
| g | Top 10 Customers by Overdue Balance | Table | Rows: `customer_code`, `segment`, `region` | `[AR Outstanding]`, `[AR Overdue]`, `[AR Overdue %]` | Visual filter: `customer_code` Top N 10 by `[AR Overdue]`; sorted by `[AR Overdue]` | A named list of accounts to act on. It is also where the drill-through starts. |

### 7.4 Drill-through page: open invoices for one customer

| # | Item | Setting |
|---|---|---|
| a | Page | `DT_Finance_Open_Items`, hidden from the page tabs; viewers reach it only by right-clicking a customer |
| b | Drill-through field | `dim_customer[customer_code]`, with **Keep all filters** on, so the Year and Month chosen on page 5 carry over |
| c | Page filter | `fact_open_item_monthly[item_class]` = `AR` (without it, supplier rows are included and the total is wrong) |
| d | Cards | `[AR Outstanding]` and `[Selected Customer]` (`SELECTEDVALUE ( dim_customer[customer_code], "All customers" )`) |
| e | Invoice list (table) | `invoice_id` (Don't summarize), `bucket_name`, `[Open Item Days Past Due]`, `[Open Item Amount]`, sorted by amount |
| f | Why a drill-through page | Page 5 answers "which customers"; this page answers "which invoices", without crowding page 5 with invoice detail |

Example: right-click `C0060607` in the Top 10 table, choose **Drill through**, then `DT_Finance_Open_Items`. The page shows invoice `216664`, bucket `1-30 Days`, 6 days past due, 21,667.48. The back arrow (top left) returns to page 5.

### 7.5 What to say when presenting

a. **Start with the terms:** "AR is money customers owe us; AP is money we owe suppliers. These are balances on one date, like a bank balance, so we pick the date with the Year and Month slicers. With nothing selected, the page shows 31 December 2019."

b. **Cards:** "Customers owe us 4.77M and only 6% of it is late. We owe suppliers 4.45M and pay almost all of it on time."

c. **AR ageing:** "Almost everything is Current, not due yet. A little is 1 to 30 days late, and nothing is ever older than 30 days. Consumers do not appear because they pay when they order."

d. **AP ageing:** "Nearly all our supplier bills are current: we are a reliable payer."

e. **Trend line:** "Overdue AR stays between 0.1M and 0.35M with no upward trend, so collections are under control. The gaps in the gold line are months with no overdue AP."

f. **Top 10 table:** "These ten customers hold 137.8K of late money, about half of all overdue AR, and most of them owe their whole balance late. Most are institutions."

g. **Drill-through (show it live):** "Right-click a customer and drill through: for C0060607 it is one invoice, 216664, six days late, 21,667.48. A collections team would start here."

---

## 8. Page 6: Cash Flow

**Business question:** How much cash came in and went out, and how fast does the company collect from customers and pay suppliers?

### 8.1 Visuals on the page

| # | Chart | Chart type | Fact tables (where the numbers come from) | Dimension tables (how the numbers are sliced) | What the chart shows |
|---|---|---|---|---|---|
| a | Five cards | Card | `fact_customer_receipt` (cash in); `fact_supplier_payment` and `fact_operating_expense` (cash out); DSO uses `fact_open_item_monthly` and `fact_sales_order_line`; DPO uses `fact_open_item_monthly` and `fact_supplier_invoice_line` | `dim_date`, `dim_customer` (DSO leaves out consumers) | Cash in, cash out, the difference, and the number of days to collect from customers (DSO) and to pay suppliers (DPO). |
| b | Cash In vs Cash Out with Cumulative Net Cash | Combo chart (columns and a line) | `fact_customer_receipt`, `fact_supplier_payment`, `fact_operating_expense` | `dim_date` (year) | Bars: cash received (navy) and cash paid (gold) each year. Line: the running total of cash kept since 2010. |
| c | Working Capital Cycle: DSO vs DPO | Line chart | `fact_open_item_monthly`, `fact_sales_order_line`, `fact_supplier_invoice_line` | `dim_date` (year_month), `dim_customer` | Every month, days to collect from customers (navy) against days to pay suppliers (gold). The gap between the lines is the time suppliers effectively fund the business. |
| d | Average Days to Collect by Customer Segment | Bar chart | `fact_customer_receipt` | `dim_customer` (segment) | How many days each customer type takes to pay after being invoiced. |
| e | Yearly table | Table | `fact_customer_receipt`, `fact_supplier_payment`, `fact_operating_expense` | `dim_date` (year) | Exact yearly cash in, cash out, net cash and average payment days. |

### 8.2 Outcome

a. **Cash totals 2010 to 2019:** cash received 447,527,144.11, cash paid 293,422,738.01 and net cash flow 154,104,406.10. Net cash flow is positive in every year, and the cumulative line rises steadily.

b. **Growth:** cash received grew from 39.56M in 2013 to 58.76M in 2019, in line with revenue. Net cash flow in 2019 was 20.84M.

c. **Working-capital cycle:** DSO is 31.93 days and DPO is 51.41 days at December 2019. The company collects from credit customers about 20 days before paying suppliers, so suppliers effectively fund part of the sales cycle. Both lines are stable over the decade (DSO about 30 to 45 days, DPO about 45 to 65 days).

d. **Collection by segment:** `BUSINESS` and `INSTITUTION` customers pay in about 32 days, consistent with 30-day terms. `CONSUMER` customers show 0 days because they pay at order. The yearly table's average of about 12 days blends all three segments, so the consumer zeros pull the average down.

e. **Payment to suppliers:** suppliers are paid in about 50 days on average (49.80 across the period).

f. **Net cash flow is not the same as cash profit.** `[Monthly Cash Paid]` covers supplier payments and OpEx only. Freight and expedite costs (47.46M together) are not in the cash paid figure, so net cash flow is higher than a full operating cash flow would be. Section 9.3 shows the full bridge.


### 8.3 How each chart is built, and why that chart

| # | Chart | Chart type | X axis / Rows / Category | Y axis / Values | Legend, columns and settings | Why this chart |
|---|---|---|---|---|---|---|
| a | Five cards | Card | None | `[Monthly Cash Received]` (title "Cash Received"), `[Monthly Cash Paid]` (title "Cash Paid"), `[Net Cash Flow]`, `[DSO (Days)]`, `[DPO (Days)]` | | Cash in, cash out, the difference, and the two speed measures at a glance. |
| b | Cash In vs Cash Out with Cumulative Net Cash | Line and clustered column (combo) | `dim_date[year]` | Columns: `[Monthly Cash Received]` (navy), `[Monthly Cash Paid]` (gold). Line: `[Cumulative Net Cash Flow]` | Same dollar axis | Side-by-side bars compare in and out each year; the line adds the running total, so the reader sees both the yearly gap and where it leads. |
| c | Working Capital Cycle: DSO vs DPO | Line (two lines) | `dim_date[year_month]` | `[DSO (Days)]`, `[DPO (Days)]` | Visual filter `year >= 2011` (2010 has less than 12 months of history, so the ratios spike to about 350 days); axis should be sorted ascending | Both measures are in days, so one axis works and the gap between the lines is the story. |
| d | Average Days to Collect by Customer Segment | Clustered bar (horizontal) | Y axis: `dim_customer[segment]` | X axis: `[Avg Days to Collect (Customer)]` | | Compares three categories on one measure. |
| e | Yearly table | Table | Rows: `dim_date[year]` | `[Monthly Cash Received]`, `[Monthly Cash Paid]`, `[Net Cash Flow]`, `[Avg Days to Collect (Customer)]`, `[Avg Days to Pay (Supplier)]` | Sorted by year | Exact yearly figures behind the charts. |

### 8.4 What to say when presenting

a. **Cards:** "We collected 447.5M and paid out 293.4M, keeping 154.1M. Cash paid covers suppliers and operating expenses only, not freight (section 9.3)."

b. **Combo chart:** "Cash in beats cash out every year, and the running total keeps rising: the business generates cash."

c. **DSO vs DPO:** "We collect from customers in about 32 days and pay suppliers in about 51. That 19-day gap means suppliers effectively fund part of our sales."

d. **Days by segment:** "Business and institution customers pay in about 32 days, in line with their 30-day terms. Consumers show 0 because they pay at checkout."

e. **Table:** "Net cash grew from about 13.7M in 2013 to 20.8M in 2019. The 12-day average collection time is low because it mixes in consumers at 0 days."

### 8.5 Closing the presentation

"In one sentence: DataForge is growing and generating cash, but its margins are slowly shrinking, because product costs and salaries rise faster than prices and budgets. The next steps are a price and supplier review for the low-margin products and more realistic budgets."

---

## 9. Reconciliations across pages

### 9.1 Revenue, cash received and closing AR agree exactly

| # | Item | Amount |
|---|---|---|
| a | Revenue 2010 to 2019 (page 1) | 452,295,941.34 |
| b | Less cash received 2010 to 2019 (page 6) | 447,527,144.11 |
| c | Equals revenue not yet collected | 4,768,797.23 |
| d | AR outstanding at 31 December 2019 (finance plan section 5, row d) | 4,768,797.23 |

Every recognised sale is either collected or still in closing AR, with a difference of 0.00.

### 9.2 Supplier payments include the duplicate invoices

| # | Item | Amount |
|---|---|---|
| a | Cash paid (page 6) less OpEx (page 3): supplier payments | 240,592,137.97 |
| b | All supplier invoices, duplicates included (finance plan section 5, row g) | 245,041,508.63 |
| c | Less AP outstanding at 31 December 2019 | 4,449,370.66 |
| d | Equals invoices paid | 240,592,137.97 |

The two figures agree only when the duplicate (`-DUP`) invoices are counted. The data generator pays every supplier invoice, duplicates included, which models a real control failure: about 1,124,322.34 of duplicate invoices were processed like genuine ones. Spend KPIs (`[Total Procurement Spend]`, DPO, purchasing utilization) exclude duplicates under the supplier spend rule, while cash paid includes them because the cash did leave the company. The procurement dashboard's three-way match pages are where the duplicate invoices should be investigated.

### 9.3 Net profit bridges to net cash flow

| # | Item | Amount |
|---|---|---|
| a | Net profit (page 1) | 77,140,226.60 |
| b | Add COGS less supplier payments (timing between buying, holding and selling stock, plus closing AP) | 34,268,471.83 |
| c | Add freight and expedite cost, which are in net profit but not in `[Monthly Cash Paid]` | 47,464,504.90 |
| d | Less closing AR (revenue not yet collected, section 9.1) | 4,768,797.23 |
| e | Equals net cash flow (page 6) | 154,104,406.10 |

Line c is the reason net cash flow is about twice net profit. The finance lead should decide whether freight and expedite belong in cash paid (section 10, item f).

---

## 10. Differences from the dashboard plan, and suggested fixes

| # | Page | Observation | Suggested fix |
|---|---|---|---|
| a | All | **Fixed.** Numbers used Indian digit grouping (`3,89,58,046.35` instead of `38,958,046.35`), because the report followed the Windows regional setting of the PC that built the report. | Done: **File, Options and settings, Options, Current file, Regional settings** set to **English (United States)**. |
| b | Costs & Operating Expenses | `[OpEx YoY %]` shows about 14.5% when the year slicer is `All`. `SAMEPERIODLASTYEAR` shifts the whole 2010 to 2019 range back one year, and the report filter removes 2009, so the measure compares 2010 to 2019 with 2010 to 2018. | Return BLANK unless one year is selected: wrap the `RETURN` expression of `[OpEx YoY %]` in `IF ( HASONEVALUE ( dim_date[year] ), ... )`. |
| c | Cash Flow | The DSO vs DPO line chart runs from 2019 on the left to 2016 on the right (descending). | In the visual's **More options, Sort axis** menu, sort by `year_month` ascending. |
| d | AR AP Ageing | With `Year = All`, the snapshot silently uses the latest selected month (31 January 2019). The AP Overdue line also breaks in months with no overdue AP. | Add a subtitle measure such as `"Balances as at " & FORMAT ( LOOKUPVALUE ( dim_date[full_date], dim_date[date_key], [_Selected Month End Key] ), "d mmm yyyy" )`, and plot `COALESCE ( [AP Overdue], 0 )` in the trend line. |
| e | Margin Drivers | The plan (section 4.2) includes the `P_Discount_Shift` What-If slider, the `FP_Fin_Dimension` field parameter, a simulated-margin line and bubble size by gross profit. The built page uses region and segment slicers instead, and the scatter has no axis titles. | Either build the simulator and field parameter, or update section 4.2 of the plan to match the built page. Add axis titles `Revenue` and `Gross Margin %` to the scatter. |
| f | Cash Flow | `[Monthly Cash Paid]` excludes freight and expedite cost (47.46M), so `[Net Cash Flow]` overstates operating cash (section 9.3). | Finance lead to decide: rename the card to "Net Cash Flow (suppliers and OpEx)", or add freight and expedite to the measure. A change to the KPI definition after gate D5 needs an architecture decision record in `docs/adr/`. |
| g | Budget vs Actual | The plan asks for red and green bars by variance and a status icon column in the variance table (section 4.4). The built page uses navy and gold bars and no status icon. | Add conditional formatting on `[Operating Variance %]`: green at 0% or above, amber from minus 5% to 0%, red below minus 5%. |
| h | P&L Overview | The plan's matrix uses time-intelligence columns (current, prior year, year-over-year %, year to date); the built matrix uses one column per year. | Keep the built layout (one column per year reads well for a ten-year view) and update section 4.1 d of the plan, or add the year-over-year columns as a second matrix. |
| i | Cash Flow | The `CONSUMER` bar in the collection chart is 0 and therefore invisible. | Turn on data labels so the 0 is shown. |
| j | P&L Overview | The matrix lists the line items upside down: Net Profit first, Revenue last. | Click the `Line Item` column header once so the rows sort ascending by `Sort Order` (Revenue first). |
| k | Budget vs Actual | The second card is titled "Operating Expense" while every other page says "Operating Expenses". | Rename the card title to "Operating Expenses". |

---

## 11. The data behind the dashboard

### 11.1 Where the data comes from

DataForge is a fictional US sporting-goods company that makes, buys and sells 104 products across four product departments, through one plant and four distribution centres, to about 62,400 customers in four US regions, with 35 suppliers. All data is synthetic: a Python generator (`dfgen`) creates ten years of business activity, 2010 to 2019, from a fixed random seed, so every team member who runs it gets the same numbers to the cent.

**Why 2010 to 2019, before the pandemic.** The data period deliberately stops at the end of 2019. Generating believable COVID-19 years (2020 onwards) would have needed separate scenarios for sudden demand shocks (home-fitness equipment up, team sports down), supplier shutdowns, port delays, price spikes and changed payment behaviour, each consistent across purchasing, inventory, sales and finance. Writing and validating those scenarios was beyond the scope of this phase and was one of the main difficulties met while designing the data (section 13.4). A stable pre-pandemic decade keeps every trend explainable: steady demand growth, 2 to 3 percent annual cost inflation and normal payment terms.

The data travels through four layers before it reaches a chart:

| # | Layer | What it holds | Built by |
|---|---|---|---|
| a | Generated files | 33 clean CSV files (`data/processed/truth/`), plus a second, deliberately dirty copy of the source extracts (`data/raw/extracts/`) for ETL practice | `uv run dfgen generate --profile full --out data` |
| b | `DF_ERP` (the operational database) | 33 normalised tables in six schemas: `ref` (items, suppliers, customers, prices), `proc` (purchasing), `inv` (stock), `mfg` (manufacturing), `sales` (orders and shipments) and `fin` (invoices, payments, expenses, budgets). Primary keys, foreign keys and CHECK constraints are all enforced | `sql/erp/01` to `05` |
| c | `DF_DW` (the data warehouse) | A star schema in the `dw` schema: dimension tables and fact tables with surrogate keys, plus `etl` control tables (match tolerance, load log) | `sql/dw/01` to `07` |
| d | `rpt` views | One reporting view per warehouse table (`rpt.vw_fact_*`, `rpt.vw_dim_*`) with friendly columns such as `year_month` and `is_operating_period`. Power BI imports these views, never the `dw` tables directly | `sql/dw/08` and `10` |

### 11.2 Dimension tables: size and content

Every dimension has one extra row with key `-1` named `Unknown`, so a fact row whose lookup fails still has somewhere to point instead of disappearing from totals. The counts below include that row.

| # | Dimension | Rows | What one row is | Notes |
|---|---|---|---|---|
| a | `dim_date` | 4,384 | One calendar day, 2009-01-01 to 2020-12-31 | 2009 is in the calendar because opening stock is dated 31 December 2009; the report filter keeps only 2010 to 2019 (section 12.2 e) |
| b | `dim_item` | 1,197 | One **version** of a product | Slowly changing dimension type 2 (SCD2): when a product's price changes (`DF_ERP` table `ref.item_price_history`), a new version is added with its own validity dates, so old sales keep the cost that was true when they happened. Each of the 104 products has exactly one current version |
| c | `dim_customer` | 62,409 | One customer | Segment `CONSUMER` (47,481), `BUSINESS` (9,303), `INSTITUTION` (5,624). No customer names: customers are shown by `customer_code` |
| d | `dim_geography` | 52 | One US state or Washington DC (51) | Grouped into four regions: `WEST`, `SOUTH`, `NORTHEAST`, `MIDWEST` |
| e | `dim_supplier` | 36 | One supplier | 35 suppliers plus `Unknown`; SCD2 like `dim_item` |
| f | `dim_location` | 6 | One site | One plant and four distribution centres |
| g | `dim_department` | 7 | One internal department | Six departments: Manufacturing, Warehouse and Inventory, Sales, Finance, Supply Chain and Logistics, Procurement |
| h | `dim_expense_category` | 5 | One kind of expense | `SALARIES`, `RENT`, `UTILITIES`, `OTHER` |
| i | `dim_budget_type` | 3 | One kind of budget | `OPERATING`, `PURCHASING` |
| j | `dim_purchase_profile` | 5 | One combination of purchase-order flags | Status flags such as `is_open`, used to find committed spending |
| k | `dim_ageing_bucket` | 6 | One ageing band | `Current`, `1-30 Days`, `31-60 Days`, `61-90 Days`, `90+ Days`, with `min_days_past_due` and a sort order |

### 11.3 Fact tables: size and grain

The **grain** is what exactly one row stands for. Getting the grain right is what stops a measure from double counting.

| # | Fact | Rows | Grain (one row is) | Type |
|---|---|---|---|---|
| a | `fact_sales_order_line` | 733,982 | One customer order line | Transaction. 628,682 lines are recognised revenue; 99,394 are on canceled orders and 4,936 on suspected-fraud orders, which are kept but excluded from revenue |
| b | `fact_shipment` | 219,550 | One shipped customer order | Transaction |
| c | `fact_purchase_order` | 8,853 | One purchase order header | Transaction |
| d | `fact_stock_transfer` | 2,712 | One transfer from the plant to a distribution centre | Transaction |
| e | `fact_operating_expense` | 2,880 | One department, month and expense category | Periodic (6 departments x 120 months x 4 categories) |
| f | `fact_budget` | 840 | One department, month and budget type | Periodic (operating budget per department, plus the purchasing budget) |
| g | `fact_supplier_invoice_line` | 11,308 | One supplier invoice line, with its three-way match result | Transaction |
| h | `fact_procure_to_pay` | 9,988 | One purchase order line with its receipts and invoices to date | Accumulating snapshot |
| i | `fact_open_item_monthly` | 105,388 | One unpaid invoice at one month end (`AR` or `AP`) | Periodic snapshot: semi-additive, never summed across months |
| j | `fact_customer_receipt` | 218,598 | One payment received from a customer | Transaction |
| k | `fact_supplier_payment` | 10,286 | One payment made to a supplier | Transaction |

### 11.4 How the tables are joined in Power BI

a. 23 tables are loaded (12 dimensions, 11 facts) with 48 relationships: 43 active and 5 inactive. Every relationship is many-to-one from the fact to the dimension, with filtering in one direction (dimension filters fact).

b. Every date relationship uses the integer `*_date_key` column (for example `ship_date_key` to `dim_date[date_key]`), and `dim_date` is marked as the date table.

c. When a fact has two dates (order date and ship date, for example), only one relationship can be active. Revenue follows the **ship date**, because revenue is recognised when goods ship; the order-date relationship is inactive and used only through `USERELATIONSHIP` in a measure.

d. Full list: [02_finance_dashboard_plan.md](02_finance_dashboard_plan.md) section 2.2.

---

## 12. How the data was prepared and checked

### 12.1 What "cleaning" means in this project

a. **The data is fully synthetic.** No real company or customer data is used. The `dfgen` generator writes two versions of the source data:

| # | Version | Where | Used for |
|---|---|---|---|
| a | **Clean "truth" files** (33 CSV files) | `data/processed/truth/` | Loaded into `DF_ERP`. **The finance dashboard is built on this clean path.** |
| b | **Dirty source extracts**, with 17 kinds of planted data-quality problems (DQ01 to DQ17, section 12.3), each logged in `dq_issue_log.csv` with its original clean value | `data/raw/extracts/` | Not used yet. Reserved for the cloud-phase ETL, which can then be tested against the truth cell by cell |

b. **All preparation so far was done in SQL Server Management Studio (SSMS)**, with SQL scripts kept in the repository. No separate ETL tool, Python cleaning step or Power Query transformation changes the data on the way to the dashboard; Power BI imports the `rpt` views as they are.

| # | Step in SSMS | Scripts | What it does to the data |
|---|---|---|---|
| a | Build and protect the ERP database | `sql/erp/01` to `04` | Creates the 33 `DF_ERP` tables with primary keys, foreign keys and CHECK constraints that allow only valid codes (for example region, location type, item type, make or buy), so rows with broken links or unknown codes cannot be stored |
| b | Load the clean files | `sql/erp/05_load_truth_data.sql` | `BULK INSERT` of the 33 truth files in parent-before-child order, then re-validates every foreign key and CHECK constraint so SQL Server marks them trusted. A wrong path or unreadable file stops the load before anything changes |
| c | Transform into the warehouse | `sql/dw/01` to `07` | Applies the business rules in 12.2: revenue recognition, canceled and fraud flags, COGS, SCD2 price history, duplicate-invoice flag, three-way match, month-end open items, `Unknown` members |
| d | Shape for reporting | `sql/dw/08` and `10` | Builds the `rpt` views with friendly columns such as `year_month`, `month_name` and `is_operating_period` |
| e | Prove the result | `sql/dw/09_reconciliation_checks.sql` | Compares every financial total with `DF_ERP` (difference `0.00`), counts `Unknown` lookups (`0`) and checks SCD2 version integrity (section 12.4) |

c. **Proper cleaning of the dirty extracts comes with the move to the cloud (Phase 4).** There the extracts will be landed and cleaned with **Azure Data Factory** pipelines and loaded into **Snowflake**: removing duplicates, standardising dates, state codes, units and synonyms, fixing ZIP codes and text amounts, quarantining broken keys and impossible dates, and merging near-duplicate customers. The issue log will show whether every planted problem was caught.

d. So the preparation for this dashboard was not about fixing typos. The preparation was about **turning operational records into correct business numbers**, applying the rules in 12.2, and proving the result with the checks in 12.4.

### 12.2 Business rules applied in the warehouse load

| # | Rule | Where | Why it matters on the dashboard |
|---|---|---|---|
| a | **Revenue is recognised at shipment.** Lines on `CANCELED` or `SUSPECTED_FRAUD` orders get `is_revenue_recognised = 0` and are kept, flagged, rather than deleted | `sql/dw/05` | Revenue (452.30M) counts only shipped, legitimate orders, while cancellation and fraud rates stay measurable |
| b | **COGS at moving weighted average cost.** Each shipped line takes its cost from the inventory issue it caused; the generator values stock at the average purchase cost of the units on hand, recalculated after every receipt. Lines that never shipped carry no gross profit | Generator; `sql/dw/05` | Gross margin reflects real purchase cost inflation over the decade |
| c | **Historical prices kept (SCD2).** Item and supplier dimensions keep one version per price change with validity dates; each fact row links to the version valid on its date | `sql/dw/04` | Old years keep old costs; a 2012 sale is not repriced at 2019 cost |
| d | **Duplicate supplier invoices flagged, not dropped.** Invoices numbered `...-DUP` are classified `DUPLICATE` and excluded from cumulative invoiced quantities and from supplier spend (decision D1) | `sql/dw/06` | Supplier spend is 243,917,186.29, not 245,041,508.63; the 47 duplicate lines (1,124,322.34) stay visible for investigation (section 9.2) |
| e | **Three-way match.** Each supplier invoice line is compared with its purchase order and goods receipt, using the tolerance in `etl.match_tolerance` (0 units, 1% price), and labelled `MATCHED` (10,493 lines), `PRICE_VARIANCE` (413), `QTY_VARIANCE` (333), `BOTH_VARIANCE` (22) or `DUPLICATE` (47) | `sql/dw/06` | Feeds the procurement dashboard; finance uses it to exclude duplicates |
| f | **Open items rebuilt as month-end snapshots.** For every month end, each unpaid customer and supplier invoice gets one row with its open amount, days past due and ageing bucket | `sql/dw/06` | AR and AP can be read at any month end, and ageing works without date arithmetic in DAX |
| g | **Unknown members.** A failed dimension lookup points to key `-1` instead of dropping the fact row | `sql/dw/02`, `04` to `07` | Totals never lose money silently; the checks in 12.4 confirm no row actually needed it |
| h | **Operating period.** `is_operating_period` marks 2010 to 2019; the report filter keeps only that period (decision D2) | `sql/dw/10`, report filter | The 2009 opening-stock rows and the empty 2020 calendar never distort totals or year-over-year measures |
| i | **Backorders.** A backordered line is canceled only after it has been open **more than** 21 days | Generator rule | Explains part of the canceled-order volume excluded from revenue |

### 12.3 The planted data-quality issues (for the Phase 4 ETL)

These problems exist only in the dirty extracts; none reaches the dashboard. They are listed so a reader knows what real-world mess the project is designed to handle.

| # | Code | Problem | Example |
|---|---|---|---|
| a | DQ01 | Duplicate rows | The same order line twice |
| b | DQ02 | Missing required values | Empty customer city or ship mode |
| c | DQ03 | Mixed date formats | `2014-06-03` next to `2014-06-03 14:20` |
| d | DQ04 | State names instead of codes | `Calif.`, `california` instead of `CA` |
| e | DQ05 | Extra spaces and inconsistent capitals | `" Football "`, `FOOTBALL` |
| f | DQ06 | ZIP codes missing leading zeros | `2134` instead of `02134` |
| g | DQ07 | Amounts stored as formatted text | `"$1,234.50"` |
| h | DQ08 | Price typos | Unit price x10 or x100 |
| i | DQ09 | Negative quantities | `-5` units received |
| j | DQ10 | Foreign keys that point to nothing | An order for a customer code that does not exist |
| k | DQ11 | Stored totals that disagree with the lines | Invoice header total not equal to the sum of its lines |
| l | DQ12 | Synonyms for the same code | `Std Class`, `STANDARD` |
| m | DQ13 | Impossible dates | Shipped before ordered, or in 2052 |
| n | DQ14 | Late-arriving rows | A June row delivered in July's file |
| o | DQ15 | Units of measure mixed | Pounds next to kilograms with no unit marker |
| p | DQ16 | Near-duplicate customers | The same customer under a second code with a misspelled city |
| q | DQ17 | Item names that differ between systems | `Adjustable Dumbbell` against `Adj. DB` |

### 12.4 How the numbers were proved correct

a. **Warehouse against ERP** (`sql/dw/09_reconciliation_checks.sql`): every financial total in `DF_DW` (customer invoices, supplier invoices, payments, expenses, budgets) equals the same total in `DF_ERP`, difference `0.00`. Fact rows pointing to an `Unknown` member: `0`. SCD2 dimensions have no gaps or overlaps between versions and exactly one current version per item and supplier.

b. **Power BI against SQL**: every card on the six pages was compared with an independent SQL query on `DF_DW`, for example Net Profit 77,140,226.60, AR at December 2019 4,768,797.23 and DSO 31.93 days. The queries are in [02_finance_dashboard_plan.md](02_finance_dashboard_plan.md) section 5.

c. **Pages against each other** (section 9): revenue minus cash received equals closing AR exactly; supplier payments reconcile with invoices and closing AP; net profit bridges to net cash flow.

---

## 13. Issues faced during the build, and how each was solved

### 13.1 Data and modelling issues

| # | Issue | Cause | Solution |
|---|---|---|---|
| a | Supplier spend could be read as 245.04M or 243.92M | 47 duplicate (`-DUP`) supplier invoice lines are in the data, and the generator pays them | Decision D1: spend KPIs exclude duplicates (243,917,186.29); cash paid includes them because the cash did leave the company (section 9.2) |
| b | Totals and YoY % were distorted by 2009 and 2020 | `dim_date` runs 2009 to 2020 for opening stock and calendar padding | Decision D2: report filter `is_operating_period = "2010-2019 Operating"` |
| c | AR and AP added up across months gave huge, meaningless balances | A balance is a snapshot, not a flow | Semi-additive measures: `[_Selected Month End Key]` picks the last month end in the filter, and `[AR Outstanding]` / `[AP Outstanding]` read only that month |
| d | PO Expedite Cost showed blank | The relationship from `fact_purchase_order` to `dim_date` was made on `po_date` (a date) instead of `po_date_key` (a number such as 20100106), so no purchase order matched the calendar and the 2010 to 2019 filter removed them all | Edited the relationship to `po_date_key` to `dim_date[date_key]`; the card then showed 1.01M. Rule kept since: always relate on `*_date_key` |
| e | The drill-through page showed 9.2M of "AR" | `fact_open_item_monthly` holds both AR and AP rows | Page filter `item_class = AR`; total then matched AR outstanding (4,768,797.23) |
| f | DSO showed about 350 days in 2010 | DSO divides by the last 12 months of credit revenue, and 2010 has less than 12 months of history | Visual filter `year >= 2011` on the DSO/DPO trend |
| g | The P&L matrix total row was blank | The matrix value measure uses `SELECTEDVALUE` on the line item, and the total row has no single line item | Turned row subtotals off; Net Profit is its own row |
| h | The waterfall's last bar is labelled "Total", not "Net Profit" | Power BI does not let the built-in total bar be renamed | Kept the built-in total (it equals net profit) and explained it in the title and walkthrough |
| i | Months sorted alphabetically (April, August, ...) | Text columns sort A to Z by default | Sort by column: `month_name` by `month`; `bucket_name` by `sort_order`; `Line Item` by `Sort Order` |
| j | `[OpEx YoY %]` reads about 14.5% with all years selected | `SAMEPERIODLASTYEAR` shifts the whole range | Open: see section 10, item b |

### 13.2 Power BI and Copilot issues

| # | Issue | Solution |
|---|---|---|
| a | Copilot creates at most about 2 cards and 4 visuals per prompt, often skips or swaps a visual, sorts axes by value and adds data bars | One page per prompt; missing visuals (the purchasing combo chart on page 4, the cash combo chart on page 6) built by hand; axes re-sorted with **Sort axis**; data bars turned off |
| b | Formatting saved on a visual by Copilot overrides the theme | **Format, Reset to default** on each visual, or **Format painter** from a fixed visual |
| c | Navy data bars hid the numbers in matrices | Data bars come from the first theme colour and cannot be switched off by a theme; turned off per matrix |
| d | DIN font showed as a serif font in titles | DIN is not installed on every PC; titles switched to Segoe UI Semibold in the theme |
| e | The trend chart on page 5 changed when the month slicer changed | **Format, Edit interactions**: set the trend chart to **None** for the slicers |
| f | Year slicer showed "Multiple selections"; the month slicer showed a duplicate `month_name` header | Year slicer set to single select; slicer header turned off and a text title used instead (the clear-selection eraser needs the header on, so it was kept where needed) |
| g | The customer card on the drill-through page listed many codes vertically | Replaced the column with the measure `[Selected Customer] = SELECTEDVALUE ( dim_customer[customer_code], "All customers" )` |
| h | Invoice id summed ("Sum of invoice_id") and amounts showed long decimals | Set the column to **Don't summarize**; formatted amounts as currency with 2 decimals |
| i | Numbers used Indian digit grouping | Open: see section 10, item a |

### 13.3 Environment issues (7.9 GB RAM PC, local SQL Server)

| # | Issue | Cause | Solution |
|---|---|---|---|
| a | Loading three new fact tables failed with "insufficient system memory in resource pool 'default'" | Power BI refreshed every query in parallel against SQL Server on the same PC | **Options, Current file, Data load**: parallel loading = one; **Global**: maximum simultaneous evaluations = 2; background previews off |
| b | After the failure, every table reloaded with each new one | A failed load leaves all queries marked pending | One full reload clears it; this is a one-time cost |
| c | New queries disappeared from Power Query | The failed load discarded them | Re-added through **Recent sources** |
| d | "Connection Timeout Expired ... pre-login handshake" | SQL Server had stopped accepting logins after the memory pressure | Restarted the `MSSQLSERVER` service; the next connection answered in 1 second |
| e | Load was slow overall | Large facts on a small PC | Loaded the model page by page (only the tables a page needs), and closed Power BI completely between heavy loads to free memory |

### 13.4 Data design difficulties

| # | Difficulty | Decision |
|---|---|---|
| a | **Pandemic years.** Realistic 2020 and later data would need many linked scenarios: demand shocks by product line, supplier shutdowns and late deliveries, freight and price spikes, stock-outs and changed customer payment behaviour, all consistent across purchasing, inventory, sales and finance | The data period stops at 31 December 2019. The dashboard shows a stable pre-pandemic decade; pandemic scenarios are a possible later extension |
| b | **Keeping every module consistent.** Sales, stock, purchasing, manufacturing and finance are generated separately but must agree to the cent (for example revenue minus cash received must equal closing AR) | One fixed seed, one generator run for all modules, and the SQL reconciliations in 12.4 after every load |
| c | **Realistic mess without breaking the clean data.** The project needs dirty data for ETL practice but correct numbers for the dashboards | Two outputs from the same run: clean truth files for `DF_ERP` and the dashboards, dirty extracts with an issue log for the cloud-phase ETL |
| d | **Choosing which problems to keep.** Some planted issues, such as pounds mixed with kilograms on receipt lines (DQ15), have no reliable automatic fix | Kept on purpose as cleaning exercises for Phase 4 |
