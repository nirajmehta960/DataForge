# Financial Performance Dashboard: Page-by-Page Walkthrough

**Purpose:**

a. Explain each of the six visible pages of the finance dashboard (`P&L Overview`, `Margin Drivers`, `Costs & Operating Expenses`, `Budget vs Actual`, `AR AP Ageing`, `Cash Flow`): the business question the page answers, every chart on the page, the fact and dimension tables behind each chart, and what each chart shows in plain words.

b. State the outcome each page shows for the 2010 to 2019 operating period, with the figures read from the built report.

c. Record three reconciliations that tie the pages to each other, so a reviewer can confirm the numbers are consistent without opening SQL.

d. List the differences between the built report and [02_finance_dashboard_plan.md](02_finance_dashboard_plan.md), with a suggested fix for each.

Part of the [Power BI Master Plan](README.md). Every section is reference; nothing here requires action except the suggested fixes in section 10.

| # | Metadata | Value |
|---|---|---|
| a | Owner role | Finance lead (reviewer: supply chain lead for the freight, expedite and inventory items) |
| b | Source plan | [02_finance_dashboard_plan.md](02_finance_dashboard_plan.md) |
| c | Period shown | 2010 to 2019, set by the report filter `'Dim Date'[is_operating_period] = "2010-2019 Operating"` |
| d | Measure table | `_Measures_Finance` |
| e | Amounts | US dollars. `M` means millions and `K` means thousands. |

---

## 1. Terms and tables used on the dashboard

### 1.1 How the data is organised

The dashboard reads a star schema: a set of **fact tables** surrounded by **dimension tables**.

a. A **fact table** records business events and holds the numbers that get added up, such as an order line's sales amount or a payment's amount.

b. A **dimension table** describes the who, what, where and when of each event, such as the product, the customer, the department or the date. Charts use dimension columns to slice and filter the numbers.

c. In Power BI each table is named in plain words (`Fact Sales Order Line`) and reads the matching reporting view in the warehouse (`rpt.vw_fact_sales_order_line`).

### 1.2 Fact tables used by the finance dashboard

| # | Fact table | One row is | Numbers used on the dashboard |
|---|---|---|---|
| a | `Fact Sales Order Line` | One customer order line | Revenue, COGS, gross profit, discounts |
| b | `Fact Shipment` | One shipped customer order | Freight cost |
| c | `Fact Purchase Order` | One purchase order to a supplier | PO expedite cost |
| d | `Fact Stock Transfer` | One stock transfer from a plant to a distribution centre | Transfer expedite cost |
| e | `Fact Operating Expense` | One department, month and expense category | Operating expenses |
| f | `Fact Budget` | One department, month and budget type | Operating budget and purchasing budget |
| g | `Fact Supplier Invoice Line` | One supplier invoice line | Supplier spend (duplicate invoices excluded) |
| h | `Fact Procure To Pay` | One purchase order line, with its receipts and invoices to date | Committed spending (orders placed but not yet invoiced) |
| i | `Fact Open Item Monthly` | One unpaid invoice at one month end (`AR` for customers, `AP` for suppliers) | AR and AP outstanding, overdue amounts, ageing, DSO and DPO |
| j | `Fact Customer Receipt` | One payment received from a customer | Cash received, days to collect |
| k | `Fact Supplier Payment` | One payment made to a supplier | Cash paid to suppliers, days to pay |

### 1.3 Dimension tables used by the finance dashboard

| # | Dimension table | Describes | Columns used on the dashboard |
|---|---|---|---|
| a | `Dim Date` | The calendar | `year`, `month_name`, `year_month`, `is_operating_period` |
| b | `Dim Item` | Products | `item_name`, `category_name`, `product_department_name` |
| c | `Dim Customer` | Customers | `customer_code`, `segment` (`CONSUMER`, `BUSINESS`, `INSTITUTION`), `region` |
| d | `Dim Geography` | US states and regions where orders ship | `region` |
| e | `Dim Department` | The six internal departments | `department_name` |
| f | `Dim Expense Category` | Kinds of operating expense | `expense_category` (`SALARIES`, `RENT`, `UTILITIES`, `OTHER`) |
| g | `Dim Budget Type` | Kinds of budget | `budget_type` (`OPERATING`, `PURCHASING`) |
| h | `Dim Purchase Profile` | Purchase order status | `is_open` (used to find orders not yet invoiced) |
| i | `Dim Ageing Bucket` | How late an unpaid invoice is | `bucket_name` (`Current`, `1-30 Days`, `31-60 Days`, `61-90 Days`, `90+ Days`) |

