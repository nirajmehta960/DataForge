# DataForge: Synthetic Data Plan

| Version | Status | Date | Related documents |
|---|---|---|---|
| 0.1 | Proposed, pending team review. Replaces [dataco_us_adaptation_plan.md](dataco_us_adaptation_plan.md). The DataCo figures in section 12 were measured on the downloaded file on 2026-12-17 | 2026-12-17 | a. [erp_data_model.md](../data-model/erp_data_model.md) version 0.1<br>b. [business_requirements.md](../requirements/business_requirements.md) version 2.0<br>c. [data_dictionary_and_source_mapping.md](../requirements/data_dictionary_and_source_mapping.md) version 2.1 |

**Purpose:**

a. Record the decision that the `dfgen` tool generates every record of the project for one fictional US company that makes strength equipment and sells fitness and American team-sports products, from 2014-01-01 to 2025-12-31.

b. Define the company, the product catalogue, the sites, the customers and the suppliers that the generated data describes.

c. Define how `dfgen` generates balanced demand, with growth, seasonality and four switchable events (the 2018 to 2025 tariffs and three events from 2020 to 2022), how prices follow real market data, and how supply, manufacturing, stock and money follow from the demand.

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
| r | CPI | The Consumer Price Index published by the US Bureau of Labor Statistics, used here to raise prices each year. |

## 2. State the decision

**Purpose:** summarize what the project generates and how the generated data is used.

a. Every record is synthetic and comes from `dfgen`. DataCo supplies calibration figures only (section 12).

b. The data covers 144 continuous months, from 2014-01-01 to 2025-12-31. Opening stock is dated 2013-12-31.

c. The company is American. Headquarters, the plant, procurement and finance are in the United States, every customer has a US address, and all amounts are in US dollars.

d. Demand is balanced (section 6.1): every month, state, segment and product has enough data for analysis, and no single product, state or period dominates.

e. Four real events are part of the history, each controlled by one setting that can switch the event off (section 6.6): the 2018 to 2025 tariffs, the pandemic, the 2021 to 2022 supply disruption and the 2021 to 2023 inflation.

f. Every run writes a clean truth dataset and a set of dirty source extracts from the same seed (section 9). The ETL loads only the extracts. Tests compare the ETL result with the truth.

g. Prices are anchored to real 2019 market price levels and move month by month with published US price indexes (section 5 and section 6.7), so product prices, raw-material prices, freight and wages stay close to the real market in every year.

## 3. Explain why the project generates all data

**Purpose:** keep the whole rationale in one place.

a. **DataCo has artifacts that would mislead analysis.** Customers are clustered in one Puerto Rico city, sales markets switch on and off by month, volume halves in the last four months, ten products bring 95 percent of sales, and the distributions themselves are machine-made: First Class orders are late 95 percent of the time, and discount rates are spread evenly over 18 fixed values (section 12).

b. **A generator gives full control of time and balance.** Twelve continuous years allow trend, seasonality and forecasting work, and the 2020 to 2022 events give the history a real story to analyse.

c. **A US fitness and team-sports company is easy to discuss.** The 2020 home-fitness surge, when strength equipment sold out across the country, and the 2021 to 2022 supplier delays are widely known supply chain events.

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
| i | Athletic Footwear and Apparel | Training Shoes | 6 | Buy | China, shifting to Vietnam and Indonesia (section 6.10) | 60 to 150 |
| j | Athletic Footwear and Apparel | Cleats | 6 | Buy | China, shifting to Vietnam | 50 to 200 |
| k | Athletic Footwear and Apparel | Activewear | 10 | Buy | China, shifting to Vietnam | 20 to 80 |
| l | Athletic Footwear and Apparel | Team Jerseys | 6 | Buy | China, shifting to Vietnam | 30 to 120 |

a. The catalogue holds 92 products in 12 categories and 4 product departments, plus the 12 raw materials in section 5.2. Every product is sold for the full 144 months.

