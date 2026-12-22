# DataForge: Synthetic Data Plan

| Version | Status | Date | Related documents |
|---|---|---|---|
| 0.3 | Proposed, pending team review. Simplified to 2010-01-01 to 2019-12-31 with no macro events (no COVID-19, no tariffs, no forced sourcing shift) and simple synthetic price drift instead of downloaded price indexes. Replaces [dataco_us_adaptation_plan.md](dataco_us_adaptation_plan.md). The DataCo figures in section 12 were measured on the downloaded file on 2026-12-17 and reproduced by `notebooks/dataco_calibration.py` on 2026-12-18 | 2026-12-19 | a. [erp_data_model.md](../data-model/erp_data_model.md) version 0.1<br>b. [business_requirements.md](../requirements/business_requirements.md) version 2.0<br>c. [data_dictionary_and_source_mapping.md](../requirements/data_dictionary_and_source_mapping.md) version 2.1 |

**Purpose:**

a. Record the decision that the `dfgen` tool generates every record of the project for one fictional US company that makes strength equipment and sells fitness and American team-sports products, from 2010-01-01 to 2019-12-31.

b. Define the company, the product catalogue, the sites, the customers and the suppliers that the generated data describes.

c. Define how `dfgen` generates balanced, realistic demand with growth, seasonality, regional preferences and segments, how prices drift smoothly over time from simple 2019 anchors without external macro events or downloaded indexes, and how supply, manufacturing, stock and money follow from the demand.

d. Define the two outputs of every `dfgen` run: a clean truth dataset, used only to verify the ETL, and dirty source extracts, which the ETL loads and cleans.

e. List every planted data-quality issue, with the rate, the location and the cleaning the ETL must apply.

f. State the DataCo figures used for calibration, the volumes expected, the checks that prove a run is correct, and the documents that change once the team agrees.

The plan describes what the data must look like, not the code. The `dfgen` code is specified in the phase file that builds the generator. The tables and columns are defined in [erp_data_model.md](../data-model/erp_data_model.md); the plan does not repeat column definitions.

## 1. Define the terms used in this document

| # | Term | Definition |
|---|---|---|
| a | Synthetic data | Data produced by a program to look like business data, rather than collected from a real business. |
| b | Calibration | Setting the generator's numbers (shares, averages, ranges) from a real or public source, so the output looks realistic. |
| c | DataCo | The public DataCo Smart Supply Chain dataset, used in the plan only as a calibration source. No DataCo row is loaded. |
| d | Seed | A fixed number that starts the random number generator. The same seed always produces the same data. |
| e | Truth dataset | The clean, complete and consistent output of `dfgen`, one file per table of the data model. The ETL never reads the truth dataset; tests compare the ETL result with the truth. |
| f | Source extract | A file shaped like an export from one of the company's operational systems. Extracts contain planted data-quality issues. |
| g | Data-quality issue | A defect in the data itself, such as a duplicate row, a missing value or a wrong format, which the ETL must detect and clean. |
| h | Business exception | A real business event that the dashboards must show, such as a late delivery, a supplier invoice above the purchase order price or a stockout. A business exception is correct data and is never cleaned away. |
| i | Seasonality index | A number per month that scales demand: 1.0 is an average month, 1.4 is 40 percent above average. |
| j | Demand shock | A sudden, large change in demand caused by an outside event. |
| k | Lead time | The days from placing a purchase order to receiving the goods. |
| l | Reorder point | The stock level at which a new purchase order, production order or transfer is raised. |
| m | Backorder | A customer order that waits because the distribution center has too little stock to ship the order complete. |
| n | Bill of materials (BOM) | The list of raw materials, with quantities, needed to make one unit of a product. |
| o | Moving weighted average cost | Each receipt recalculates the average unit cost of an item at a site, and every issue uses the current average. |
| p | Three-way match | The check that a supplier invoice agrees with the purchase order and with the quantity accepted at receipt. |
| q | Quarantine | Setting aside a row that fails a cleaning rule, with the reason, instead of loading the row. |
| r | Price drift | A simple synthetic annual percentage change (with mild monthly noise) used to move prices over time without external economic data. |

## 2. State the decision

**Purpose:** summarize what the project generates and how the generated data is used.

a. Every record is synthetic and comes from `dfgen`. DataCo supplies calibration figures only (section 12).

b. The data covers 120 continuous months, from 2010-01-01 to 2019-12-31. Opening stock is dated 2009-12-31.

c. The company is American. Headquarters, the plant, procurement and finance are in the United States, every customer has a US address, and all amounts are in US dollars.

d. Demand is balanced (section 6.1): every month, state, segment and product has enough data for analysis, and no single product, state or period dominates.

e. No external macro events are simulated. Tariffs, COVID-19, supply disruptions, inflation spikes and forced sourcing shifts are excluded so the team focuses engineering effort on data engineering, analytics and AI/ML rather than replicating macroeconomic history.

f. Every run writes a clean truth dataset and a set of dirty source extracts from the same seed (section 9). The ETL loads only the extracts. Tests compare the ETL result with the truth.