### 1.4 Helper table

a. `Ref P&L Bridge` is a small table built inside Power BI, not loaded from the warehouse. The table lists the income-statement steps (Revenue, COGS, Gross Profit, Freight Cost, Expedite Cost, Operating Expenses, Net Profit) in order, so the waterfall chart and the P&L matrix can show one row per step.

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
| a | Six headline cards | Card | `Fact Sales Order Line` (Revenue, COGS, Gross Profit, Gross Margin %); `Fact Operating Expense` (OpEx); Net Profit also uses `Fact Shipment`, `Fact Purchase Order` and `Fact Stock Transfer` | `Dim Date` | The six ten-year totals at a glance: what came in, what the goods cost, what the company spent and what was left. |
| b | P&L Bridge: Revenue to Net Profit | Waterfall chart | `Fact Sales Order Line` (Revenue, COGS), `Fact Shipment` (freight), `Fact Purchase Order` and `Fact Stock Transfer` (expedite), `Fact Operating Expense` (OpEx) | `Dim Date`; `Ref P&L Bridge` (helper table that lists the steps) | Starts with revenue (green) and subtracts each cost (red) to land on net profit (navy). The taller a red bar, the bigger the cost. |
| c | Revenue, Net Profit and Net Profit Margin % by year | Combo chart (columns and a line) | Same facts as the waterfall | `Dim Date` (year) | Bars: revenue and net profit each year. Line: the share of revenue kept as profit, so the reader sees whether profit keeps pace with sales. |
| d | Line items by years matrix | Matrix | Same facts as the waterfall | `Dim Date` (year); `Ref P&L Bridge` (rows) | A small income statement: every line item for every year, with exact figures. |

### 3.2 Outcome

a. **Full-period result:** Revenue 452,295,941.34, COGS 274,860,609.80, gross profit 177,435,331.54 (gross margin 39.23%), freight 45,710,179.92, expedite 1,754,324.98, OpEx 52,830,600.04 and net profit 77,140,226.60 (net margin 17.06%).

b. **Where each revenue dollar goes (waterfall):** COGS takes 60.8 cents, OpEx 11.7 cents, freight 10.1 cents and expedite 0.4 cents, leaving 17.1 cents of net profit. Freight is almost as large as all six departments' OpEx, so freight is a cost lever as important as overhead.

c. **Revenue trend (combo chart):** Revenue dipped 3.5% in 2011, recovered slowly to 2013, then grew every year, with the fastest growth in 2018 and 2019 (about 9.9% each year).

d. **Profitability trend:** Net profit margin fell from 21.6% in 2010 to 18.8% in 2011, then drifted down to a low of 15.6% in 2018 before a small recovery to 16.2% in 2019. Net profit in dollars did not pass the 2010 level (8.43M) until 2019 (9.52M), although revenue was 38% higher by 2018.

e. **Margin bridge 2010 to 2019:** net margin fell 5.4 points. Gross margin explains 4.0 points, freight 0.9 points (9.6% to 10.5% of revenue) and OpEx 0.8 points (10.5% to 11.3% of revenue); lower expedite cost gave back 0.25 points.

---

## 4. Page 2: Margin Drivers

**Business question:** Which product departments and products drive gross margin, and is margin improving or declining?

### 4.1 Visuals on the page

| # | Chart | Chart type | Fact tables (where the numbers come from) | Dimension tables (how the numbers are sliced) | What the chart shows |
|---|---|---|---|---|---|
| a | Region and segment slicers | Dropdown slicer | None | `Dim Geography` (region), `Dim Customer` (segment) | Filters every chart on the page to one region or one customer type. |
| b | Revenue and Gross Profit by Department | Clustered bar chart | `Fact Sales Order Line` | `Dim Item` (product department) | Sales and gross profit side by side for each of the four product departments. |
| c | Product Profitability | Scatter chart | `Fact Sales Order Line` | `Dim Item` (product, product department as colour) | One dot per product. Further right means the product sells more; higher means the product keeps more margin. Dots low and to the right are big sellers with thin margins. |
| d | Gross Margin % by year_month | Line chart | `Fact Sales Order Line` | `Dim Date` (year_month) | Gross margin % every month, showing the long-term trend and month-to-month swings. |
| e | Gross margin % by department and year | Matrix with colour scale (heatmap) | `Fact Sales Order Line` | `Dim Item` (department, then category), `Dim Date` (year) | Margin % per department per year. Red cells are low margin and green cells high margin. |

