# DataForge: DataCo US Adaptation Plan

| Version | Status | Date | Related documents |
|---|---|---|---|
| 0.1 | Superseded on 2026-12-17 by [synthetic_data_plan.md](synthetic_data_plan.md): every record is now generated, and DataCo is a calibration source only. Kept for the record of the DataCo findings in section 3.1. The figures in this document were checked against the downloaded DataCo file on 2026-12-13 | 2026-12-13 | a. [business_requirements.md](../requirements/business_requirements.md) version 2.0<br>b. [data_dictionary_and_source_mapping.md](../requirements/data_dictionary_and_source_mapping.md) version 2.1 |

**Purpose:**

a. Record the decision to keep the DataCo Smart Supply Chain dataset as the sales backbone of DataForge, adapted to one fictional sporting-goods company that is based in the United States and sells only to US customers.

b. State every change that the `dfgen` tool makes to the DataCo order history: the date trim, the customer address cleanup, the Puerto Rico remap, the ship-to rule, the nearest-warehouse rule, the product hierarchy cleanup and the added products.

c. List the DataCo values that stay unchanged, so that the order history keeps the patterns of the public dataset.

d. Name the documents and sections that change once the team agrees to the plan.

The plan changes no existing document. [business_requirements.md](../requirements/business_requirements.md) version 2.0 and [data_dictionary_and_source_mapping.md](../requirements/data_dictionary_and_source_mapping.md) version 2.1 still describe five world-market distribution centers and drop the customer address; section 10, "List the document updates that follow team agreement", names what changes in each.

## 1. Define the terms used in this document

| # | Term | Definition |
|---|---|---|
| a | DataCo | The public DataCo Smart Supply Chain dataset (file `DataCoSupplyChainDataset.csv`, 180,519 order lines, CC BY 4.0 license). |
| b | CC BY 4.0 | A Creative Commons license that allows copying and changing a dataset, provided the original is credited and the changes are stated. |
| c | `dfgen` | The project's Python tool that cleans and adapts DataCo and generates the synthetic records. |
| d | Seed | A fixed number that starts the random number generator; the same seed always produces the same output. |
| e | Ship-to address | The address an order is delivered to. |
| f | Distribution center (DC) | A warehouse that holds finished stock and ships customer orders. |
| g | US Census region | One of the four regions the US Census Bureau uses to group states: Northeast, Midwest, South and West. |
| h | State center point | The latitude and longitude of the center of population of a state, published by the US Census Bureau. |
| i | Great-circle distance | The shortest distance between two points on the surface of the earth, calculated from their latitudes and longitudes (the haversine formula). |
| j | Stockout | A demand that cannot be met because the stocking location holds too little stock. |
| k | Sibling product | A new product added to an existing DataCo category, for example a second football cleat model next to the DataCo cleat. |
| l | Provenance | The recorded origin of a row: the `source_system` column (`DATACO` or `SYNTH`) and the `source_record_id` column. |

## 2. State the decision

**Purpose:** summarize what DataForge does with DataCo.

a. DataCo stays the only source of customer orders, order lines and shipments.

b. The company is American: headquarters, plant, procurement and finance are in the United States, every customer has a US address, every order ships to the customer address, and all amounts are in US dollars.

c. The raw DataCo file is never edited. The `dfgen` tool reads the raw file and applies the changes in section 6, "Apply the adaptation rules", with a fixed seed and with rules held in configuration files, so every run produces the same output.

d. The order history keeps the DataCo values listed in section 5, "Keep these DataCo values unchanged". Only geography, the date range and the product on some order lines change.

e. Procurement, inventory, manufacturing and finance data stay synthetic and are generated from the adapted demand, as [data_dictionary_and_source_mapping.md](../requirements/data_dictionary_and_source_mapping.md) section 5 describes.

f. Every adapted row keeps its link to the original DataCo row through the `source_record_id` column, and the project credits DataCo and lists the changes, as the CC BY 4.0 license requires. The correct description of the data is "the public DataCo order history, adapted to a fictional US company".

## 3. Explain why DataCo is adapted

**Purpose:** keep the whole rationale in one place.

### 3.1 Record what the DataCo file shows