g. Prices start from plausible 2019 market levels and move over time using simple synthetic annual drift plus mild noise (section 5 and section 6.7), so runs are self-contained and never depend on external price-index downloads.

## 3. Explain why the project generates all data

**Purpose:** keep the whole rationale in one place.

a. **DataCo has artifacts that would mislead analysis.** Customers are clustered in one Puerto Rico city, sales markets switch on and off by month, volume halves in the last four months, ten products bring 95 percent of sales, and the distributions themselves are machine-made: First Class orders are late 95 percent of the time, and discount rates are spread evenly over 18 fixed values (section 12).

b. **A generator gives full control of time and balance.** Ten continuous years (2010 to 2019) give clean trend, seasonality, inventory and forecasting data without external macro shocks.

c. **A US fitness and team-sports company is easy to discuss.** Strength manufacturing, seasonal team sports and multi-country sourcing are straightforward supply chain scenarios, while the project stays focused on data engineering and AI/ML rather than macroeconomic accuracy.

d. **Planted, logged data-quality issues make cleaning measurable.** Because the truth dataset and the issue log exist, the team can prove how many issues the ETL found and whether the cleaned data matches the truth.

e. **The known limitation is stated openly.** Patterns in synthetic data come from the generator's rules, so analysis rediscovers the same rules. The plan reduces the effect with random noise, several overlapping drivers (growth, seasonality, region, segment, events) and forecasting tests on years the model never saw. The project never presents a generated pattern as a finding about the real market.

## 4. Describe the company

**Purpose:** fix the business that the data describes.

### 4.1 State what the company does

a. Makes strength equipment (dumbbells, kettlebells, weight plates, barbells, benches and racks) in one US plant, from steel bought from US mills and from cast iron, natural rubber, hardware and bearings imported from Asia.

b. Buys cardio machines, fitness accessories, American team-sports equipment, athletic footwear and apparel from US and Asian suppliers, and resells the products unchanged.

c. Holds finished stock in four US distribution centers (DCs) and ships every customer order from the DC nearest to the customer's state.

d. Sells to individuals, businesses and institutions across all US states.

e. Runs six departments: Procurement, Warehouse and Inventory, Manufacturing, Supply Chain and Logistics, Sales, and Finance.

### 4.2 List the sites

| # | Site | Code | State | Role |
|---|---|---|---|---|
| a | Plant | PLANT | Ohio | Makes strength equipment, holds raw materials and transfers finished goods to the DCs |
| b | DC West | DC_WEST | California | Stores and ships finished products |
| c | DC Central | DC_CENTRAL | Texas | Stores and ships finished products |
| d | DC East | DC_EAST | Pennsylvania | Stores and ships finished products |
| e | DC Southeast | DC_SOUTHEAST | Georgia | Stores and ships finished products |

Headquarters is in Ohio, next to the plant. Every state is assigned to the DC with the shortest distance; `dfgen` writes the assignment to the `ref.service_area` table.

## 5. Define the product catalogue

**Purpose:** fix what the company makes and sells, so the generated items, bills of materials and suppliers agree.

### 5.1 List the product departments and categories

| # | Product department | Category | Products | Make or buy | Supplier origin | Selling price in 2019 (US dollars) |
|---|---|---|---|---|---|---|
| a | Strength Equipment | Dumbbells and Kettlebells | 8 | Make | Castings from China and India, natural rubber from Thailand and Malaysia, steel from US mills | 1.30 to 2.00 per pound of weight, for example about 45 for one 25 lb rubber hex dumbbell |
| b | Strength Equipment | Weight Plates and Barbells | 8 | Make | Castings from China and India, steel bar from US mills, bearings from Japan | Plates 1.00 to 2.50 per pound; barbells 150 to 350 |
| c | Strength Equipment | Benches and Racks | 6 | Make | Steel tube and plate from US mills, hardware from Taiwan | Benches 150 to 600; racks 400 to 1,000 |
| d | Cardio and Fitness Accessories | Cardio Machines | 6 | Buy | China and Taiwan | Bikes and rowers 300 to 1,200; treadmills 600 to 3,000 |
| e | Cardio and Fitness Accessories | Fitness Accessories | 10 | Buy | US and China | 10 to 80 |
| f | American Team Sports | Football | 8 | Buy | US and China | Balls 20 to 100; gloves 25 to 60; youth helmets 150 to 450 |
| g | American Team Sports | Baseball and Softball | 10 | Buy | US and China | Gloves 20 to 250; bats 50 to 500; batting helmets 25 to 90 |
| h | American Team Sports | Basketball | 8 | Buy | US and China | Balls 15 to 100; portable hoops 200 to 600 |
| i | Athletic Footwear and Apparel | Training Shoes | 6 | Buy | China, Vietnam and Indonesia | 60 to 150 |
| j | Athletic Footwear and Apparel | Cleats | 6 | Buy | China and Vietnam | 50 to 200 |
| k | Athletic Footwear and Apparel | Activewear | 10 | Buy | China and Vietnam | 20 to 80 |
| l | Athletic Footwear and Apparel | Team Jerseys | 6 | Buy | China and Vietnam | 30 to 120 |