### 4.2 Outcome

a. **Volume and margin do not line up.** American Team Sports is the largest department (about 156M revenue) but has the lowest margin (34.84%, about 54M gross profit). Strength Equipment sells about 39M less (about 117M) yet earns almost the same gross profit (about 52M) at the highest margin, 44.20%. Athletic Footwear and Apparel (38.77%) and Cardio and Fitness Accessories (40.85%) each bring in about 90M of revenue.

b. **Every department lost margin over the decade (heatmap):** American Team Sports 37.81% to 34.05% (minus 3.8 points), Athletic Footwear and Apparel 42.65% to 37.72% (minus 4.9 points), Cardio and Fitness Accessories 42.81% to 40.18% (minus 2.6 points) and Strength Equipment 46.47% to 42.92% (minus 3.6 points). The company total fell from 42.21% to 38.20%. Because the decline appears in all departments, the cause is broad (purchase cost inflation or discounting), not one product line.

c. **Monthly trend:** Gross margin started near 45% in early 2010, dropped below 40% within 2010, and since then moves between about 38% and 42% with swings of up to 2 points between months.

d. **Product-level view (scatter):** most products sell under 5M over the period and earn 30% to 48% margin. Two products sell over 20M at about 43% to 44% margin (one Strength Equipment, one Cardio and Fitness Accessories) and are the most valuable items. Several American Team Sports products sit at 26% to 33% margin while selling 3M to 18M; the low-margin American Team Sports products are the first candidates for a price or supplier-cost review.

---

## 5. Page 3: Costs & Operating Expenses

**Business question:** Where are operating expenses, outbound freight and expedite costs going?

### 5.1 Visuals on the page

| # | Chart | Chart type | Fact tables (where the numbers come from) | Dimension tables (how the numbers are sliced) | What the chart shows |
|---|---|---|---|---|---|
| a | Year slicer | Dropdown slicer | None | `Dim Date` (year) | Narrows the page to one year. |
| b | Four cost cards | Card | `Fact Operating Expense` (OpEx), `Fact Shipment` (freight), `Fact Purchase Order` (PO expedite), `Fact Stock Transfer` (transfer expedite) | `Dim Date` | Totals of the four cost pools that sit below gross profit. |
| c | OpEx by Category | Stacked column chart | `Fact Operating Expense` | `Dim Date` (year), `Dim Expense Category` | Each year's OpEx as one bar, split into salaries, rent, utilities and other. |
| d | Operating Expenses by department_name | Bar chart | `Fact Operating Expense` | `Dim Department` | Ranks the six departments from most to least expensive. |
| e | Freight Cost and Expedite Cost by year_month | Line chart (two lines) | `Fact Shipment` (freight); `Fact Purchase Order` and `Fact Stock Transfer` (expedite) | `Dim Date` (year_month) | Monthly shipping cost against monthly rush charges. Spikes in the gold line are months with many rushed orders. |
| f | Department cost matrix | Matrix | `Fact Operating Expense` | `Dim Department`, `Dim Expense Category`, `Dim Date` | Each department's OpEx, its growth against the previous year and its share of total OpEx. |

### 5.2 Outcome

a. **Cost pools 2010 to 2019:** OpEx 52.83M, freight 45.71M, PO expedite 1.01M and transfer expedite 748.35K. Expedite is small (0.4% of revenue), so rush charges are not a material profit issue.

b. **Salaries dominate OpEx.** In 2013, salaries were 3,410,755.35 of 4,796,112.24 OpEx (71%). Rent is the second category, followed by other and utilities. Salaries also grow fastest, which drives the 63% rise in total OpEx from 4.10M (2010) to 6.68M (2019).

c. **Department ranking:** Manufacturing 15,013,024.11 (28.42%), Warehouse and Inventory 12,650,365.92 (23.95%), Sales 8,964,204.54 (16.97%), Finance 5,808,231.70 (10.99%), Supply Chain and Logistics 5,599,388.95 (10.60%) and Procurement 4,795,384.82 (9.08%). The two operational departments together are 52% of OpEx.