b. The 2019 prices come from public retail price levels (section 17) and make 2019 the anchor year. Prices for 2014 to 2018 and for 2020 to 2025 follow from the anchor through the price indexes in section 6.7.

c. Strength equipment is priced by weight, as the market prices strength equipment, so a 50 lb dumbbell costs about twice a 25 lb dumbbell.

d. Every product's name, category, weight where relevant, 2019 list price and suppliers are recorded in the `config/catalogue.csv` file.

### 5.2 List the raw materials and the bill of materials rule

a. The plant buys twelve raw materials, from US and foreign suppliers:

| # | Raw material | Unit | Used for | Supplier country | Price in 2019 (US dollars) | Note |
|---|---|---|---|---|---|---|
| a | Cast iron castings | KG | Dumbbell heads, kettlebells, plate blanks | China and India | 0.90 to 1.20 per KG | Imported; Chinese castings carry Section 301 duties from 2018 (section 6.10) |
| b | Steel bar | KG | Dumbbell handles, barbell shafts | US | 1.00 to 1.40 per KG | Bought from US mills; the US steel price rose after the 2018 steel tariffs and spiked in 2021 |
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

b. The 2019 prices are the team's anchors, set from public commodity and industrial price levels, and are recorded with the supplier and country of each raw material in the `config/raw_material_prices.csv` file.

c. Each made product has a one-level bill of materials of three to six raw materials. Examples:

| # | Product | Raw materials per unit |
|---|---|---|
| a | 25 lb rubber hex dumbbell (11.3 KG) | 9.6 KG cast iron castings, 1.2 KG natural rubber compound, 0.5 KG steel bar, 1 EA packaging box |
| b | 45 lb urethane Olympic plate (20.4 KG) | 19.0 KG cast iron castings, 1.4 KG urethane, 1 EA packaging box |
| c | 20 KG Olympic barbell | 19.5 KG steel bar, 2 EA bearings and bushings, 1 EA packaging box |
| d | Adjustable bench | 14.0 KG steel tube, 1.8 KG high-density foam, 0.6 KG vinyl upholstery, 0.4 KG powder coat, 1 EA hardware kit, 1 EA packaging box |

### 5.3 Set the cost of bought products

a. Purchase prices from foreign suppliers are quoted delivered duty paid (DDP): the supplier's price includes ocean freight to the receiving site and any import duty, in US dollars. A DDP price is the full landed cost, so the purchase order price and the invoice price carry every cost change.

b. In 2019, the landed cost of a bought product falls between 45 and 60 percent of the list price for imported products and between 55 and 65 percent for US products, in line with the cost ratios DataCo implies (section 12, row h).

c. Cardio machines and team-sports equipment have two approved suppliers each, one preferred; footwear, apparel and accessories have one supplier each until the sourcing shift in section 6.10 adds a second.

### 5.4 Set the cost of made products

a. The cost of a made product is the raw materials issued, valued at moving weighted average cost, plus a conversion cost per unit for labor and plant overhead.

b. In 2019, raw materials make 20 to 30 percent of the list price and conversion cost 20 to 25 percent, so the full cost of a made product falls between 40 and 55 percent of the list price. Iron is cheap by weight; most of the cost of a dumbbell is shaping, coating, labor and freight, as in the real market.

c. The conversion cost per unit moves with the manufacturing wage index in section 6.7. The production output movement in `inv.inventory_transaction` is valued at the issued material value plus conversion cost, divided by the good quantity, so scrap raises the unit cost.

## 6. Generate demand

**Purpose:** define how many orders arrive, when, from whom, for what and where.

### 6.1 Define balanced demand

a. Every month from 2014-01 to 2025-12 has orders, and no month falls below 60 percent of the average of the same calendar month in the other years, except during the events in section 6.6.

b. Every state receives orders in proportion to the state's population share, plus or minus one percentage point, before the regional preferences in section 6.5.