| # | Finding | Effect on DataForge |
|---|---|---|
| a | Customer addresses cover only the United States (12,719 customers in 45 states, 571 cities and 974 ZIP codes) and Puerto Rico (7,933 customers, 38 percent of all customers). | The customer base is already American; only the Puerto Rico share needs fixing. |
| b | 7,652 of the 7,933 Puerto Rico customers sit in one city, Caguas. | The Puerto Rico addresses are an artifact of how DataCo was produced, not a real customer base. |
| c | Orders ship to 164 countries in five markets, and the ship-to country does not depend on the customer's address: customers in the United States and in Puerto Rico ship to every market in nearly the same shares. | The ship-to geography carries no business meaning that DataForge needs. |
| d | Each market has orders in only some months: USCA from April 2016 to January 2017, Africa from August 2016 to January 2017, while LATAM, Europe and Pacific Asia cover other spans. | A monthly trend by market would show markets switching on and off, not business change. |
| e | Orders shipped to the United States cover only April to August 2016 (24,840 lines). | Filtering DataCo to US ship-to orders leaves five months, too short for trends, budget comparison or forecasting. |
| f | Volume is steady at about 5,200 lines a month from January 2015 to September 2017, then falls to about 2,100 lines a month from October 2017, when only 8 to 20 products sell each month. | The last four months would look like the company collapsing. |
| g | Only 54 products sell in a typical month, the top 10 products bring 95 percent of sales between January 2015 and September 2017, and 46 of the 118 products have fewer than 100 order lines. | The product range is too narrow for useful product-level analysis. |
| h | The `Latitude` and `Longitude` columns do not match the customer's state: customers in California sit as far east as longitude -83, and one customer in Florida has a positive longitude. | The columns cannot measure distance to a warehouse. |

### 3.2 Explain why the plan adapts DataCo instead of replacing DataCo

a. **Adapting keeps outside patterns.** Order timing, product mix, discounts and delivery delays come from a source outside the team, so the dashboards and the forecasting model find patterns the team did not write. A fully synthetic order history would make the forecast rediscover the seasonality formula the team wrote.

b. **Adapting keeps real cleaning work.** The latin-1 encoding, duplicated columns, inconsistent product hierarchy, ZIP codes without leading zeros and shifted address columns are genuine data-quality issues for the ETL stage.

c. **Adapting costs less design work.** Generating customers, orders and shipments from nothing would add business design, which the project keeps to a minimum in favor of learning the tools.

d. **Adapting gives a US story without losing history.** Remapping geography keeps 33 months of order history, against five months for a US-only filter.

## 4. Describe the company and its network

**Purpose:** fix the sites and the supplier rule that the adapted data assumes.

| # | Site or party | Location | Role |
|---|---|---|---|
| a | Headquarters | United States (state chosen at team review) | Procurement, finance and planning |
| b | Plant | United States (state chosen at team review) | Makes selected equipment products and transfers them to the DCs |
| c | DC West | California | Ships orders for the states nearest to the DC |
| d | DC Central | Texas | Ships orders for the states nearest to the DC |
| e | DC East | New Jersey or Pennsylvania (chosen at team review) | Ships orders for the states nearest to the DC |
| f | DC Southeast | Georgia | Ships orders for the states nearest to the DC |
| g | Suppliers | Mostly the United States; footwear and apparel suppliers in Asia | Supply raw materials and products bought for resale |

The four DC states are a proposal. The nearest-warehouse rule in section 6.6 works for any set of DC locations.

## 5. Keep these DataCo values unchanged

**Purpose:** list the values that `dfgen` copies from DataCo without change.

a. Order identifier, order date and time, order status and payment type.

b. Order line identifier, quantity and discount rate.

c. Customer identifier and customer segment (Consumer, Corporate or Home Office).

d. Ship date, shipping mode, scheduled shipping days, actual shipping days and delivery status.

e. Product, unit price and DataCo profit on every order line that section 6.8 does not reassign.

## 6. Apply the adaptation rules

**Purpose:** state each change `dfgen` makes, in the order `dfgen` applies the changes.

### 6.1 Trim the date range

a. Keep orders dated from 2015-01-01 to 2017-09-30.

b. Exclude the 8,557 order lines dated from 2017-10-01 to 2018-01-31.