a. The catalogue holds 92 products in 12 categories and 4 product departments, plus the 12 raw materials in section 5.2. Every product is sold for the full 120 months.

b. The 2019 prices come from rough public retail price levels (section 17) and serve as simple anchor values. Prices for 2010 to 2018 follow from those anchors using the synthetic price drift in section 6.7.

c. Strength equipment is priced by weight, as the market prices strength equipment, so a 50 lb dumbbell costs about twice a 25 lb dumbbell.

d. Every product's name, category, weight where relevant, 2019 list price and suppliers are recorded in the `config/catalogue.csv` file.

### 5.2 List the raw materials and the bill of materials rule

a. The plant buys twelve raw materials, from US and foreign suppliers:

| # | Raw material | Unit | Used for | Supplier country | Price in 2019 (US dollars) | Note |
|---|---|---|---|---|---|---|
| a | Cast iron castings | KG | Dumbbell heads, kettlebells, plate blanks | China and India | 0.90 to 1.20 per KG | Imported |
| b | Steel bar | KG | Dumbbell handles, barbell shafts | US | 1.00 to 1.40 per KG | Bought from US mills |
| c | Steel tube | KG | Bench and rack frames | US | 1.10 to 1.50 per KG | Bought from US mills |
| d | Steel plate | KG | Rack brackets and bases | US | 0.90 to 1.30 per KG | Bought from US mills |
| e | Natural rubber compound | KG | Rubber hex dumbbells, bumper plates | Thailand and Malaysia | 2.00 to 2.60 per KG | The United States grows no natural rubber commercially, so all natural rubber is imported |
| f | Urethane | KG | Premium plate and dumbbell coating | US and Germany | 4.00 to 6.00 per KG | |
| g | High-density foam | KG | Bench pads | US | 3.00 to 5.00 per KG | |
| h | Vinyl upholstery | KG | Bench covers | US and China | 5.00 to 8.00 per KG | |
| i | Powder coat | KG | Frame finish | US | 6.00 to 10.00 per KG | |
| j | Bearings and bushings | EA | Barbell sleeves | Japan and China | 3.00 to 6.00 per EA | |
| k | Hardware kit (bolts, nuts and pins) | EA | Benches and racks | Taiwan | 4.00 to 10.00 per EA | |
| l | Packaging box | EA | Every made product | US | 1.50 to 6.00 per EA, by size | |

b. The 2019 prices are simple anchor values recorded in the `config/raw_materials.csv` file.

c. Each made product has a one-level bill of materials of three to six raw materials. Examples:

| # | Product | Raw materials per unit |
|---|---|---|
| a | 25 lb rubber hex dumbbell (11.3 KG) | 9.6 KG cast iron castings, 1.2 KG natural rubber compound, 0.5 KG steel bar, 1 EA packaging box |
| b | 45 lb urethane Olympic plate (20.4 KG) | 19.0 KG cast iron castings, 1.4 KG urethane, 1 EA packaging box |
| c | 20 KG Olympic barbell | 19.5 KG steel bar, 2 EA bearings and bushings, 1 EA packaging box |
| d | Adjustable bench | 14.0 KG steel tube, 1.8 KG high-density foam, 0.6 KG vinyl upholstery, 0.4 KG powder coat, 1 EA hardware kit, 1 EA packaging box |

### 5.3 Set the cost of bought products

a. Purchase prices from foreign suppliers are quoted delivered duty paid (DDP): the supplier's price includes ocean freight to the receiving site and any import duty, in US dollars. A DDP price is the full landed cost, so the purchase order price and the invoice price carry every cost change.

b. In 2019, the landed cost of a bought product falls between 45 and 60 percent of the list price for imported products and between 55 and 65 percent for US products.

c. Cardio machines and team-sports equipment have two approved suppliers each, one preferred; footwear, apparel and accessories have one preferred supplier each, with optional secondary suppliers kept static across the period.

### 5.4 Set the cost of made products

a. The cost of a made product is the raw materials issued, valued at moving weighted average cost, plus a conversion cost per unit for labor and plant overhead.

b. In 2019, raw materials make 20 to 30 percent of the list price and conversion cost 20 to 25 percent, so the full cost of a made product falls between 40 and 55 percent of the list price. Iron is cheap by weight; most of the cost of a dumbbell is shaping, coating, labor and freight, as in the real market.

c. The conversion cost per unit moves with the synthetic wage drift in section 6.7. The production output movement in `inv.inventory_transaction` is valued at the issued material value plus conversion cost, divided by the good quantity, so scrap raises the unit cost.

## 6. Generate demand

**Purpose:** define how many orders arrive, when, from whom, for what and where.

### 6.1 Define balanced demand

a. Every month from 2010-01 to 2019-12 has orders, and no month falls below 60 percent of the average of the same calendar month in the other years.

b. Every state receives orders in proportion to the state's population share, plus or minus one percentage point, before the regional preferences in section 6.5.

c. Every product has at least 10 order lines in every month, and no product exceeds 5 percent of total revenue. Expensive products, such as cardio machines, get lower order weights so the revenue cap holds.

