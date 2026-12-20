# DataForge: Enterprise Bus Matrix

| Version | Status | Date | Related documents |
|---|---|---|---|
| 0.1 | Proposed, pending team review | 2026-12-19 | a. [erp_data_model.md](../data-model/erp_data_model.md) v0.1<br>b. [business_requirements.md](../requirements/business_requirements.md) v2.0<br>c. [kpi_dictionary.csv](../requirements/kpi_dictionary.csv)<br>d. [DataForge_Dimensional_Model.xlsx](DataForge_Dimensional_Model.xlsx) |

**Purpose:** show which conformed dimensions describe which business process, so that the dimensions really are shared and a measure from one process can be compared with a measure from another.

`X` marks that the dimension describes the process. `X (n roles)` means the dimension is joined more than once under different names, for example several dates on one fact.

## 1. The matrix

| Business process | Fact table | Type | Slice | date | item | supplier | customer | location | geography | department | ship_mode | movement_type | reason_code | order_profile | purchase_profile | match_status | expense_category | budget_type | open_item_profile |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Purchasing: order placed | `fact_purchase_order` | Transaction | A | X<br>(2 roles) |  | X |  | X |  |  |  |  |  |  | X |  |  |  |  |
| Purchasing: order placed | `fact_purchase_order_line` | Transaction | A | X<br>(2 roles) | X | X |  | X |  |  |  |  |  |  | X |  |  |  |  |
| Purchasing: goods received | `fact_goods_receipt_line` | Transaction | A | X<br>(3 roles) | X | X |  | X |  |  |  |  | X |  |  |  |  |  |  |
| Purchasing: supplier invoiced | `fact_supplier_invoice_line` | Transaction | A | X<br>(2 roles) | X | X |  |  |  |  |  |  |  |  |  | X |  |  |  |
| Purchasing: supplier paid | `fact_supplier_payment` | Transaction | C | X<br>(3 roles) |  | X |  |  |  |  |  |  |  |  |  |  |  |  |  |
| Purchasing: full procure-to-pay lifecycle | `fact_procure_to_pay` | Accumulating snapshot | A | X<br>(7 roles) | X | X |  | X |  |  |  |  |  |  | X | X |  |  |  |
| Inventory: stock moved | `fact_inventory_movement` | Transaction | A | X | X |  |  | X |  |  |  | X |  |  |  |  |  |  |  |
| Inventory: daily position | `fact_inventory_daily` | Periodic snapshot | B | X | X |  |  | X |  |  |  |  |  |  |  |  |  |  |  |
| Inventory: stock transferred | `fact_stock_transfer` | Transaction | B | X<br>(2 roles) | X |  |  | X<br>(2 roles) |  |  |  |  |  |  |  |  |  |  |  |
| Manufacturing: production run | `fact_production_order` | Accumulating snapshot | B | X<br>(3 roles) | X | X |  | X |  |  |  |  | X |  |  |  |  |  |  |
| Manufacturing: material consumed | `fact_production_issue` | Transaction | B | X | X<br>(2 roles) |  |  | X |  |  |  |  |  |  |  |  |  |  |  |
| Sales: customer order line | `fact_sales_order_line` | Transaction | A | X<br>(2 roles) | X |  | X | X | X |  |  |  |  | X |  |  |  |  |  |
| Logistics: order shipped and delivered | `fact_shipment` | Transaction | A | X<br>(3 roles) |  |  | X | X | X |  | X |  |  | X |  |  |  |  |  |
| Sales: customer invoiced | `fact_customer_invoice` | Transaction | C | X<br>(2 roles) |  |  | X |  | X |  |  |  |  |  |  |  |  |  |  |
| Sales: customer paid | `fact_customer_receipt` | Transaction | C | X<br>(3 roles) |  |  | X |  | X |  |  |  |  |  |  |  |  |  |  |
| Finance: operating expense incurred | `fact_operating_expense` | Transaction | C | X |  |  |  |  |  | X |  |  |  |  |  |  | X |  |  |
| Finance: budget set | `fact_budget` | Periodic snapshot | C | X |  |  |  |  |  | X |  |  |  |  |  |  |  | X |  |
| Finance: payables and receivables aged | `fact_open_item_monthly` | Periodic snapshot | C | X<br>(2 roles) |  | X | X |  |  |  |  |  |  |  |  |  |  |  | X |
| **Facts using the dimension** |  |  |  | **18** | **10** | **8** | **5** | **11** | **4** | **2** | **1** | **1** | **2** | **2** | **3** | **2** | **1** | **1** | **1** |

## 2. What the matrix shows

a. **18 fact tables, 16 conformed dimensions.** Every dimension is used by more than one fact, which is the test of a conformed dimension. A dimension used by one fact only would belong inside that fact, not beside it.

b. **`dim_date` is used by every fact**, in up to seven roles on `fact_procure_to_pay`. One physical date table serves them all through role-playing views.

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
| `fact_procure_to_pay` | One row per purchase order line, updated as the line moves through receipt, invoice and payment. |
| `fact_inventory_movement` | One row per stock movement: one item, one site, one event. |
| `fact_inventory_daily` | One row per item, site and day on which the item is stocked at that site. |
| `fact_stock_transfer` | One row per item moved in one transfer from the plant to a distribution center. |
| `fact_production_order` | One row per production order, updated as the run is planned, started and completed. |
| `fact_production_issue` | One row per raw material issued to a production run. |
| `fact_sales_order_line` | One row per product on a customer order. |
| `fact_shipment` | One row per shipped customer order. An order ships once and complete. |
| `fact_customer_invoice` | One row per customer invoice, which is one row per shipped order. |
| `fact_customer_receipt` | One row per payment received from a customer. |
| `fact_operating_expense` | One row per operating expense. |
| `fact_budget` | One row per department, month and budget type. |
| `fact_open_item_monthly` | One row per open payable or receivable document per month end. |

## 4. Rules that follow from the matrix

a. **Never join two facts to each other.** To combine measures from two processes, aggregate each fact to a shared dimension level first, then join the results. Procurement spend, production output and revenue are each aggregated to month before they are set side by side.

b. **Never sum a semi-additive measure across dates.** Inventory balances and open-item balances are additive across items, locations, suppliers and customers, but across dates only the closing value of the chosen day is meaningful.

c. **An unresolved key points at -1, never at null.** Every dimension holds an unknown member, so an inner join never silently drops fact rows.