d. **Freight and expedite trend:** monthly freight runs between about 0.25M and 0.45M with peaks in high-demand months; expedite cost stays near zero with short spikes, which matches occasional rushed purchase orders and transfers.

e. **Read the `OpEx YoY %` column with care.** With the year slicer on `All`, every department shows about 14% to 15%. The figure compares 2010 to 2019 with 2010 to 2018, not one year with the previous year (see section 10, item b). Select a single year to read real year-over-year growth.

---

## 6. Page 4: Budget vs Actual

**Business question:** Is every department within its operating budget, and is purchasing within its budget once open commitments are counted?

### 6.1 Visuals on the page

| # | Chart | Chart type | Fact tables (where the numbers come from) | Dimension tables (how the numbers are sliced) | What the chart shows |
|---|---|---|---|---|---|
| a | Four cards | Card | `Fact Budget`, `Fact Operating Expense`, `Fact Supplier Invoice Line` (supplier spend), `Fact Procure To Pay` (open orders) | `Dim Budget Type`, `Dim Purchase Profile`, `Dim Date` | The budget position in one row: planned OpEx, actual OpEx, the gap in %, and how much of the purchasing budget was used. |
| b | Operating Budget and Operating Expenses by department_name | Clustered bar chart | `Fact Budget`, `Fact Operating Expense` | `Dim Department`, `Dim Budget Type` (operating only) | Planned (navy) against actual (gold) OpEx per department. A gold bar longer than its navy bar means over budget. |
| c | Purchasing Budget vs Spend + Commitments | Stacked column chart with a line | `Fact Supplier Invoice Line` (spend), `Fact Procure To Pay` (committed), `Fact Budget` (budget) | `Dim Date` (year), `Dim Purchase Profile` (open orders only), `Dim Budget Type` (purchasing only) | Bars: money already billed by suppliers plus orders not yet billed. Line: the purchasing budget. A bar above the line means over budget. |
| d | Operating Variance % and Purchasing Utilization % Trend | Line chart (two axes, 100% reference line) | Same facts as visuals b and c | `Dim Date` (year) | Year by year, how far OpEx was from plan (gold) and how much of the purchasing budget was used (navy). |
| e | Department variance table | Table | `Fact Budget`, `Fact Operating Expense` | `Dim Department` | Exact budget, actual and gap for each department. Negative numbers mean overspend. |

### 6.2 Outcome

a. **Operating budget:** budget 52,366,628.85 against actual 52,830,600.04, a variance of minus 463,971.19 (minus 0.89%). The overspend is small but consistent.

b. **Every department is over budget:** Procurement minus 1.30%, Finance minus 1.24%, Supply Chain and Logistics minus 1.23%, Sales minus 1.19%, Manufacturing minus 0.66% and Warehouse and Inventory minus 0.47%. The largest overspend in dollars is Sales (minus 105,521.31) and Manufacturing (minus 98,202.31).

c. **Trend:** 2010 is the only year under the operating budget (about plus 1%). From 2011 the variance stays between about minus 0.4% and minus 1.8%, with the worst year in 2018.

d. **Purchasing:** supplier spend plus commitments used 101.61% of the purchasing budget across the period. Utilization swings between about 93% (2012) and about 108% (2019). Committed spending appears only in 2019, because open purchase orders exist only at the end of the data period; the 2019 column rises above the budget line.

e. **Implication:** budgets are set close to actual spend, so variances are small. The pattern of every department overspending every year from 2011 suggests the budget growth assumption is slightly lower than real cost growth (mainly salaries, section 5.2 b).

---

## 7. Page 5: AR AP Ageing

**Business question:** How much do customers owe the company, how much does the company owe suppliers, and how old are the open balances?

### 7.1 Visuals on the page

