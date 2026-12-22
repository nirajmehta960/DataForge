# DataForge: Enterprise Bus Matrix

| Version | Status | Date | Related documents |
|---|---|---|---|
| 0.2 | Updated to the built `DF_DW` (live schema export) | 2026-12-21 | a. [erp_data_model.md](../data-model/erp_data_model.md) v0.1<br>b. [business_requirements.md](../requirements/business_requirements.md) v2.0<br>c. [kpi_dictionary.csv](../requirements/kpi_dictionary.csv)<br>d. [olap_data_dictionary.md](olap_data_dictionary.md), the column-level dictionary of the built warehouse |

**Purpose:** show which conformed dimensions describe which business process, so that the dimensions really are shared and a measure from one process can be compared with a measure from another.

`X` marks that the dimension describes the process. `X (n roles)` means the fact holds more than one foreign key to the same dimension. The role names are the foreign key columns, for example `order_date_key` and `ship_date_key`.

The matrix is built from the 81 foreign keys of the built `DF_DW`. `Slice` is the `dfgen` build slice that produces the fact's source rows: A is buy, stock, sell; C is money; B is make ([PHASE_4_SYNTHETIC_DATA_GENERATOR.md](../../PHASE_4_SYNTHETIC_DATA_GENERATOR.md) section 5). All three slices are built and loaded.

## 1. The matrix

| Business process | Fact table | Type | Slice | date | item | supplier | customer | location | geography | department | ship_mode | movement_type | reason_code | order_profile | purchase_profile | expense_category | budget_type | ageing_bucket |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Purchasing: order placed | `fact_purchase_order` | Transaction | A | X<br>(2 roles:<br>`po_date_key`,<br>`expected_date_key`) |  | X |  | X |  |  |  |  |  |  | X |  |  |  |
| Purchasing: order placed | `fact_purchase_order_line` | Transaction | A | X | X | X |  | X |  |  |  |  |  |  | X |  |  |  |
| Purchasing: goods received | `fact_goods_receipt_line` | Transaction | A | X | X | X |  | X |  |  |  |  | X |  |  |  |  |  |
| Purchasing: supplier invoiced | `fact_supplier_invoice_line` | Transaction | C | X | X | X |  | X |  |  |  |  |  |  |  |  |  |  |
| Purchasing: supplier paid | `fact_supplier_payment` | Transaction | C | X |  | X |  |  |  |  |  |  |  |  |  |  |  |  |
| Purchasing: full procure-to-pay lifecycle | `fact_procure_to_pay` | Accumulating snapshot | A, C | X | X | X |  | X |  |  |  |  |  |  | X |  |  |  |
| Inventory: stock moved | `fact_inventory_movement` | Transaction | A | X | X |  |  | X |  |  |  | X |  |  |  |  |  |  |
| Inventory: daily position | `fact_inventory_daily` | Periodic snapshot | A | X | X |  |  | X |  |  |  |  |  |  |  |  |  |  |
| Inventory: stock transferred | `fact_stock_transfer` | Transaction | A | X<br>(2 roles:<br>`ship_date_key`,<br>`receipt_date_key`) | X |  |  | X<br>(2 roles:<br>`from_location_key`,<br>`to_location_key`) |  |  |  |  |  |  |  |  |  |  |
| Manufacturing: production run | `fact_production_order` | Accumulating snapshot | B | X<br>(2 roles:<br>`planned_start_date_key`,<br>`completion_date_key`) | X | X<br>(`delay_supplier_key`) |  | X |  |  |  |  | X |  |  |  |  |  |
| Manufacturing: material consumed | `fact_production_issue` | Transaction | B | X | X<br>(2 roles:<br>`product_item_key`,<br>`component_item_key`) |  |  | X |  |  |  |  |  |  |  |  |  |  |
| Sales: customer order line | `fact_sales_order_line` | Transaction | A | X<br>(2 roles:<br>`order_date_key`,<br>`ship_date_key`) | X |  | X | X<br>(`ship_from_location_key`) | X |  | X |  |  | X |  |  |  |  |
| Logistics: order shipped and delivered | `fact_shipment` | Transaction | A | X<br>(2 roles:<br>`order_date_key`,<br>`ship_date_key`) |  |  | X | X<br>(`ship_from_location_key`) | X |  | X |  |  | X |  |  |  |  |
| Sales: customer invoiced | `fact_customer_invoice` | Transaction | C | X<br>(2 roles:<br>`invoice_date_key`,<br>`due_date_key`) |  |  | X |  | X |  |  |  |  |  |  |  |  |  |
| Sales: customer paid | `fact_customer_receipt` | Transaction | C | X |  |  | X |  | X |  |  |  |  |  |  |  |  |  |
| Finance: operating expense incurred | `fact_operating_expense` | Transaction | C | X |  |  |  |  |  | X |  |  |  |  |  | X |  |  |
| Finance: budget set | `fact_budget` | Periodic snapshot | C | X |  |  |  |  |  | X |  |  |  |  |  |  | X |  |
| Finance: payables and receivables aged | `fact_open_item_monthly` | Periodic snapshot | C | X |  | X | X |  | X |  |  |  |  |  |  |  |  | X |
| **Facts using the dimension** |  |  |  | **18** | **10** | **8** | **5** | **12** | **5** | **2** | **2** | **1** | **2** | **2** | **3** | **1** | **1** | **1** |