d. Balanced never means uniform. Categories, seasons, regions and segments differ, as section 6.3 to section 6.5 define, so the dashboards have real differences to show.

### 6.2 Set volume and growth

a. Baseline volume is 5,000 order lines a month in 2010.

b. Baseline volume grows 4 percent a year, which reaches about 7,100 order lines a month in 2019.

c. Random noise of plus or minus 8 percent is applied to each product and month, so no two years repeat exactly.

### 6.3 Apply seasonality by category

| # | Category group | Peak months | Low months | Index range |
|---|---|---|---|---|
| a | Strength Equipment, Cardio Machines, Fitness Accessories | January (New Year), then November and December (holiday gifts) | June to August | 0.80 to 1.45 |
| b | Football | July to September (season start) | February to May | 0.50 to 1.70 |
| c | Baseball and Softball | February to May (season start) | October to December | 0.50 to 1.70 |
| d | Basketball | October to January | May to August | 0.60 to 1.50 |
| e | Training Shoes, Activewear | January, August (back to school), November and December | April and June | 0.85 to 1.30 |
| f | Cleats, Team Jerseys | Two weeks before the football and baseball seasons | Out of season | 0.60 to 1.50 |

The monthly index of every category is held in the `config/seasonality.csv` file.

### 6.4 Generate customers and segments

| # | Segment | Who | Share of orders | Lines per order | Units per line | Payment rule |
|---|---|---|---|---|---|---|
| a | CONSUMER | Individuals buying for themselves | 60 percent | 1 to 3 | 1 to 2 | Pays at order |
| b | BUSINESS | Gyms, corporate wellness programs and sports retailers | 25 percent | 2 to 6 | 2 to 20 | Pays within 30 days |
| c | INSTITUTION | Schools, colleges and youth sports clubs | 15 percent | 2 to 8 | 5 to 40 | Pays within 30 days |

a. About 65,000 customers are created over the 10 years. New customers arrive every month; existing customers order again at a rate that is higher for businesses and institutions than for consumers.

b. Institutions buy mostly team-sports products and jerseys, and their orders follow the school sports calendar. Businesses buy mostly strength and cardio equipment.

c. Each customer has one address: a city, state and ZIP code drawn from the `config/us_city.csv` file, which lists the largest cities of every state with one ZIP code each.

### 6.5 Apply regional preferences

a. Football demand is 30 percent higher in the South, basketball 20 percent higher in the Midwest, and baseball 20 percent higher in the South and the West.

b. All other categories follow population share only.

c. The multipliers are held in the `config/regional_preference.csv` file.

### 6.6 Apply the events (removed from scope)

No macro events (`pandemic`, `supply_disruption`, `inflation` or `tariffs`) are simulated in this release. Removing external shocks keeps `dfgen` simple, eliminates regulatory and macroeconomic lookup work, and gives the data engineering and AI/ML stages a clean, realistic 10-year baseline with seasonality, noise and operational exceptions.

### 6.7 Move prices with simple synthetic drift

a. Prices start from the 2019 anchor values in section 5 and move month by month across 2009-01 to 2019-12 using deterministic synthetic drift (steady annual inflation of roughly 2 to 3 percent) plus mild random noise, generated from the run seed. No external price index files are downloaded or required.

| # | Price group | Typical annual drift |
|---|---|---|
| a | Selling list prices (fitness, team sports, footwear and apparel) | About 2 percent per year |
| b | Product and raw-material purchase costs | About 2 to 3 percent per year, with small monthly commodity noise |
| c | Outbound freight rates in `ref.freight_rate` | About 2.5 percent per year |
| d | Salaries and conversion cost | About 2.5 percent per year |
| e | Rent, utilities and other operating expenses | About 2 percent per year |

b. List prices change twice a year, in January and July. Supplier prices in `proc.supplier_item` change every quarter. Raw-material prices change every month.

c. Each supplier's price differs from the baseline price by a fixed random amount of plus or minus 3 percent, so suppliers of the same item are not identical.

d. Because price drift is generated inside `dfgen` from `config/dfgen.yaml`, every run works offline with no network call and no external CSV series to maintain.

### 6.8 Set discounts and order outcomes

a. Consumers receive a discount on 40 percent of lines, between 5 and 20 percent; businesses and institutions receive a 5 to 15 percent volume discount on every line.

b. About 2 percent of orders are canceled and about 1 percent are flagged as suspected fraud, consumers only. Canceled and suspected-fraud orders never ship.

c. Orders older than 30 days at the end of the period end as COMPLETE or CLOSED. The open statuses (PENDING, PENDING_PAYMENT, PROCESSING, ON_HOLD and PAYMENT_REVIEW) appear only on orders from the last 30 days of 2019.

d. Clearance discounts sell off excess stock. When an item at a DC holds more than 120 days of supply at the start of a month, every line of the item that month gets a clearance discount of 25 to 40 percent instead of the normal discount. The rule runs in every month and fires naturally whenever seasonal or over-ordered stock exceeds 120 days of supply.

### 6.9 Pandemic timeline (removed from scope)

The pandemic timeline from the 2014 to 2025 draft is removed because the project focuses on 2010 to 2019 pre-COVID data without macro shocks.

