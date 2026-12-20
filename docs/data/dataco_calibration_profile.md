# DataForge: DataCo Calibration Profile

| Version | Status | Date | Related documents |
|---|---|---|---|
| 0.1 | Measured | 2026-12-18 | a. [synthetic_data_plan.md](synthetic_data_plan.md), section 12<br>b. [PHASE_0_SETUP_AND_PROFILING.md](../../PHASE_0_SETUP_AND_PROFILING.md), task 6 |

**Purpose:** record every DataCo figure that the `dfgen` generator adopts, adjusts or replaces, with the columns used, so anyone can reproduce each figure from the downloaded file by running `uv run python notebooks/dataco_calibration.py`.

DataCo is the public DataCo Smart Supply Chain dataset, downloaded with `uv run dfgen download` into `data/raw/dataco/` (manifest: `data/manifests/dataco.json`). The file `DataCoSupplyChainDataset.csv` has 180,519 order lines. An order is one distinct `Order Id`; shares "of orders" count each order once.

## 1. Measure the shipping-mode shares

a. **Columns:** `Shipping Mode`, one value per order.

b. **Measured:** Standard Class 59.8, Second Class 19.4, First Class 15.3, Same Day 5.4 percent of orders.

c. **Decision:** adopt (synthetic data plan section 7.1, item f).

## 2. Measure the promised days per mode

a. **Columns:** `Days for shipment (scheduled)` by `Shipping Mode`.

b. **Measured:** Standard Class 4, Second Class 2, First Class 1, Same Day 0. Every order of a mode has the same value.

c. **Decision:** adopt (synthetic data plan section 7.1, item d).

## 3. Measure the late deliveries

a. **Columns:** `Delivery Status` equal to `Late delivery`, by `Shipping Mode`; `Days for shipping (real)`.

b. **Measured:** 54.8 percent of orders are late overall: First Class 95.3, Second Class 76.7, Same Day 46.1, Standard Class 38.1 percent. Every First Class order took exactly 2 days, against 1 day promised, which is why nearly all First Class orders are late.

c. **Decision:** replace with about 8 percent late in normal times, caused by backorders and transit (synthetic data plan section 7.1, item e).

## 4. Measure the lines per order

a. **Columns:** count of rows per `Order Id`.

b. **Measured:** average 2.75 lines; 1 line on 30.2 percent of orders, then 2, 3, 4 and 5 lines on 17.4, 17.3, 17.8 and 17.3 percent.

c. **Decision:** adjust: keep the average close to 2.75 overall and vary the count by segment (synthetic data plan section 6.4).

## 5. Measure the units per line

a. **Columns:** `Order Item Quantity`.

b. **Measured:** 1 unit on 54.9 percent of lines, then 2, 3, 4 and 5 units on 11.3 percent each.

c. **Decision:** adopt for consumers; larger quantities for businesses and institutions (synthetic data plan section 6.4).

## 6. Measure the discount rates

a. **Columns:** `Order Item Discount Rate`, rounded to 2 decimals.

b. **Measured:** 18 fixed rates from 0 to 25 percent, each on 5.6 percent of lines. An even spread over fixed values is a sign of machine-made data.

c. **Decision:** replace with the segment rules of the synthetic data plan section 6.8, item a.

## 7. Measure the customer segments

a. **Columns:** `Customer Segment`, one value per order.

b. **Measured:** Consumer 51.9, Corporate 30.2, Home Office 17.9 percent of orders.

c. **Decision:** adjust to CONSUMER 60, BUSINESS 25 and INSTITUTION 15 percent for a fitness and team-sports company.

## 8. Measure the cost as a share of price

a. **Columns:** implied cost share = (`Order Item Total` minus `Order Profit Per Order`) divided by `Order Item Total`; median per `Product Name`.

b. **Measured:** the product medians run from 71.0 to 75.3 percent between the 10th and 90th percentile, and from 64.3 to 86.2 percent at the extremes.

c. **Decision:** replace. The generator sets landed cost and made-product cost from real 2019 price levels (synthetic data plan sections 5.3 and 5.4), which gives cost shares of 40 to 65 percent, typical of sporting goods.

## 9. Measure the canceled and suspected-fraud orders

a. **Columns:** `Order Status`, one value per order.

b. **Measured:** CANCELED 2.1 and SUSPECTED_FRAUD 2.3 percent of orders.

c. **Decision:** adopt about 2 and about 1 percent (synthetic data plan section 6.8, item b).

## 10. Measure the product concentration

a. **Columns:** sum of `Sales` per `Product Name`; share of the top ten products.

b. **Measured:** 94.8 percent of sales from 2015-01 to 2017-09 (`order date (DateOrders)`), and 90.0 percent over the whole file.

c. **Decision:** replace with the balance rule of the synthetic data plan section 6.1, item c.

## 11. Read the file correctly

a. `DataCoSupplyChainDataset.csv` is encoded in ISO-8859-1 (latin-1), not UTF-8; the script reads the file with `encoding="latin-1"`.

b. DataCo rows never enter `DF_ERP`. The figures above are the only use of DataCo in the project.