| # | Chart | Chart type | Fact tables (where the numbers come from) | Dimension tables (how the numbers are sliced) | What the chart shows |
|---|---|---|---|---|---|
| a | Year and month slicers | Dropdown and tile slicers | None | `Dim Date` (year, month) | Picks the month end at which balances are read. |
| b | Four cards | Card | `Fact Open Item Monthly` (one row per unpaid invoice per month end; `AR` rows for customers, `AP` rows for suppliers) | `Dim Date`, `Dim Ageing Bucket` | What customers owe the company, what the company owes suppliers, and how much of each is late, at the chosen month end. |
| c | AR Ageing by Customer Segment | Stacked column chart | `Fact Open Item Monthly` (AR rows) | `Dim Ageing Bucket`, `Dim Customer` (segment), `Dim Date` | Money owed by customers, grouped by how late the money is, and split by customer type. |
| d | AP Ageing | Column chart | `Fact Open Item Monthly` (AP rows) | `Dim Ageing Bucket`, `Dim Date` | Money owed to suppliers, grouped by how late the money is. |
| e | AR Overdue and AP Overdue by year_month | Line chart | `Fact Open Item Monthly` | `Dim Date` (year_month), `Dim Ageing Bucket` | Late money at every month end from 2010 to 2019: customers (navy) against suppliers (gold). |
| f | Top 10 Customers by Overdue Balance | Table (Top N filter) | `Fact Open Item Monthly` (AR rows) | `Dim Customer` (code, segment, region), `Dim Ageing Bucket` | The ten customers with the most late money: the accounts to chase first. |

### 7.2 Outcome

The screenshot has `Month = January` and `Year = All`. AR and AP are month-end snapshots, so the report takes the latest January month end in the data, **31 January 2019**.

a. **AR:** 5.64M outstanding, of which 244.90K (4.3%) is overdue. About 2.5M of the current balance is owed by `BUSINESS` customers and about 2.9M by `INSTITUTION` customers. `CONSUMER` customers never appear because they pay when they order.

b. **AP:** 2.95M outstanding, of which 47.01K (1.6%) is overdue. The company pays suppliers more reliably than customers pay the company.

c. **Ageing:** only the `Current` and `1-30 Days` buckets hold balances. No customer or supplier invoice is ever more than 30 days past due in the data period, so there is no bad-debt risk to report. The three older buckets stay on the axis on purpose, to show the buckets are empty.

d. **Trend:** AR overdue moves between about 0.1M and 0.35M per month end, with no upward drift. AP overdue is lower (0 to about 0.15M) and is zero in some months, which shows as gaps in the gold line.

e. **Concentration:** the top 10 customers hold 101,490.04 of overdue AR, 41% of all overdue AR at 31 January 2019. Each of the top accounts is 100% overdue (the whole open balance is past due), and most are `INSTITUTION` customers; the largest is `C0054654` (Northeast, 21,121.09).

---

## 8. Page 6: Cash Flow

**Business question:** How much cash came in and went out, and how fast does the company collect from customers and pay suppliers?

### 8.1 Visuals on the page

| # | Chart | Chart type | Fact tables (where the numbers come from) | Dimension tables (how the numbers are sliced) | What the chart shows |
|---|---|---|---|---|---|
| a | Five cards | Card | `Fact Customer Receipt` (cash in); `Fact Supplier Payment` and `Fact Operating Expense` (cash out); DSO uses `Fact Open Item Monthly` and `Fact Sales Order Line`; DPO uses `Fact Open Item Monthly` and `Fact Supplier Invoice Line` | `Dim Date`, `Dim Customer` (DSO leaves out consumers) | Cash in, cash out, the difference, and the number of days to collect from customers (DSO) and to pay suppliers (DPO). |
| b | Cash In vs Cash Out with Cumulative Net Cash | Combo chart (columns and a line) | `Fact Customer Receipt`, `Fact Supplier Payment`, `Fact Operating Expense` | `Dim Date` (year) | Bars: cash received (navy) and cash paid (gold) each year. Line: the running total of cash kept since 2010. |
| c | Working Capital Cycle: DSO vs DPO | Line chart | `Fact Open Item Monthly`, `Fact Sales Order Line`, `Fact Supplier Invoice Line` | `Dim Date` (year_month), `Dim Customer` | Every month, days to collect from customers (navy) against days to pay suppliers (gold). The gap between the lines is the time suppliers effectively fund the business. |
| d | Average Days to Collect by Customer Segment | Bar chart | `Fact Customer Receipt` | `Dim Customer` (segment) | How many days each customer type takes to pay after being invoiced. |
| e | Yearly table | Table | `Fact Customer Receipt`, `Fact Supplier Payment`, `Fact Operating Expense` | `Dim Date` (year) | Exact yearly cash in, cash out, net cash and average payment days. |