### 6.10 Tariffs and sourcing shift (removed from scope)

Import duties (Section 232 and Section 301) and forced China-to-Vietnam/Indonesia supplier migrations are removed so the team does not spend time researching tariff schedules or regulatory notices. Suppliers stay active across the 2010 to 2019 window with realistic country mix, lead times and on-time delivery rates.

## 7. Generate supply, stock and manufacturing

**Purpose:** define how the company fulfils the demand, day by day.

### 7.1 Ship customer orders

a. `dfgen` simulates each day in order. Each new customer order is assigned to the DC that serves the customer's state.

b. When the DC holds enough stock for every line, the order ships within one working day.

c. When the DC is short, the order waits as a backorder until stock arrives. An order that waits more than 21 days is canceled. Backorders are the cause of most late deliveries, so stockouts and late deliveries are linked in the data.

d. Promised days per shipping mode follow DataCo: Standard Class 4, Second Class 2, First Class 1 and Same Day 0. Actual days are the backorder wait plus handling plus transit, and transit depends on the mode and the distance band.

e. Without stockouts, about 8 percent of shipments arrive late. Because backorders happen mostly around seasonal transitions, the normal-period late share sits inside 5 to 12 percent across 2010 to 2019.

f. Shipping-mode shares follow DataCo: Standard Class 60 percent, Second Class 19 percent, First Class 15 percent and Same Day 6 percent.

### 7.2 Replenish the DCs

a. Each item at each DC has a reorder point and a reorder quantity. The reorder point is the planned daily demand times the lead time, plus safety stock of 14 days of planned demand. The planned daily demand is the average of the last 90 days, adjusted from the second year on by last year's seasonal pattern (the ratio of the coming 90 days to the trailing 90 days a year earlier). Reorder points are recalculated at the start of every quarter. Normal seasons are therefore planned for, but a sudden demand shock that last year did not have overwhelms the reorder points, and the year after a shock the plan overstocks.

b. A bought product below the reorder point at a DC triggers a purchase order to the preferred supplier, delivered straight to the DC.

c. A made product below the reorder point at a DC triggers a stock transfer from the plant. Transfers leave the plant on Mondays and take 1 to 4 days by distance.

d. When a DC has a backorder, the purchase order or transfer is expedited, with an expedite cost of 8 to 15 percent of the value.

### 7.3 Run procurement

a. About 36 suppliers: 5 US raw-material suppliers (two steel mills, a foam and vinyl supplier, a powder coat supplier and a packaging supplier), 7 foreign raw-material suppliers (cast iron castings from China and India, natural rubber from Thailand and Malaysia, hardware from Taiwan, bearings from Japan and urethane from Germany), 10 US product suppliers and about 13 Asian product suppliers (China, Taiwan, Vietnam and Indonesia).

b. Normal lead times are 7 to 14 days for US suppliers and 35 to 60 days for foreign suppliers, whose goods travel by sea. Normal on-time delivery is about 92 percent for US suppliers and about 85 percent for foreign suppliers.

c. About 15 percent of purchase order lines arrive in two or more deliveries. When the remainder is late by more than 30 days, the remainder is canceled.

d. Between 1 and 3 percent of received units are rejected at inspection, with a reason code.

e. Suppliers invoice 0 to 10 days after delivery, and the company pays on the due date, with about 10 percent of payments up to 15 days late.

f. Business exceptions for the three-way match are part of the truth: about 3 percent of invoice lines bill more than the accepted quantity, about 4 percent bill a price above the purchase order price, and about 0.5 percent of invoices are billed twice by the supplier.

### 7.4 Run the plant

a. A made product below the reorder point at the plant triggers a production order for the reorder quantity.

b. The production order issues raw materials according to the bill of materials. When a raw material is short, the start waits for the purchase order line that brings the material; the production order records the delay with reason MATERIAL_SHORTAGE and the late purchase order line.

c. About 2 percent of production orders also start late with reason EQUIPMENT_ISSUE.

d. Yield is between 95 and 99 percent; the rest is scrap.

e. A raw material below the reorder point at the plant triggers a purchase order to the preferred US supplier.

### 7.5 Keep stock consistent

a. Stock never goes negative at any site on any day.

b. Every receipt, issue, production output, transfer and shipment writes one inventory movement, valued at moving weighted average cost.

c. Opening stock on 2009-12-31 equals 45 days of expected demand for every item at every site that stocks the item.

## 8. Generate money

**Purpose:** define the finance records that follow the physical events.

a. **Customer invoices.** Every shipped order gets one invoice on the ship date. Consumers paid at order, so the receipt is dated on the order date; businesses and institutions pay 30 days after the invoice, with about 15 percent of receipts up to 30 days late.

b. **Supplier invoices and payments** follow section 7.3, items e and f.

c. **Operating expenses.** Each department records SALARIES, RENT, UTILITIES and OTHER every month, growing with headcount (in line with volume) and the synthetic expense drift in section 6.7.