c. The kept range holds 171,962 order lines, 57,349 orders, 12,330 customers and 100 products, with sales of about 34.2 million US dollars and a late-delivery share of 54.8 percent.

### 6.2 Clean the customer address

a. Keep `Customer City`, `Customer State` and `Customer Zipcode` as the customer address.

b. Set the customer country to United States for every customer.

c. Store the ZIP code as five-character text and restore the leading zeros: 6,135 order lines carry four-digit ZIP codes (for example `1960` for Massachusetts, which is `01960`), and every Puerto Rico ZIP code has three digits (for example `725`, which is `00725`).

d. Repair the three customers whose address columns are shifted by one column (customer identifiers 14046, 14577 and 17171): `Customer City` holds the state code `CA` and `Customer State` holds the ZIP code. Set the state to `CA`, move the value to the ZIP code, and take the city from other DataCo customers with the same ZIP code.

e. Never load `Customer Fname`, `Customer Lname`, `Customer Email`, `Customer Password` or `Customer Street`. Never load `Latitude` or `Longitude` (section 3.1, row h).

### 6.3 Move the Puerto Rico customers to mainland addresses

a. Build the pool of every city, state and ZIP code combination held by DataCo's US customers, weighted by the number of customers at each combination.

b. Give each Puerto Rico customer one combination drawn from the pool, using the `dfgen` seed and the customer identifier, so the same customer always receives the same address.

c. Every order of a moved customer uses the new address.

d. The customer row keeps the original DataCo customer identifier in `source_record_id`, and the `adaptation_code` column (section 7) records `PR_REMAP`.

### 6.4 Ship every order to the customer address

a. The ship-to city, state and ZIP code of an order are the customer's address after sections 6.2 and 6.3.

b. The DataCo ship-to columns `Market`, `Order Region`, `Order Country`, `Order State`, `Order City` and `Order Zipcode` are not loaded.

### 6.5 Assign US Census regions

a. Hold one row per state in the `config/us_state.csv` file: state code, state name, US Census region and the state center point.

b. Every customer and every order takes the region of the customer's state. Regions serve reporting; they do not decide which DC ships an order.

### 6.6 Ship each order from the nearest DC

a. Hold the latitude and longitude of each DC in the `config/dc_location.csv` file. The database stores no coordinates.

b. `dfgen` calculates the great-circle distance from each state center point to each DC and assigns every state to the nearest DC. The result is held in the `config/state_dc_map.csv` file, so the assignment can be read and checked.

c. Every order ships from the DC assigned to the customer's state.

d. When the assigned DC holds too little stock, the order line is recorded as a stockout. Shipping from the next-nearest DC is future scope (section 9).

### 6.7 Price outbound freight by distance

a. The `ref.freight_rate` rate card holds a cost per unit for each shipping mode and distance band, for example under 500 miles, 500 to 1,000 miles, 1,000 to 1,500 miles and over 1,500 miles. The rate values are set in the data dictionary.

b. The freight cost of a shipment is the quantity shipped times the rate for the shipping mode and the distance band from the shipping DC to the customer's state.

### 6.8 Clean the product hierarchy and add sibling products

a. Trim leading and trailing spaces from product, category and department names.

b. Correct the department of each category through the `config/category_map.csv` file, for example moving Cardio Equipment out of the Footwear department and placing Electronics under one department.

c. Add about 40 to 60 sibling products to existing categories, listed in the `config/added_products.csv` file with name, category and list price. Each list price falls inside the price range of the category's existing DataCo products.

d. Reassign a share of the order lines of the dominant product in each affected category to the category's sibling products, using the `dfgen` seed. Order counts, dates, quantities and delivery outcomes do not change.

e. On a reassigned line, the unit price becomes the sibling product's list price, the discount amount is the DataCo discount rate times the new gross amount, and the profit amount is the DataCo profit ratio of the line times the new net amount, so the line keeps the DataCo margin pattern.

f. A reassigned line keeps the DataCo order line identifier in `source_record_id`, and the `adaptation_code` column records `PRODUCT_REASSIGN`.

## 7. Label adapted rows

**Purpose:** let anyone tell an unchanged DataCo row from an adapted one.

a. Rows read from DataCo keep `source_system = 'DATACO'` and the DataCo identifier in `source_record_id`, whether or not `dfgen` adapted the row.