### 8.2 Outcome

a. **Cash totals 2010 to 2019:** cash received 447,527,144.11, cash paid 293,422,738.01 and net cash flow 154,104,406.10. Net cash flow is positive in every year, and the cumulative line rises steadily.

b. **Growth:** cash received grew from 39.56M in 2013 to 58.76M in 2019, in line with revenue. Net cash flow in 2019 was 20.84M.

c. **Working-capital cycle:** DSO is 31.93 days and DPO is 51.41 days at December 2019. The company collects from credit customers about 20 days before paying suppliers, so suppliers effectively fund part of the sales cycle. Both lines are stable over the decade (DSO about 30 to 45 days, DPO about 45 to 65 days).

d. **Collection by segment:** `BUSINESS` and `INSTITUTION` customers pay in about 32 days, consistent with 30-day terms. `CONSUMER` customers show 0 days because they pay at order. The yearly table's average of about 12 days blends all three segments, so the consumer zeros pull the average down.

e. **Payment to suppliers:** suppliers are paid in about 50 days on average (49.80 across the period).

f. **Net cash flow is not the same as cash profit.** `[Monthly Cash Paid]` covers supplier payments and OpEx only. Freight and expedite costs (47.46M together) are not in the cash paid figure, so net cash flow is higher than a full operating cash flow would be. Section 9.3 shows the full bridge.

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
| a | All | Numbers use Indian digit grouping (`3,89,58,046.35` instead of `38,958,046.35`), because the report follows the Windows regional setting of the PC that built the report. | In Power BI Desktop, open **File, Options and settings, Options, Current file, Regional settings** and set the locale to **English (United States)**. |
| b | Costs & Operating Expenses | `[OpEx YoY %]` shows about 14.5% when the year slicer is `All`. `SAMEPERIODLASTYEAR` shifts the whole 2010 to 2019 range back one year, and the report filter removes 2009, so the measure compares 2010 to 2019 with 2010 to 2018. | Return BLANK unless one year is selected: wrap the `RETURN` expression of `[OpEx YoY %]` in `IF ( HASONEVALUE ( 'Dim Date'[year] ), ... )`. |
| c | Cash Flow | The DSO vs DPO line chart runs from 2019 on the left to 2016 on the right (descending). | In the visual's **More options, Sort axis** menu, sort by `year_month` ascending. |
| d | AR AP Ageing | With `Year = All`, the snapshot silently uses the latest selected month (31 January 2019). The AP Overdue line also breaks in months with no overdue AP. | Add a subtitle measure such as `"Balances as at " & FORMAT ( LOOKUPVALUE ( 'Dim Date'[full_date], 'Dim Date'[date_key], [_Selected Month End Key] ), "d mmm yyyy" )`, and plot `COALESCE ( [AP Overdue], 0 )` in the trend line. |
| e | Margin Drivers | The plan (section 4.2) includes the `P_Discount_Shift` What-If slider, the `FP_Fin_Dimension` field parameter, a simulated-margin line and bubble size by gross profit. The built page uses region and segment slicers instead, and the scatter has no axis titles. | Either build the simulator and field parameter, or update section 4.2 of the plan to match the built page. Add axis titles `Revenue` and `Gross Margin %` to the scatter. |
| f | Cash Flow | `[Monthly Cash Paid]` excludes freight and expedite cost (47.46M), so `[Net Cash Flow]` overstates operating cash (section 9.3). | Finance lead to decide: rename the card to "Net Cash Flow (suppliers and OpEx)", or add freight and expedite to the measure. A change to the KPI definition after gate D5 needs an architecture decision record in `docs/adr/`. |
| g | Budget vs Actual | The plan asks for red and green bars by variance and a status icon column in the variance table (section 4.4). The built page uses navy and gold bars and no status icon. | Add conditional formatting on `[Operating Variance %]`: green at 0% or above, amber from minus 5% to 0%, red below minus 5%. |
| h | P&L Overview | The plan's matrix uses time-intelligence columns (current, prior year, year-over-year %, year to date); the built matrix uses one column per year. | Keep the built layout (one column per year reads well for a ten-year view) and update section 4.1 d of the plan, or add the year-over-year columns as a second matrix. |
| i | Cash Flow | The `CONSUMER` bar in the collection chart is 0 and therefore invisible. | Turn on data labels so the 0 is shown. |
