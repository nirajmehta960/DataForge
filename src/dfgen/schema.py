"""Columns, types, keys and owning source system of every truth table (erp_data_model.md)."""

from dataclasses import dataclass

STANDARD = [
    ("source_system", "text"),
    ("source_record_id", "text"),
    ("created_at", "datetime"),
    ("modified_at", "datetime"),
]


@dataclass(frozen=True)
class Table:
    system: str
    columns: list[tuple[str, str]]

    @property
    def names(self) -> list[str]:
        return [c for c, _ in self.columns] + [c for c, _ in STANDARD]


@dataclass(frozen=True)
class ForeignKey:
    table: str
    column: str
    ref_table: str
    ref_column: str


# Kinds: int, dec2 (money), dec3 (quantity), dec4 (unit cost), date, datetime, text, flag.
TABLES: dict[str, Table] = {
    "ref.state": Table("REF", [("state_code", "text"), ("state_name", "text"), ("region", "text")]),
    "ref.location": Table(
        "REF",
        [
            ("location_id", "int"),
            ("location_code", "text"),
            ("location_name", "text"),
            ("location_type", "text"),
            ("state_code", "text"),
        ],
    ),
    "ref.product_department": Table(
        "PWS", [("product_department_id", "int"), ("product_department_name", "text")]
    ),
    "ref.item_category": Table(
        "PWS", [("category_id", "int"), ("category_name", "text"), ("product_department_id", "int")]
    ),
    "ref.item": Table(
        "PWS",
        [
            ("item_id", "int"),
            ("item_code", "text"),
            ("item_name", "text"),
            ("category_id", "int"),
            ("item_type", "text"),
            ("make_buy_flag", "text"),
            ("unit_of_measure", "text"),
            ("list_price", "dec2"),
            ("is_active", "flag"),
        ],
    ),
    # Dated list-price history of sellable items (one row per price version); feeds SCD2 dim_item.
    "ref.item_price_history": Table(
        "PWS",
        [
            ("item_price_history_id", "int"),
            ("item_id", "int"),
            ("effective_from", "date"),
            ("effective_to", "date"),
            ("list_price", "dec2"),
        ],
    ),
    "ref.department": Table("REF", [("department_id", "int"), ("department_name", "text")]),
    "ref.reason_code": Table(
        "REF", [("reason_code", "text"), ("description", "text"), ("reason_category", "text")]
    ),
    "ref.service_area": Table(
        "REF", [("state_code", "text"), ("location_id", "int"), ("distance_miles", "dec2")]
    ),
    "ref.freight_rate": Table(
        "REF",
        [
            ("freight_rate_id", "int"),
            ("ship_mode", "text"),
            ("min_distance_miles", "dec2"),
            ("max_distance_miles", "dec2"),
            ("cost_per_unit", "dec2"),
        ],
    ),
    "proc.supplier": Table(
        "PWS",
        [
            ("supplier_id", "int"),
            ("supplier_code", "text"),
            ("supplier_name", "text"),
            ("classification", "text"),
            ("country_code", "text"),
            ("payment_terms_days", "int"),
            ("status", "text"),
        ],
    ),
    "proc.supplier_item": Table(
        "PWS",
        [
            ("supplier_id", "int"),
            ("item_id", "int"),
            ("unit_price", "dec4"),
            ("lead_time_days", "int"),
            ("is_preferred", "flag"),
        ],
    ),
    "proc.purchase_order": Table(
        "PWS",
        [
            ("po_id", "int"),
            ("po_number", "text"),
            ("supplier_id", "int"),
            ("location_id", "int"),
            ("po_date", "date"),
            ("expected_delivery_date", "date"),
            ("status", "text"),
            ("is_expedited", "flag"),
            ("expedite_cost", "dec2"),
        ],
    ),
    "proc.purchase_order_line": Table(
        "PWS",
        [
            ("po_line_id", "int"),
            ("po_id", "int"),
            ("line_number", "int"),
            ("item_id", "int"),
            ("ordered_quantity", "dec3"),
            ("unit_price", "dec4"),
            ("canceled_quantity", "dec3"),
        ],
    ),
    "proc.goods_receipt": Table(
        "PWS",
        [
            ("receipt_id", "int"),
            ("receipt_number", "text"),
            ("po_id", "int"),
            ("location_id", "int"),
            ("receipt_date", "date"),
        ],
    ),
    "proc.goods_receipt_line": Table(
        "PWS",
        [
            ("receipt_line_id", "int"),
            ("receipt_id", "int"),
            ("po_line_id", "int"),
            ("received_quantity", "dec3"),
            ("accepted_quantity", "dec3"),
            ("rejected_quantity", "dec3"),
            ("rejection_reason_code", "text"),
        ],
    ),
    "inv.item_location_policy": Table(
        "PWS",
        [
            ("item_id", "int"),
            ("location_id", "int"),
            ("reorder_point", "dec3"),
            ("reorder_quantity", "dec3"),
        ],
    ),
    "inv.stock_transfer": Table(
        "PWS",
        [
            ("transfer_id", "int"),
            ("transfer_number", "text"),
            ("item_id", "int"),
            ("from_location_id", "int"),
            ("to_location_id", "int"),
            ("ship_date", "date"),
            ("receipt_date", "date"),
            ("quantity", "dec3"),
            ("is_expedited", "flag"),
            ("expedite_cost", "dec2"),
        ],
    ),
    "inv.inventory_transaction": Table(
        "PWS",
        [
            ("transaction_id", "int"),
            ("item_id", "int"),
            ("location_id", "int"),
            ("transaction_date", "date"),
            ("transaction_type", "text"),
            ("quantity", "dec3"),
            ("unit_cost", "dec4"),
            ("value", "dec2"),
            ("average_cost_after", "dec4"),
            ("receipt_line_id", "int"),
            ("production_issue_id", "int"),
            ("production_order_id", "int"),
            ("transfer_id", "int"),
            ("order_line_id", "int"),
        ],
    ),
    "mfg.bom": Table(
        "PWS",
        [
            ("finished_item_id", "int"),
            ("component_item_id", "int"),
            ("quantity_per_unit", "dec3"),
        ],
    ),
    "mfg.production_order": Table(
        "PWS",
        [
            ("production_order_id", "int"),
            ("production_order_number", "text"),
            ("item_id", "int"),
            ("location_id", "int"),
            ("planned_quantity", "dec3"),
            ("planned_start_date", "date"),
            ("actual_start_date", "date"),
            ("completion_date", "date"),
            ("good_quantity", "dec3"),
            ("scrap_quantity", "dec3"),
            ("status", "text"),
            ("delay_days", "int"),
            ("delay_reason_code", "text"),
            ("delayed_by_po_line_id", "int"),
        ],
    ),
    "mfg.production_issue": Table(
        "PWS",
        [
            ("production_issue_id", "int"),
            ("production_order_id", "int"),
            ("component_item_id", "int"),
            ("issue_date", "date"),
            ("issued_quantity", "dec3"),
        ],
    ),
    "sales.customer": Table(
        "OMS",
        [
            ("customer_id", "int"),
            ("customer_code", "text"),
            ("segment", "text"),
            ("city", "text"),
            ("state_code", "text"),
            ("postal_code", "text"),
        ],
    ),
    "sales.sales_order": Table(
        "OMS",
        [
            ("order_id", "int"),
            ("order_number", "text"),
            ("customer_id", "int"),
            ("order_datetime", "datetime"),
            ("order_status", "text"),
            ("payment_type", "text"),
        ],
    ),
    "sales.sales_order_line": Table(
        "OMS",
        [
            ("order_line_id", "int"),
            ("order_id", "int"),
            ("item_id", "int"),
            ("quantity", "dec3"),
            ("unit_price", "dec2"),
            ("discount_amount", "dec2"),
            ("net_amount", "dec2"),
        ],
    ),
    "sales.shipment": Table(
        "OMS",
        [
            ("shipment_id", "int"),
            ("order_id", "int"),
            ("ship_from_location_id", "int"),
            ("ship_datetime", "datetime"),
            ("ship_mode", "text"),
            ("scheduled_ship_days", "int"),
            ("actual_ship_days", "int"),
            ("delivery_status", "text"),
            ("freight_cost", "dec2"),
        ],
    ),
    "fin.supplier_invoice": Table(
        "ACCT",
        [
            ("supplier_invoice_id", "int"),
            ("supplier_id", "int"),
            ("supplier_invoice_number", "text"),
            ("invoice_date", "date"),
            ("due_date", "date"),
        ],
    ),
    "fin.supplier_invoice_line": Table(
        "ACCT",
        [
            ("supplier_invoice_line_id", "int"),
            ("supplier_invoice_id", "int"),
            ("po_line_id", "int"),
            ("invoiced_quantity", "dec3"),
            ("unit_price", "dec4"),
            ("line_amount", "dec2"),
        ],
    ),
    "fin.supplier_payment": Table(
        "ACCT",
        [
            ("supplier_payment_id", "int"),
            ("supplier_invoice_id", "int"),
            ("payment_date", "date"),
            ("amount", "dec2"),
        ],
    ),
    "fin.customer_invoice": Table(
        "ACCT",
        [
            ("customer_invoice_id", "int"),
            ("invoice_number", "text"),
            ("shipment_id", "int"),
            ("invoice_date", "date"),
            ("due_date", "date"),
            ("amount", "dec2"),
        ],
    ),
    "fin.customer_receipt": Table(
        "ACCT",
        [
            ("customer_receipt_id", "int"),
            ("customer_invoice_id", "int"),
            ("receipt_date", "date"),
            ("amount", "dec2"),
        ],
    ),
    "fin.budget": Table(
        "ACCT",
        [
            ("budget_id", "int"),
            ("department_id", "int"),
            ("budget_month", "date"),
            ("budget_type", "text"),
            ("budget_amount", "dec2"),
        ],
    ),
    "fin.operating_expense": Table(
        "ACCT",
        [
            ("expense_id", "int"),
            ("department_id", "int"),
            ("expense_date", "date"),
            ("expense_category", "text"),
            ("amount", "dec2"),
        ],
    ),
}