b. The `sales.customer` and `sales.sales_order_line` tables gain one column, `adaptation_code`, a code with three values: `NONE` (unchanged), `PR_REMAP` (customer moved from Puerto Rico, section 6.3) and `PRODUCT_REASSIGN` (line moved to a sibling product, section 6.8).

c. Sibling products are `ref.item` rows with `source_system = 'SYNTH'`.

## 8. List the analyses the adapted data supports

**Purpose:** show what the business gains from the plan.

a. Revenue, profit and customer count by state, city and US Census region, including a map visual in Power BI.

b. The DC that serves each state, freight cost per order, and late-delivery rate by DC.

c. Stock levels at each DC against the demand of the states the DC serves, and stockouts by DC.

d. Monthly trends of sales and delivery performance over 33 continuous months, and demand forecasting by product.

e. Product and category analysis over a wider product range.

## 9. List the future scope

**Purpose:** record what the plan leaves out.

| # | Item | Why the item waits |
|---|---|---|
| a | Shipping from the next-nearest DC when the nearest DC has a stockout, at extra freight cost and delay | Requires the inventory simulation to move stock between DCs |
| b | Distance measured from the customer ZIP code instead of the state center point | Requires a ZIP code location file; state-level distance is enough for DC assignment |
| c | International customers and markets | The company sells only in the United States in the first release |

## 10. List the document updates that follow team agreement

**Purpose:** name what changes in the existing documents once the team agrees to the plan.

| # | Document and section | Change |
|---|---|---|
| a | [business_requirements.md](../requirements/business_requirements.md), section 2.1 "Describe the company" | US headquarters, plant and four DCs; US customers only; the nearest-DC rule |
| b | [business_requirements.md](../requirements/business_requirements.md), activity dates | 2015-01-01 to 2017-09-30 instead of 2015-01-01 to 2018-01-31 |
| c | [business_requirements.md](../requirements/business_requirements.md), dashboards | Revenue and customers by state, and performance by DC |
| d | [business_requirements.md](../requirements/business_requirements.md), future scope | The items in section 9 |
| e | [data_dictionary_and_source_mapping.md](../requirements/data_dictionary_and_source_mapping.md), section 4.1 "Keep 29 columns" | Rows r to v (`Market`, `Order Region`, `Order Country`, `Order State`, `Order City`) leave the kept list; customer city, state and ZIP code join the kept list |
| f | [data_dictionary_and_source_mapping.md](../requirements/data_dictionary_and_source_mapping.md), section 4.2 "Drop 24 columns" | Rows o to r leave the dropped list; the ship-to columns join the dropped list |
| g | [data_dictionary_and_source_mapping.md](../requirements/data_dictionary_and_source_mapping.md), section 4.3 "Apply the DataCo reading rules" | The rules in sections 6.1 to 6.3 replace the Spanish country-name translation |
| h | [data_dictionary_and_source_mapping.md](../requirements/data_dictionary_and_source_mapping.md), section 5.1 "Master and reference data" | `ref.location` holds five rows (the plant and four DCs) with a state code instead of a market; `ref.freight_rate` uses distance bands instead of markets |
| i | [data_dictionary_and_source_mapping.md](../requirements/data_dictionary_and_source_mapping.md), section 6 "Apply the identity and provenance rules" | The `adaptation_code` column in section 7 |

## 11. List the open points for team review

| # | Point | Proposal |
|---|---|---|
| a | State of the headquarters and the plant | One state, chosen by the team |
| b | DC locations | California, Texas, New Jersey or Pennsylvania, and Georgia |
| c | Number of sibling products | 40 to 60 |
| d | Share of order lines moved to sibling products | Set in `config/added_products.csv` per category |
| e | Freight distance bands and rates | Set in the data dictionary |

## 12. List the reference sources

a. DataCo Smart Supply Chain for Big Data Analysis, Mendeley Data, CC BY 4.0: https://data.mendeley.com/datasets/8gx2fvg2k6/5

b. US Census Bureau, Centers of Population by state: https://www.census.gov/geographies/reference-files/time-series/geo/centers-population.html

c. US Census Bureau, Census regions and divisions of the United States: https://www.census.gov/geographies/reference-maps/2010/geo/2010-census-regions-and-divisions-of-the-united-states.html