c. Every product has at least 10 order lines in every month outside the pandemic period (2020-03 to 2021-06), and no product exceeds 5 percent of total revenue. Expensive products, such as cardio machines, get lower order weights so the revenue cap holds.

d. Balanced never means uniform. Categories, seasons, regions and segments differ, as section 6.3 to section 6.5 define, so the dashboards have real differences to show.

### 6.2 Set volume and growth

a. Baseline volume is 5,000 order lines a month in 2014.

b. Baseline volume grows 4 percent a year, which reaches about 7,700 order lines a month in 2025 before events.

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

a. About 80,000 customers are created over the 12 years. New customers arrive every month; existing customers order again at a rate that is higher for businesses and institutions than for consumers.

b. Institutions buy mostly team-sports products and jerseys, and their orders follow the school sports calendar. Businesses buy mostly strength and cardio equipment.

c. Each customer has one address: a city, state and ZIP code drawn from the `config/us_city.csv` file, which lists the largest cities of every state with one ZIP code each.

### 6.5 Apply regional preferences

a. Football demand is 30 percent higher in the South, basketball 20 percent higher in the Midwest, and baseball 20 percent higher in the South and the West.

b. All other categories follow population share only.

c. The multipliers are held in the `config/regional_preference.csv` file.

### 6.6 Apply the events

| # | Event | Setting in `config/events.yaml` | Period | Effect |
|---|---|---|---|---|
| a | Pandemic | `pandemic` | 2020-01 to 2022-12 | Asian suppliers shut down, then the US lockdown closes the plant and stops orders from gyms, schools and clubs. Consumers rush to buy home-fitness equipment that the company cannot make or restock, while team-sports stock bought for the spring season sits in the DCs. Fitness demand stays high through 2021 and falls in 2022, which leaves excess fitness stock. The full timeline is in section 6.9 |
| b | Supply disruption | `supply_disruption` | 2021-03 to 2022-09 | Lead times from Asian suppliers double (from about 45 to about 90 days) and on-time delivery falls from about 90 to about 55 percent; US supplier lead times rise by 30 percent. Freight and supplier price increases come from the published indexes (section 6.7), not from this setting |
| c | Inflation | `inflation` | 2021-01 to 2023-12 | Costs follow the published indexes of section 6.7 straight away, while list prices follow at the next January or July change, which squeezes margin. Switching the setting off replaces the 2021 to 2023 index values with the average growth of 2014 to 2019 |
| d | Tariffs and sourcing shift | `tariffs` | 2018-03 to 2025-12 | Import duties on Chinese goods from 2018 and the new 2025 duties raise the DDP prices of imports; purchasing moves from Chinese to Vietnamese and Indonesian suppliers. The full rules are in section 6.10 |

Setting any event to `false` regenerates the same history without the event, which allows a comparison with a steady business.

### 6.7 Move prices with published price indexes

a. Every price moves month by month with a published US price index. The price in a month equals the 2019 anchor price times the index value of the month, divided by the 2019 average of the index.