d. **Budgets.** Each department has a monthly OPERATING budget, and Procurement also has a monthly PURCHASING budget. Each year's budget equals the previous year's actual spending plus a planned increase of 3 to 6 percent, producing natural budget-versus-actual variance from demand noise, seasonality and operational exceptions.

e. **Freight.** Each shipment's freight cost is the quantity times the rate for the shipping mode and distance band; the rates move with the synthetic freight drift in section 6.7. Heavy strength equipment is charged by weight: one unit counts as one unit per 10 KG of shipping weight. Weights live in the `config/catalogue.csv` file, not in the database, because only the freight calculation uses them.

## 9. Write the two outputs of every run

**Purpose:** separate the clean truth from the dirty data the ETL must clean.

### 9.1 Write the truth dataset

a. One CSV file per table of [erp_data_model.md](../data-model/erp_data_model.md), under `data/generated/truth/`, UTF-8 encoded, ISO dates (`YYYY-MM-DD`), no data-quality issues.

b. Every foreign key resolves, every rule in section 7 and section 8 holds, and every business exception in section 7.3, item f, is present.

c. The ETL never reads the truth dataset. Tests read the truth dataset to check the ETL result.

### 9.2 Write the source extracts

a. Extracts imitate three operational systems, each with different file conventions:

| # | Source system | Tables exported | Encoding | Date format | Number format |
|---|---|---|---|---|---|
| a | Order management system | Customers, items (sales view), sales orders, order lines, shipments | ISO-8859-1 (latin-1) | `MM/DD/YYYY HH:MM` | Plain, for example `1234.50` |
| b | Purchasing and warehouse system | Items (full view), suppliers, supplier items, purchase orders and lines, goods receipts and lines, stock transfers, inventory movements, item location policies, bills of materials, production orders and issues | UTF-8 | `YYYY-MM-DD` | Plain |
| c | Accounting system | Supplier invoices and lines, supplier payments, customer invoices, customer receipts, budgets, operating expenses | UTF-8 | `DD-Mon-YYYY`, for example `05-Mar-2016` | With currency sign and thousands separator, for example `$14,500.00` |

b. Transaction extracts are written as one file per table per month, for example `data/generated/extracts/order_management/sales_order_2016_03.csv`, so the ETL practises monthly incremental loads.

c. Reference data that no operational system owns (states, sites, departments, reason codes, the freight rate card and the service areas) is written once as clean files under `data/generated/extracts/reference/`.

### 9.3 Write the issue log and the manifest

a. The `data/generated/dq_issue_log.csv` file records every planted issue: issue code, file, row key, column, original value and dirty value. An issue applied to a whole column (DQ07 at rate 1.0) is logged once per file and column with row key `*` and a sample value, instead of once per cell.

b. The `data/generated/manifest.json` file records the seed, the `dfgen` version, the settings of every event, the row count and the SHA-256 checksum of every file.

### 9.4 Load the extracts through the ETL

a. The ETL loads each extract into a staging table with every column as text, applies the cleaning in section 10, sends failing rows to a quarantine table with the issue code, and loads the clean rows into `DF_ERP`.

b. The data warehouse is then built from `DF_ERP`, as the project plan describes.

## 10. List the planted data-quality issues

**Purpose:** define every defect in the extracts, so the ETL cleaning rules and tests can be written against the list.

| # | Code | Issue | Where | Default rate | Cleaning the ETL applies |
|---|---|---|---|---|---|
| a | DQ01 | Exact duplicate rows | Order lines, inventory movements, supplier invoice lines | 0.5 percent of rows | Remove duplicates on the business key |
| b | DQ02 | Missing values in required columns | Customer city, purchase order expected delivery date, shipment ship mode | 1 percent of rows | Fill from a reliable source where possible; otherwise quarantine |
| c | DQ03 | Mixed date formats in one file | Order management extracts | 3 percent of rows use `YYYY-MM-DD` instead of `MM/DD/YYYY` | Parse both formats; quarantine dates that match neither |
| d | DQ04 | State names instead of codes, with varied spelling | Customer state | 4 percent of rows, for example `california`, `Calif.` | Map to the two-letter code through `ref.state` |
| e | DQ05 | Extra spaces and inconsistent capitals | Names and codes in every extract | 5 percent of rows | Trim and standardize case |
| f | DQ06 | ZIP codes missing leading zeros | Customer ZIP code in the order management extract | Every ZIP code that starts with 0 | Pad to five digits |
| g | DQ07 | Amounts stored as formatted text | Accounting extracts: supplier invoice line price and amount, supplier payment, customer invoice and receipt, budget, operating expense | Every amount (rate 1.0, logged per column); a lower rate formats only the chosen rows and logs each cell | Remove the currency sign and separators, then convert to decimal |
| h | DQ08 | Price typos, 10 or 100 times the real value | Order lines, supplier invoice lines | 0.1 percent of rows | Flag values far outside the item's price range; quarantine |
| i | DQ09 | Negative quantities | Order lines, goods receipt lines | 0.1 percent of rows | Quarantine |
| j | DQ10 | Foreign keys that point to nothing | Supplier invoice lines to purchase order lines, orders to customers | 0.2 percent of rows | Quarantine, or load against the unknown member in the warehouse |
| k | DQ11 | Stored totals that disagree with the lines | Customer invoice amount, supplier invoice line amount | 0.5 percent of rows | Recalculate from the lines and log the difference |
| l | DQ12 | Synonyms for the same code | Shipping mode, order status | 3 percent of rows, for example `Std Class`, `STANDARD` | Map to the allowed codes |
| m | DQ13 | Impossible dates | Shipments dated before the order; years such as 2052 | 0.2 percent of rows | Quarantine |
| n | DQ14 | Late-arriving rows | Order lines and inventory movements written to the next month's file | 1 percent of rows | Load by business key, whatever the file month |
| o | DQ15 | Units of measure mixed | Raw-material goods receipt lines in pounds instead of kilograms | 1 percent of rows | Convert to the item's unit of measure |
| p | DQ16 | Near-duplicate customers | Same customer twice with a different code and a slightly different spelling | 0.5 percent of customers | Match on city, ZIP code and similar name; merge and log |
| q | DQ17 | Item names that differ between systems | Item names in the order management extract against the purchasing extract | 10 percent of items | Use the purchasing item master as the source of truth, joined on item code |