A single `X` with a column name in brackets is one foreign key whose name differs from the dimension key.

## 2. What the matrix shows

a. **18 fact tables, 15 conformed dimensions, 73 fact-to-dimension pairs, 81 foreign keys.** Eleven dimensions are used by two or more facts. Four small lookups serve one fact each: `dim_movement_type`, `dim_expense_category`, `dim_budget_type` and `dim_ageing_bucket`. They stay as dimensions so the fact holds a key and Power BI gets a slicer table.

b. **`dim_date` is used by every fact**, in up to two roles on one fact. Six facts join it twice. Across all facts it is joined 24 times under 16 role names. One physical `dw.dim_date` and one `rpt.vw_dim_date` serve every role.

c. **`dim_item`, `dim_supplier` and `dim_location` cross process boundaries.** That is what lets procurement spend be compared with production output and with revenue, which is the cross-department question in requirements section 2.4a.

d. **No fact joins to a dimension it does not need.** Finance facts carry no item key, because budgets and operating expenses are not held by item.

## 3. Grain, stated once per fact

| Fact table | Grain |
|---|---|
| `fact_purchase_order` | One row per purchase order header. |
| `fact_purchase_order_line` | One row per item on a purchase order. |
| `fact_goods_receipt_line` | One row per purchase order line in a delivery. |
| `fact_supplier_invoice_line` | One row per purchase order line billed on a supplier invoice. |
| `fact_supplier_payment` | One row per supplier payment. One payment settles one invoice in full in the first release. |
| `fact_procure_to_pay` | One row per purchase order line, with accepted and invoiced quantity and value to date. Rebuilt on every load. |
| `fact_inventory_movement` | One row per stock movement: one item, one site, one event. |
| `fact_inventory_daily` | One row per item, site and day, for every item and site with a stocking policy, from 2009-12-31 to 2019-12-31. |
| `fact_stock_transfer` | One row per transfer of one item from the plant to a distribution center. |
| `fact_production_order` | One row per production order. The completion date key is -1 until the run completes. |
| `fact_production_issue` | One row per raw material issued to a production run. |
| `fact_sales_order_line` | One row per product on a customer order. |
| `fact_shipment` | One row per shipped customer order. An order ships once and complete. |
| `fact_customer_invoice` | One row per customer invoice, which is one row per shipped order. |
| `fact_customer_receipt` | One row per payment received from a customer. |
| `fact_operating_expense` | One row per department, month and expense category. |
| `fact_budget` | One row per department, month and budget type. |
| `fact_open_item_monthly` | One row per open payable or receivable invoice per month end, from 2010-01-31 to 2019-12-31. |

## 4. Rules that follow from the matrix

a. **Never join two facts to each other.** To combine measures from two processes, aggregate each fact to a shared dimension level first, then join the results. Procurement spend, production output and revenue are each aggregated to month before they are set side by side.

b. **Never sum a semi-additive measure across dates.** Inventory balances and open-item balances are additive across items, locations, suppliers and customers, but across dates only the closing value of the chosen day is meaningful.

c. **An unresolved key points at -1, never at null.** Every dimension holds an unknown member, and every foreign key column is `NOT NULL`, so an inner join never silently drops fact rows.