| # | Price | Published index |
|---|---|---|
| a | List prices of fitness and team-sports products | Consumer Price Index (CPI-U), sporting goods |
| b | List prices of footwear | CPI-U, footwear |
| c | List prices of activewear and jerseys | CPI-U, apparel |
| d | Purchase prices of products from US suppliers | Producer Price Index (PPI), sporting and athletic goods manufacturing (FRED series `PCU339920339920`) |
| e | Purchase prices of products from Asian suppliers, before duty and freight | Import price index, imports from China |
| f | Steel bar, steel tube and steel plate | PPI, steel mill products |
| g | Cast iron castings, before duty and freight | PPI, gray and ductile iron foundries |
| h | Natural rubber compound, before freight | Global price of natural rubber, monthly (IMF primary commodity prices, through FRED) |
| i | Urethane, foam, vinyl upholstery and powder coat | PPI, plastics materials and resins |
| j | Bearings and hardware kits | PPI, bolts, nuts, screws, rivets and washers |
| k | Packaging boxes | PPI, corrugated and solid fiber boxes |
| l | Ocean freight inside DDP prices of imports | Container freight rate, Shanghai to Los Angeles (Drewry, published monthly by the US Bureau of Transportation Statistics from 2020; earlier months from the same index's history) |
| m | Outbound freight rates in `ref.freight_rate` | PPI, general freight trucking, long distance truckload (FRED series `PCU484121484121`) |
| n | Salaries and conversion cost | Average hourly earnings, manufacturing (BLS Current Employment Statistics) |
| o | Rent, utilities and other operating expenses | CPI-U, all items |

b. Each index is used as published, so the 2018 tariff effects, the 2021 steel spike (US hot-rolled coil rose from about 437 US dollars per short ton in August 2020 to about 1,955 in September 2021), the 2021 freight surge and the 2022 inflation reach the company's costs as the same events reached the real market.

c. List prices change twice a year, in January and July, from the selling indexes of the previous six months; the lag is what squeezes margin when costs jump. Supplier prices in `proc.supplier_item` change every quarter. Raw-material prices change every month.

d. Each supplier's price differs from the index price by a fixed random amount of plus or minus 3 percent, so suppliers of the same item are not identical.

e. `dfgen` downloads every index into `data/raw/prices/` and records the source, series identifier and download date in the manifest. The exact series identifiers that the table names only in words are looked up on FRED and the BLS site when the generator is built, and recorded in the `config/price_indexes.csv` file.

### 6.8 Set discounts and order outcomes

a. Consumers receive a discount on 40 percent of lines, between 5 and 20 percent; businesses and institutions receive a 5 to 15 percent volume discount on every line.

b. About 2 percent of orders are canceled and about 1 percent are flagged as suspected fraud, consumers only. Canceled and suspected-fraud orders never ship.

c. Orders older than 30 days at the end of the period end as COMPLETE or CLOSED. The open statuses (PENDING, PENDING_PAYMENT, PROCESSING, ON_HOLD and PAYMENT_REVIEW) appear only on orders from the last 30 days of 2025.

d. Clearance discounts sell off excess stock. When an item at a DC holds more than 120 days of supply at the start of a month, every line of the item that month gets a clearance discount of 25 to 40 percent instead of the normal discount. The rule runs in every month, but the pandemic makes the rule fire mostly for team-sports products in the second half of 2020 and for strength and cardio products in the second half of 2022.

### 6.9 Follow the pandemic timeline

The `pandemic` setting follows the real 2020 timeline in the United States. The lockdown dates follow the published Ohio orders, where the plant sits, and are checked against the published orders before the generator is built. The multipliers scale normal demand, after growth and seasonality; 1.0 means no change.

| # | Phase | Dates | What is closed | Demand from businesses and institutions | Consumer demand | Supply and operations |
|---|---|---|---|---|---|---|
| a | Asian factories shut | 2020-01-27 to 2020-03-15 | Asian supplier factories, after the Lunar New Year | Normal | Normal | Asian suppliers ship nothing; purchase orders already placed arrive 45 to 60 days late |
| b | Lockdown | 2020-03-16 to 2020-05-03 | Gyms, schools, youth sports clubs and sports seasons; the plant from 2020-03-23 | 0.1 | Strength equipment 4.0, cardio machines 3.0, fitness accessories 3.0, team sports 0.2, training shoes and activewear 0.5, cleats and jerseys 0.2 | The plant starts no production order and accepts no raw-material delivery. DCs stay open as essential operations, but handling takes 2 extra days and carriers take 1 extra day. Procurement cancels open purchase order lines for team sports, cleats and jerseys that have not shipped, but goods already in transit still arrive |
| c | Reopening with limits | 2020-05-04 to 2020-08-31 | Schools and most team sports | Businesses 0.4, institutions 0.2 | Strength equipment 3.5, cardio machines 2.5, fitness accessories 1.5, team sports 0.5, training shoes and activewear 1.1, cleats and jerseys 0.4 | The plant reopens at 50 percent capacity in May and 75 percent in June and July. Asian lead times stay 30 days longer than normal. Every fitness purchase order and transfer is expedited |
| d | Second half of 2020 | 2020-09-01 to 2020-12-31 | Many school sports seasons are delayed | Businesses 0.6, institutions 0.4 | Strength equipment 3.0, cardio machines 2.5, fitness accessories 1.5, team sports 0.6, footwear and apparel 1.0 | The plant runs at full capacity but cannot catch up with fitness demand; backorders stay high |
| e | Recovery | 2021-01-01 to 2021-12-31 | Nothing | Businesses 0.8 rising to 1.0 by July, institutions 0.7 rising to 1.0 by July | Strength equipment 1.5, cardio machines 1.4, fitness accessories 1.2, team sports 0.9 rising to 1.0 by July | Reorder points, raised by the high 2020 and 2021 demand, lead the company to over-order fitness products |
| f | Fitness slump | 2022-01-01 to 2022-12-31 | Nothing | 1.0 | Strength equipment and cardio machines 0.8, everything else 1.0 | Fitness stock ordered in 2021 arrives into falling demand and becomes excess stock |

**What the data shows as a result:**

a. **Sales fall even though fitness orders soar.** Shipped revenue in the second quarter of 2020 falls 30 to 50 percent below the second quarter of 2019. Businesses and institutions stop buying, team-sports demand collapses, and strength equipment cannot ship because the plant is closed and DC stock sells out within two to three weeks.

b. **Customers wait and cancel.** Strength-equipment orders pile up as backorders; many wait past 21 days and are canceled, and the orders that ship arrive late.

c. **The DCs fill with the wrong products.** Team-sports, cleat and jersey stock bought in January and February for the spring season, plus goods still in transit, sits unsold; days of supply for team sports rise far above normal, and clearance discounts follow from July 2020.

d. **Manufacturing stops, then struggles.** No production order starts during the lockdown, and capacity limits after reopening keep strength equipment short for the rest of 2020.

e. **Costs keep running.** Rent and utilities continue during the lockdown, so operating expenses fall far less than revenue (section 8, item c).

f. **The slump of 2022 repeats the pattern in reverse.** Fitness stock ordered during the boom becomes excess stock, with clearance discounts on strength and cardio products in the second half of 2022.

### 6.10 Apply tariffs and the shift away from China

The `tariffs` setting adds import duties to the DDP prices of imported raw materials and products, and moves purchasing away from China over time.

| # | Measure | Effective | Effect on the company |
|---|---|---|---|
| a | Section 232 duty on imported steel, 25 percent (Proclamation 9705) | 2018-03-23 | The plant buys steel from US mills and pays no duty, but the US steel price rises, which the steel index in section 6.7 already carries |
| b | Section 301 duties on Chinese goods, lists 1 to 3 | 2018-07-06 to 2018-09-24, 10 percent rising to 25 percent for list 3 on 2019-05-10 | Duty is added to the DDP price of every Chinese product or raw material whose tariff heading is on lists 1 to 3 |
| c | Section 301 duties on Chinese goods, list 4A | 2019-09-01 at 15 percent, cut to 7.5 percent on 2020-02-14 | Duty is added for headings on list 4A |
| d | New duties of 2025 on Chinese goods and on most other countries, and the rise of the Section 232 steel duty to 50 percent | From 2025-02 | Duty rises on imports from China and, at lower rates, from Vietnam, Indonesia, India, Thailand, Malaysia, Taiwan, Japan and Germany |

a. The duty rate of each imported item in each period is held in the `config/tariffs.csv` file, by country of origin and tariff heading. Every rate and date is taken from the official notices (Federal Register, USTR and CBP) when the generator is built. Published sources disagree on whether exercise equipment fell on list 3 or list 4A, so the list is decided by each product's tariff heading, never by category.

b. From 2019, new supplier approvals move footwear, apparel, cleats, jerseys and fitness accessories from Chinese to Vietnamese and Indonesian suppliers. China's share of purchases from Asian product suppliers falls from about 75 percent in 2018 to about 40 percent in 2025. Cardio machines stay with Chinese and Taiwanese suppliers.

c. Switching the setting off removes every duty and keeps the 2018 supplier mix for the whole period.

## 7. Generate supply, stock and manufacturing

**Purpose:** define how the company fulfils the demand, day by day.

### 7.1 Ship customer orders

a. `dfgen` simulates each day in order. Each new customer order is assigned to the DC that serves the customer's state.

b. When the DC holds enough stock for every line, the order ships within one working day.

c. When the DC is short, the order waits as a backorder until stock arrives. An order that waits more than 21 days is canceled. Backorders are the cause of most late deliveries, so stockouts and late deliveries are linked in the data.

d. Promised days per shipping mode follow DataCo: Standard Class 4, Second Class 2, First Class 1 and Same Day 0. Actual days are the backorder wait plus handling plus transit, and transit depends on the mode and the distance band.

e. Without stockouts, about 8 percent of shipments arrive late. The share rises during the events, with a target of 20 to 30 percent from April 2020 to mid-2021 for strength equipment.

f. Shipping-mode shares follow DataCo: Standard Class 60 percent, Second Class 19 percent, First Class 15 percent and Same Day 6 percent.

### 7.2 Replenish the DCs

a. Each item at each DC has a reorder point and a reorder quantity. The reorder point is the average daily demand of the last 90 days times the lead time, plus safety stock of 14 days of demand. Reorder points are recalculated at the start of every quarter, which is why a sudden demand shock overwhelms them.

b. A bought product below the reorder point at a DC triggers a purchase order to the preferred supplier, delivered straight to the DC.

c. A made product below the reorder point at a DC triggers a stock transfer from the plant. Transfers leave the plant on Mondays and take 1 to 4 days by distance.

d. When a DC has a backorder, the purchase order or transfer is expedited, with an expedite cost of 8 to 15 percent of the value.

### 7.3 Run procurement

a. About 36 suppliers: 5 US raw-material suppliers (two steel mills, a foam and vinyl supplier, a powder coat supplier and a packaging supplier), 6 foreign raw-material suppliers (cast iron castings from China and India, natural rubber from Thailand and Malaysia, hardware from Taiwan and bearings from Japan), 10 US product suppliers and about 15 Asian product suppliers (China, Taiwan, Vietnam and Indonesia, with Vietnamese and Indonesian suppliers added from 2019 under section 6.10).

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

c. Opening stock on 2013-12-31 equals 45 days of expected demand for every item at every site that stocks the item.

## 8. Generate money

**Purpose:** define the finance records that follow the physical events.

a. **Customer invoices.** Every shipped order gets one invoice on the ship date. Consumers paid at order, so the receipt is dated on the order date; businesses and institutions pay 30 days after the invoice, with about 15 percent of receipts up to 30 days late.

b. **Supplier invoices and payments** follow section 7.3, items e and f.

c. **Operating expenses.** Each department records SALARIES, RENT, UTILITIES and OTHER every month, growing with headcount (in line with volume) and with CPI. During the pandemic lockdown (section 6.9, row b), Manufacturing salaries fall 60 percent and Warehouse and Inventory salaries 20 percent because of furloughs, OTHER falls 50 percent in every department, and RENT and UTILITIES continue unchanged.

d. **Budgets.** Each department has a monthly OPERATING budget, and Procurement also has a monthly PURCHASING budget. Each year's budget equals the previous year's actual spending plus a planned increase of 3 to 6 percent, so the 2020 to 2022 events create large differences between budget and actual.

e. **Freight.** Each shipment's freight cost is the quantity times the rate for the shipping mode and distance band; the rates move with the trucking index in section 6.7. Heavy strength equipment is charged by weight: one unit counts as one unit per 10 KG of shipping weight. Weights live in the `config/catalogue.csv` file, not in the database, because only the freight calculation uses them.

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

a. The `data/generated/dq_issue_log.csv` file records every planted issue: issue code, file, row key, column, original value and dirty value.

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
| g | DQ07 | Amounts stored as formatted text | Accounting extracts | Every amount | Remove the currency sign and separators, then convert to decimal |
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

| # | Table group | Rows over 12 years (estimate) |
|---|---|---|
| a | Customers | About 80,000 |
| b | Sales orders and shipments | About 330,000 each |
| c | Sales order lines | About 900,000 |
| d | Customer invoices and receipts | About 320,000 each |
| e | Purchase orders | About 18,000, with about 50,000 lines |
| f | Goods receipts | About 21,000, with about 58,000 lines |
| g | Supplier invoices and payments | About 18,000 each, with about 52,000 invoice lines |
| h | Production orders | About 6,300, with about 25,000 material issues |
| i | Stock transfers | About 25,000 |
| j | Inventory movements | About 1,050,000 |
| k | Budgets and operating expenses | About 1,000 and about 3,500 |

The estimates are checked against the first full run and corrected in the next version of the plan.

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
| h | Cost as a share of price | Median implied cost between 60 and 76 percent of price by product | Adopt as the range for bought products and bills of materials (section 5.2 and section 5.3) |
| i | Canceled and suspected-fraud orders | 2.1 and 2.3 percent of orders | Adopt about 2 and about 1 percent (section 6.8, item b) |
| j | Product concentration | Ten products bring 95 percent of sales | Replace with the balance rule in section 6.1, item c |

## 13. Verify a run

**Purpose:** list the checks that prove a `dfgen` run is correct before anyone uses the data.

a. Running `dfgen` twice with the same seed produces identical SHA-256 checksums for every file.

b. Every foreign key in the truth dataset resolves to an existing row.

c. Stock never goes negative, and for every item, site and month, opening stock plus movements equals closing stock.

d. Every month from 2014-01 to 2025-12 has orders, every product has at least 10 order lines in every month outside 2020-03 to 2021-06, and no product exceeds 5 percent of revenue.

e. State order shares are within one percentage point of population share before regional preferences.

f. With `pandemic` on, strength-equipment order lines from April to December 2020 are at least 2.5 times the same months of 2019.

g. Business exception rates in the truth fall within one percentage point of the targets in section 7.3, item f.

h. For every data-quality issue, the number of rows in `dq_issue_log.csv` is within 10 percent of the configured rate, and every logged row exists in the extracts.

i. With `pandemic` on, no production order has an actual start date from 2020-03-23 to 2020-05-03, and the plant receives no raw material in the same period.

j. With `pandemic` on, shipped revenue in the second quarter of 2020 is 30 to 50 percent below the second quarter of 2019.

k. With `pandemic` on, at least 15 percent of strength-equipment orders placed from April to June 2020 are canceled after waiting, and team-sports days of supply at the end of May 2020 are at least twice the value at the end of May 2019.

l. Every product's average list price in 2019 falls inside the 2019 range of section 5.1, and every raw material's average 2019 price falls inside the range of section 5.2.

m. For every raw material and every month, the purchase price divided by the 2019 anchor equals the index ratio of section 6.7, plus duty where `tariffs` is on, within the supplier difference of plus or minus 3 percent.

n. Gross margin by product department and year stays between 30 and 55 percent outside 2020 to 2022.

## 14. List the documents that change once the team agrees

**Purpose:** name every document the plan affects.

| # | Document | Change |
|---|---|---|
| a | [dataco_us_adaptation_plan.md](dataco_us_adaptation_plan.md) | Superseded by the plan; kept for the record of the DataCo findings |
| b | [business_requirements.md](../requirements/business_requirements.md) | Company description (section 2.1), data sources (section 8), activity dates 2014-01-01 to 2025-12-31, BR-03 trend range, synthetic-data limitations (section 12) |
| c | [data_dictionary_and_source_mapping.md](../requirements/data_dictionary_and_source_mapping.md) | The DataCo source mapping is replaced by the mapping from the three source extracts to `DF_ERP` |
| d | [erp_data_model.md](../data-model/erp_data_model.md) | `sales.customer.segment` codes become CONSUMER, BUSINESS and INSTITUTION; the customer payment rule follows; the decision on the 14 proposed attribute removals is taken with the issue list in section 10 in view |
| e | `PROJECT_PLAN.md` | `DF_ERP` is loaded by the ETL from the source extracts, not written directly by `dfgen`; `dfgen` scope, outputs and settings follow the plan |

## 15. List the exclusions

**Purpose:** record what the first release of the generator leaves out.

| # | Item | Reason |
|---|---|---|
| a | Product launches and discontinuations during the 12 years | Every product sells for the full period, which keeps forecasting fair |
| b | Customer returns | Not in the data model of the first release |
| c | Shipping from a second DC when the nearest DC is short | Backorders are enough for the first release |
| d | Events other than the four in section 6.6 | Four events give the story without hiding the baseline |
| e | Sales outside the United States | The company sells only in the United States |
| f | A plant capacity table | Capacity limits after the lockdown are a `dfgen` setting; the data model stores no capacity records until the future-scope work-center tables exist |
| g | Layoff, government relief and write-off records | The pandemic shows in demand, supply, stock, discounts and expenses; finance stays light |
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
| g | Price index series identifiers and 2019 price anchors | Looked up on FRED and the BLS site, and the anchors checked against current retail and commodity references, before the generator is built | Finance lead and procurement lead |
| h | Tariff rates and dates | Taken from the official notices into `config/tariffs.csv` before the generator is built | Procurement lead |

## 17. List the reference sources

a. DataCo Smart Supply Chain for Big Data Analysis, Mendeley Data, CC BY 4.0, calibration only: https://data.mendeley.com/datasets/8gx2fvg2k6/5

b. US Census Bureau, state population estimates: https://www.census.gov/data/tables/time-series/demo/popest/2020s-state-total.html

c. US Census Bureau, census regions and divisions of the United States: https://www.census.gov/geographies/reference-maps/2010/geo/2010-census-regions-and-divisions-of-the-united-states.html

d. US Bureau of Labor Statistics, Consumer Price Index: https://www.bls.gov/cpi/

e. Federal Reserve Bank of St. Louis (FRED), Producer Price Index by industry, sporting and athletic goods manufacturing: https://fred.stlouisfed.org/series/PCU339920339920

f. US Bureau of Transportation Statistics, freight rates for a 40-foot container from Asia to the United States: https://www.bts.gov/browse-statistical-products-and-data/info-gallery/freight-rates-dollars-40-foot-container-east

g. Proclamation 9705, adjusting imports of steel into the United States (Section 232), Federal Register, 2018-03-15: https://www.govinfo.gov/content/pkg/FR-2018-03-15/pdf/2018-05478.pdf

h. Office of the United States Trade Representative, Section 301 investigation of China, tariff actions and lists: https://ustr.gov/issue-areas/enforcement/section-301-investigations/tariff-actions

i. US International Trade Commission, economic impact of Section 232 and 301 tariffs on US industries (publication 5405): https://www.usitc.gov/publications/332/pub5405.pdf

j. CRU, steel price indexes, for the 2020 to 2021 US hot-rolled coil prices: https://www.crugroup.com/en/data/prices-and-indices/steel-prices/the-cru/

k. Natural rubber prices and the main exporting countries: https://agri.markets/natural-rubber

l. Retail price levels used for the 2019 anchors: home gym equipment pricing trends, https://www.garagegymreviews.com/home-gym-equipment-pricing-trends; home gym costs, https://hydrow.com/blog/how-much-does-a-home-gym-cost/; dumbbell prices per pound, https://powerliftingtechnique.com/cheap-vs-expensive-dumbbells/; youth sports equipment prices, https://www.dickssportinggoods.com/f/youth-sportsequipment-search