a. Every rate is a setting in the `config/dirty_data.yaml` file, and every issue can be switched off.

b. Business exceptions (late deliveries, backorders, stockouts, invoice quantity and price differences, duplicate supplier billing, late payments) are correct data, appear in both the truth and the extracts, and are never cleaned away.

## 11. Estimate the volumes

**Purpose:** size the data for SQL Server, the ETL and Power BI.

| # | Table group | Rows over 10 years (estimate) |
|---|---|---|
| a | Customers | About 65,000 |
| b | Sales orders and shipments | About 250,000 each |
| c | Sales order lines | About 720,000 |
| d | Customer invoices and receipts | About 240,000 each |
| e | Purchase orders | About 9,000, with about 10,500 lines |
| f | Goods receipts | About 10,500, with about 11,500 lines |
| g | Supplier invoices and payments | About 9,000 each, with about 11,000 invoice lines |
| h | Production orders | About 5,000, with about 20,000 material issues |
| i | Stock transfers | About 3,500 |
| j | Inventory movements | About 700,000 |
| k | Budgets and operating expenses | About 840 and about 2,900 |

The estimates scale the 12-year slice A rehearsal measurements to 10 years and are checked again on the first full 2010 to 2019 run.

## 12. List the DataCo calibration figures

**Purpose:** show which DataCo figures the generator adopts and which DataCo artifacts the generator replaces.

| # | Figure | DataCo value | Decision |
|---|---|---|---|
| a | Shipping-mode shares | Standard Class 59.8, Second Class 19.4, First Class 15.3, Same Day 5.4 percent | Adopt (section 7.1, item f) |
| b | Promised days per mode | Standard Class 4, Second Class 2, First Class 1, Same Day 0 | Adopt (section 7.1, item d) |
| c | Late deliveries | 54.8 percent overall; First Class late on 95.3 percent of orders because actual days are always 2 | Replace: about 8 percent in normal times, caused by backorders and transit (section 7.1, item e) |
| d | Lines per order | Average 2.75; 1 line on 30.2 percent of orders, then 2 to 5 lines at about 17 percent each | Adjust: keep the average close to 2.75 overall, vary by segment (section 6.4) |
| e | Units per line | 1 unit on 54.9 percent of lines, then 2 to 5 units at 11.3 percent each | Adopt for consumers; larger quantities for businesses and institutions (section 6.4) |
| f | Discount rates | 18 fixed rates from 0 to 25 percent, each on 5.6 percent of lines | Replace with the segment rules in section 6.8, item a |
| g | Customer segments | Consumer 51.9, Corporate 30.2, Home Office 17.9 percent | Adjust to CONSUMER 60, BUSINESS 25, INSTITUTION 15 percent for a fitness and team-sports company |
| h | Cost as a share of price | Median implied cost per product between 71.0 and 75.3 percent of price (10th to 90th percentile), 64.3 to 86.2 percent at the extremes | Replace: the generator sets landed cost and made-product cost from real price levels (section 5.3 and section 5.4), which gives cost shares of 40 to 65 percent, typical of sporting goods |
| i | Canceled and suspected-fraud orders | 2.1 and 2.3 percent of orders | Adopt about 2 and about 1 percent (section 6.8, item b) |
| j | Product concentration | Ten products bring 94.8 percent of sales from 2015-01 to 2017-09, and 90.0 percent over the whole file | Replace with the balance rule in section 6.1, item c |

## 13. Verify a run

**Purpose:** list the checks that prove a `dfgen` run is correct before anyone uses the data.

a. Running `dfgen` twice with the same seed produces identical SHA-256 checksums for every file.

b. Every foreign key in the truth dataset resolves to an existing row.

c. Stock never goes negative, and for every item, site and month, opening stock plus movements equals closing stock.

d. Every month from 2010-01 to 2019-12 has orders, every product has at least 10 order lines in every month, and no product exceeds 5 percent of revenue.

e. State order shares are within one percentage point of population share before regional preferences.