FOREIGN_KEYS: list[ForeignKey] = [
    ForeignKey("ref.location", "state_code", "ref.state", "state_code"),
    ForeignKey(
        "ref.item_category",
        "product_department_id",
        "ref.product_department",
        "product_department_id",
    ),
    ForeignKey("ref.item", "category_id", "ref.item_category", "category_id"),
    ForeignKey("ref.item_price_history", "item_id", "ref.item", "item_id"),
    ForeignKey("ref.service_area", "state_code", "ref.state", "state_code"),
    ForeignKey("ref.service_area", "location_id", "ref.location", "location_id"),
    ForeignKey("proc.supplier_item", "supplier_id", "proc.supplier", "supplier_id"),
    ForeignKey("proc.supplier_item", "item_id", "ref.item", "item_id"),
    ForeignKey("proc.purchase_order", "supplier_id", "proc.supplier", "supplier_id"),
    ForeignKey("proc.purchase_order", "location_id", "ref.location", "location_id"),
    ForeignKey("proc.purchase_order_line", "po_id", "proc.purchase_order", "po_id"),
    ForeignKey("proc.purchase_order_line", "item_id", "ref.item", "item_id"),
    ForeignKey("proc.goods_receipt", "po_id", "proc.purchase_order", "po_id"),
    ForeignKey("proc.goods_receipt", "location_id", "ref.location", "location_id"),
    ForeignKey("proc.goods_receipt_line", "receipt_id", "proc.goods_receipt", "receipt_id"),
    ForeignKey("proc.goods_receipt_line", "po_line_id", "proc.purchase_order_line", "po_line_id"),
    ForeignKey(
        "proc.goods_receipt_line", "rejection_reason_code", "ref.reason_code", "reason_code"
    ),
    ForeignKey("inv.item_location_policy", "item_id", "ref.item", "item_id"),
    ForeignKey("inv.item_location_policy", "location_id", "ref.location", "location_id"),
    ForeignKey("inv.stock_transfer", "item_id", "ref.item", "item_id"),
    ForeignKey("inv.stock_transfer", "from_location_id", "ref.location", "location_id"),
    ForeignKey("inv.stock_transfer", "to_location_id", "ref.location", "location_id"),
    ForeignKey("inv.inventory_transaction", "item_id", "ref.item", "item_id"),
    ForeignKey("inv.inventory_transaction", "location_id", "ref.location", "location_id"),
    ForeignKey(
        "inv.inventory_transaction", "receipt_line_id", "proc.goods_receipt_line", "receipt_line_id"
    ),
    ForeignKey(
        "inv.inventory_transaction",
        "production_issue_id",
        "mfg.production_issue",
        "production_issue_id",
    ),
    ForeignKey(
        "inv.inventory_transaction",
        "production_order_id",
        "mfg.production_order",
        "production_order_id",
    ),
    ForeignKey("inv.inventory_transaction", "transfer_id", "inv.stock_transfer", "transfer_id"),
    ForeignKey(
        "inv.inventory_transaction", "order_line_id", "sales.sales_order_line", "order_line_id"
    ),
    ForeignKey("mfg.bom", "finished_item_id", "ref.item", "item_id"),
    ForeignKey("mfg.bom", "component_item_id", "ref.item", "item_id"),
    ForeignKey("mfg.production_order", "item_id", "ref.item", "item_id"),
    ForeignKey("mfg.production_order", "location_id", "ref.location", "location_id"),
    ForeignKey("mfg.production_order", "delay_reason_code", "ref.reason_code", "reason_code"),
    ForeignKey(
        "mfg.production_order",
        "delayed_by_po_line_id",
        "proc.purchase_order_line",
        "po_line_id",
    ),
    ForeignKey(
        "mfg.production_issue",
        "production_order_id",
        "mfg.production_order",
        "production_order_id",
    ),
    ForeignKey("mfg.production_issue", "component_item_id", "ref.item", "item_id"),
    ForeignKey("sales.customer", "state_code", "ref.state", "state_code"),
    ForeignKey("sales.sales_order", "customer_id", "sales.customer", "customer_id"),
    ForeignKey("sales.sales_order_line", "order_id", "sales.sales_order", "order_id"),
    ForeignKey("sales.sales_order_line", "item_id", "ref.item", "item_id"),
    ForeignKey("sales.shipment", "order_id", "sales.sales_order", "order_id"),
    ForeignKey("sales.shipment", "ship_from_location_id", "ref.location", "location_id"),
    ForeignKey("fin.supplier_invoice", "supplier_id", "proc.supplier", "supplier_id"),
    ForeignKey(
        "fin.supplier_invoice_line",
        "supplier_invoice_id",
        "fin.supplier_invoice",
        "supplier_invoice_id",
    ),
    ForeignKey("fin.supplier_invoice_line", "po_line_id", "proc.purchase_order_line", "po_line_id"),
    ForeignKey(
        "fin.supplier_payment",
        "supplier_invoice_id",
        "fin.supplier_invoice",
        "supplier_invoice_id",
    ),
    ForeignKey("fin.customer_invoice", "shipment_id", "sales.shipment", "shipment_id"),
    ForeignKey(
        "fin.customer_receipt",
        "customer_invoice_id",
        "fin.customer_invoice",
        "customer_invoice_id",
    ),
    ForeignKey("fin.budget", "department_id", "ref.department", "department_id"),
    ForeignKey("fin.operating_expense", "department_id", "ref.department", "department_id"),
]