f. Not applicable in the 2010 to 2019 scope (removed with the pandemic event).

g. Business exception rates in the truth fall within one percentage point of the targets in section 7.3, item f.

h. For every data-quality issue, the number of rows in `dq_issue_log.csv` is within 10 percent of the configured rate, and every logged row exists in the extracts.

i. Not applicable in the 2010 to 2019 scope (removed with the pandemic event).

j. Not applicable in the 2010 to 2019 scope (removed with the pandemic event).

k. Not applicable in the 2010 to 2019 scope (removed with the pandemic event).

l. Every product's average list price in 2019 falls inside the 2019 range of section 5.1, and every raw material's average 2019 price falls inside the range of section 5.2.

m. For every raw material and every month, the purchase price divided by the 2019 anchor equals the synthetic drift ratio of section 6.7 within the supplier difference of plus or minus 3 percent.

n. Gross margin by product department and year stays between 30 and 55 percent across all years 2010 to 2019.

## 14. List the documents that change once the team agrees

**Purpose:** name every document the plan affects.

| # | Document | Change |
|---|---|---|
| a | [dataco_us_adaptation_plan.md](dataco_us_adaptation_plan.md) | Superseded by the plan; kept for the record of the DataCo findings |
| b | [business_requirements.md](../requirements/business_requirements.md) | Company description (section 2.1), data sources (section 8), activity dates 2010-01-01 to 2019-12-31, BR-03 trend range, synthetic-data limitations (section 12) |
| c | [data_dictionary_and_source_mapping.md](../requirements/data_dictionary_and_source_mapping.md) | The DataCo source mapping is replaced by the mapping from the three source extracts to `DF_ERP` |
| d | [erp_data_model.md](../data-model/erp_data_model.md) | `sales.customer.segment` codes become CONSUMER, BUSINESS and INSTITUTION; the customer payment rule follows; the decision on the 14 proposed attribute removals is taken with the issue list in section 10 in view |
| e | `PROJECT_PLAN.md` | `DF_ERP` is loaded by the ETL from the source extracts, not written directly by `dfgen`; `dfgen` scope, outputs and settings follow the plan |

## 15. List the exclusions

**Purpose:** record what the first release of the generator leaves out.

| # | Item | Reason |
|---|---|---|
| a | Product launches and discontinuations during the 10 years | Every product sells for the full period, which keeps forecasting fair |
| b | Customer returns | Not in the data model of the first release |
| c | Shipping from a second DC when the nearest DC is short | Backorders are enough for the first release |
| d | External macro events (COVID-19, tariffs, supply disruptions, inflation spikes, forced sourcing shifts) | Keeps the dataset simple and focused on data engineering and AI/ML learning rather than modeling real-world macroeconomics |
| e | Sales outside the United States | The company sells only in the United States |
| f | A plant capacity table | The data model stores no capacity records until future-scope work-center tables exist |
| g | Years 2020 to 2025 | Excluded to keep the first release compact and pre-pandemic |
| h | Downloaded external price indexes (FRED/BLS/BTS) and tariff schedules (Federal Register/USTR) | Replaced by simple synthetic price drift generated offline from `config/dfgen.yaml` |
| h | Foreign currencies, and separate freight, customs broker and duty records for imports | Every foreign supplier quotes delivered duty paid prices in US dollars (section 5.3), so the landed cost sits in the purchase price |

## 16. List the open points for team review

| # | Point | Proposal | Reviewer |
|---|---|---|---|
| a | Name of the fictional company | Chosen by the team; never a real company name | All leads |
| b | Plant and headquarters state | Ohio | Supply chain lead |
| c | DC states | California, Texas, Pennsylvania and Georgia | Supply chain lead |
| d | Customer segments | CONSUMER, BUSINESS and INSTITUTION | Supply chain lead and finance lead |
| e | Three-way match exception rates | 3, 4 and 0.5 percent (section 7.3, item f) | Procurement lead and finance lead |
| f | Data-quality issue list and rates | Section 10 | All leads |
| g | Synthetic price drift rates and 2019 price anchors | Simple annual drift defaults (section 6.7) and rough 2019 anchor checks only; no external series lookup | Finance lead and procurement lead |

## 17. List the reference sources

a. DataCo Smart Supply Chain for Big Data Analysis, Mendeley Data, CC BY 4.0, calibration only: https://data.mendeley.com/datasets/8gx2fvg2k6/5

b. US Census Bureau, state population estimates: https://www.census.gov/data/tables/time-series/demo/popest/2020s-state-total.html

c. US Census Bureau, census regions and divisions of the United States: https://www.census.gov/geographies/reference-maps/2010/geo/2010-census-regions-and-divisions-of-the-united-states.html

d. Retail price levels used for the rough 2019 anchors: home gym equipment pricing trends, https://www.garagegymreviews.com/home-gym-equipment-pricing-trends; home gym costs, https://hydrow.com/blog/how-much-does-a-home-gym-cost/; dumbbell prices per pound, https://powerliftingtechnique.com/cheap-vs-expensive-dumbbells/; youth sports equipment prices, https://www.dickssportinggoods.com/f/youth-sportsequipment-search
