"""Turn truth tables and master history into clean extract frames of formatted text.

Columns starting with an underscore steer the writer (file month, row order) and are never
written. Order management dates are MM/DD/YYYY HH:MM; purchasing and warehouse dates are ISO.
"""

import numpy as np
import pandas as pd

OMS, PWS, ACCT = "order_management", "purchasing_warehouse", "accounting"


def money(s: pd.Series) -> pd.Series:
    return s.map(lambda v: "" if pd.isna(v) else f"{float(v):.2f}")


def acct_money(s: pd.Series, formatted: bool = True) -> pd.Series:
    if not formatted:
        return money(s)
    return s.map(lambda v: "" if pd.isna(v) else f"${float(v):,.2f}")


def acct_date(s: pd.Series) -> pd.Series:
    return pd.to_datetime(s).dt.strftime("%d-%b-%Y").fillna("")


def cost(s: pd.Series) -> pd.Series:
    return s.map(lambda v: "" if pd.isna(v) else f"{float(v):.4f}")


def qty(s: pd.Series) -> pd.Series:
    """Three decimals with trailing zeros dropped, never exponent notation."""
    return s.map(lambda v: "" if pd.isna(v) else f"{float(v):.3f}".rstrip("0").rstrip("."))


def flag(s: pd.Series) -> pd.Series:
    return s.map(lambda v: "1" if bool(v) else "0")


def us_datetime(s: pd.Series) -> pd.Series:
    return pd.to_datetime(s).dt.strftime("%m/%d/%Y %H:%M")


def iso_date(s: pd.Series) -> pd.Series:
    return pd.to_datetime(s).dt.strftime("%Y-%m-%d").fillna("")


def month_of(s: pd.Series) -> pd.Series:
    return pd.to_datetime(s).dt.strftime("%Y_%m")


def _text(s: pd.Series) -> pd.Series:
    return s.map(lambda v: "" if pd.isna(v) else str(v))


def _frame(columns: dict, month: pd.Series) -> pd.DataFrame:
    df = pd.DataFrame(columns)
    df["_month"] = month.to_numpy()
    df["_order"] = np.arange(len(df))
    return df


def build_frames(
    truth: dict[str, pd.DataFrame], history: dict[str, pd.DataFrame], format_acct: bool = True
) -> dict:
    """Map every truth table to its extract frame, keyed '<system>/<stem>'."""
    t = truth
    loc_code = t["ref.location"].set_index("location_id")["location_code"]
    item_code = t["ref.item"].set_index("item_id")["item_code"]
    item_uom = t["ref.item"].set_index("item_id")["unit_of_measure"]
    sup_code = t["proc.supplier"].set_index("supplier_id")["supplier_code"]
    dept_name = t["ref.department"].set_index("department_id")["department_name"]
    customers = t["sales.customer"]
    cust_code = customers.set_index("customer_id")["customer_code"]
    orders = t["sales.sales_order"]
    order_no = orders.set_index("order_id")["order_number"]
    order_dt = orders.set_index("order_id")["order_datetime"]
    po = t["proc.purchase_order"]
    po_no = po.set_index("po_id")["po_number"]
    po_date = po.set_index("po_id")["po_date"]
    pol = t["proc.purchase_order_line"]
    gr = t["proc.goods_receipt"]
    gr_no = gr.set_index("receipt_id")["receipt_number"]
    gr_date = gr.set_index("receipt_id")["receipt_date"]
    frames = {}

    frames[f"{OMS}/customer"] = _frame(
        {
            "record_id": customers["source_record_id"],
            "customer_code": customers["customer_code"],
            "segment": customers["segment"],
            "city": customers["city"],
            "state": customers["state_code"],
            "zip": customers["postal_code"].astype(str),
            "created": us_datetime(customers["created_at"]),
        },
        month_of(customers["created_at"]),
    )
    frames[f"{OMS}/sales_order"] = _frame(
        {
            "record_id": orders["source_record_id"],
            "order_number": orders["order_number"],
            "customer_code": orders["customer_id"].map(cust_code),
            "order_datetime": us_datetime(orders["order_datetime"]),
            "order_status": orders["order_status"],
            "payment_type": orders["payment_type"],
        },
        month_of(orders["order_datetime"]),
    )
    lines = t["sales.sales_order_line"]
    frames[f"{OMS}/sales_order_line"] = _frame(
        {
            "record_id": lines["source_record_id"],
            "order_number": lines["order_id"].map(order_no),
            "line_number": lines["source_record_id"].str[-2:].str.lstrip("0"),
            "item_code": lines["item_id"].map(item_code),
            "quantity": qty(lines["quantity"]),
            "unit_price": money(lines["unit_price"]),
            "discount_amount": money(lines["discount_amount"]),
            "net_amount": money(lines["net_amount"]),
        },
        month_of(lines["order_id"].map(order_dt)),
    )
    sh = t["sales.shipment"]
    ship = _frame(
        {
            "record_id": sh["source_record_id"],
            "order_number": sh["order_id"].map(order_no),
            "ship_from": sh["ship_from_location_id"].map(loc_code),
            "ship_datetime": us_datetime(sh["ship_datetime"]),
            "ship_mode": sh["ship_mode"],
            "scheduled_ship_days": sh["scheduled_ship_days"].astype(int).astype(str),
            "actual_ship_days": sh["actual_ship_days"].astype(int).astype(str),
            "delivery_status": sh["delivery_status"],
            "freight_cost": money(sh["freight_cost"]),
        },
        month_of(sh["ship_datetime"]),
    )
    ship["_order_datetime"] = pd.to_datetime(sh["order_id"].map(order_dt)).to_numpy()
    frames[f"{OMS}/shipment"] = ship

    frames[f"{PWS}/purchase_order"] = _frame(
        {
            "record_id": po["source_record_id"],
            "po_number": po["po_number"],
            "supplier_code": po["supplier_id"].map(sup_code),
            "location_code": po["location_id"].map(loc_code),
            "po_date": iso_date(po["po_date"]),
            "expected_delivery_date": iso_date(po["expected_delivery_date"]),
            "status": po["status"],
            "is_expedited": flag(po["is_expedited"]),
            "expedite_cost": money(po["expedite_cost"]),
        },
        month_of(po["po_date"]),
    )
    frames[f"{PWS}/purchase_order_line"] = _frame(
        {
            "record_id": pol["source_record_id"],
            "po_number": pol["po_id"].map(po_no),
            "line_number": pol["line_number"].astype(int).astype(str),
            "item_code": pol["item_id"].map(item_code),
            "ordered_quantity": qty(pol["ordered_quantity"]),
            "unit_price": cost(pol["unit_price"]),
            "canceled_quantity": qty(pol["canceled_quantity"]),
        },
        month_of(pol["po_id"].map(po_date)),
    )
    frames[f"{PWS}/goods_receipt"] = _frame(
        {
            "record_id": gr["source_record_id"],
            "receipt_number": gr["receipt_number"],
            "po_number": gr["po_id"].map(po_no),
            "location_code": gr["location_id"].map(loc_code),
            "receipt_date": iso_date(gr["receipt_date"]),
        },
        month_of(gr["receipt_date"]),
    )
    grl = t["proc.goods_receipt_line"]
    line_po = pol.set_index("po_line_id")
    grl_frame = _frame(
        {
            "record_id": grl["source_record_id"],
            "receipt_number": grl["receipt_id"].map(gr_no),
            "po_number": grl["po_line_id"].map(line_po["po_id"]).map(po_no),
            "po_line_number": grl["po_line_id"].map(line_po["line_number"]).astype(int).astype(str),
            "received_quantity": qty(grl["received_quantity"]),
            "accepted_quantity": qty(grl["accepted_quantity"]),
            "rejected_quantity": qty(grl["rejected_quantity"]),
            "rejection_reason_code": _text(grl["rejection_reason_code"]),
        },
        month_of(grl["receipt_id"].map(gr_date)),
    )
    grl_frame["_uom"] = grl["po_line_id"].map(line_po["item_id"]).map(item_uom).to_numpy()
    frames[f"{PWS}/goods_receipt_line"] = grl_frame
    tr = t["inv.stock_transfer"]
    frames[f"{PWS}/stock_transfer"] = _frame(
        {
            "record_id": tr["source_record_id"],
            "transfer_number": tr["transfer_number"],
            "item_code": tr["item_id"].map(item_code),
            "from_location_code": tr["from_location_id"].map(loc_code),
            "to_location_code": tr["to_location_id"].map(loc_code),
            "ship_date": iso_date(tr["ship_date"]),
            "receipt_date": iso_date(tr["receipt_date"]),
            "quantity": qty(tr["quantity"]),
            "is_expedited": flag(tr["is_expedited"]),
            "expedite_cost": money(tr["expedite_cost"]),
        },
        month_of(tr["ship_date"]),
    )

    bom = t["mfg.bom"]
    frames[f"{PWS}/bom"] = _frame(
        {
            "finished_item_code": bom["finished_item_id"].map(item_code),
            "component_item_code": bom["component_item_id"].map(item_code),
            "quantity_per_unit": qty(bom["quantity_per_unit"]),
        },
        pd.Series([""] * len(bom)),
    )
    mo = t["mfg.production_order"]
    mo_no = mo.set_index("production_order_id")["production_order_number"]
    mo_delay_po = mo["delayed_by_po_line_id"].map(line_po["po_id"]).map(po_no).fillna("")
    mo_delay_ln = (
        mo["delayed_by_po_line_id"]
        .map(line_po["line_number"])
        .map(lambda v: "" if pd.isna(v) else str(int(v)))
    )
    frames[f"{PWS}/production_order"] = _frame(
        {
            "record_id": mo["source_record_id"],
            "production_order_number": mo["production_order_number"],
            "item_code": mo["item_id"].map(item_code),
            "location_code": mo["location_id"].map(loc_code),
            "planned_quantity": qty(mo["planned_quantity"]),
            "planned_start_date": iso_date(mo["planned_start_date"]),
            "actual_start_date": iso_date(mo["actual_start_date"]),
            "completion_date": iso_date(mo["completion_date"]),
            "good_quantity": qty(mo["good_quantity"]),
            "scrap_quantity": qty(mo["scrap_quantity"]),
            "status": mo["status"],
            "delay_days": mo["delay_days"].astype(int).astype(str),
            "delay_reason_code": _text(mo["delay_reason_code"]),
            "delayed_by_po_number": mo_delay_po,
            "delayed_by_po_line_number": mo_delay_ln,
        },
        month_of(mo["planned_start_date"]),
    )
    pi = t["mfg.production_issue"]
    frames[f"{PWS}/production_issue"] = _frame(
        {
            "record_id": pi["source_record_id"],
            "production_order_number": pi["production_order_id"].map(mo_no),
            "component_item_code": pi["component_item_id"].map(item_code),
            "issue_date": iso_date(pi["issue_date"]),
            "issued_quantity": qty(pi["issued_quantity"]),
        },
        month_of(pi["issue_date"]),
    )

    tx = t["inv.inventory_transaction"]
    rl_ref = grl.set_index("receipt_line_id")["source_record_id"]
    tr_ref = tr.set_index("transfer_id")["transfer_number"]
    ol_ref = lines.set_index("order_line_id")["source_record_id"]
    pi_ref = pi.set_index("production_issue_id")["source_record_id"]
    mo_ref = mo.set_index("production_order_id")["production_order_number"]
    source = (
        tx["receipt_line_id"]
        .map(rl_ref)
        .fillna(tx["production_issue_id"].map(pi_ref))
        .fillna(tx["production_order_id"].map(mo_ref))
        .fillna(tx["transfer_id"].map(tr_ref))
        .fillna(tx["order_line_id"].map(ol_ref))
    )
    frames[f"{PWS}/inventory_transaction"] = _frame(
        {
            "record_id": tx["source_record_id"],
            "item_code": tx["item_id"].map(item_code),
            "location_code": tx["location_id"].map(loc_code),
            "transaction_date": iso_date(tx["transaction_date"]),
            "transaction_type": tx["transaction_type"],
            "quantity": qty(tx["quantity"]),
            "unit_cost": cost(tx["unit_cost"]),
            "value": money(tx["value"]),
            "average_cost_after": cost(tx["average_cost_after"]),
            "source_record_id": _text(source),
        },
        month_of(tx["transaction_date"]),
    )
    policy = t["inv.item_location_policy"]
    frames[f"{PWS}/item_location_policy"] = _frame(
        {
            "item_code": policy["item_id"].map(item_code),
            "location_code": policy["location_id"].map(loc_code),
            "reorder_point": qty(policy["reorder_point"].round(3)),
            "reorder_quantity": qty(policy["reorder_quantity"]),
        },
        pd.Series([""] * len(policy)),
    )
    frames |= _snapshots(t, history)

    sinv = t["fin.supplier_invoice"]
    sinv_no = sinv.set_index("supplier_invoice_id")["supplier_invoice_number"]
    sinv_sup = sinv.set_index("supplier_invoice_id")["supplier_id"].map(sup_code)
    sinv_dt = sinv.set_index("supplier_invoice_id")["invoice_date"]
    frames[f"{ACCT}/supplier_invoice"] = _frame(
        {
            "record_id": sinv["source_record_id"],
            "supplier_code": sinv["supplier_id"].map(sup_code),
            "supplier_invoice_number": sinv["supplier_invoice_number"],
            "invoice_date": acct_date(sinv["invoice_date"]),
            "due_date": acct_date(sinv["due_date"]),
        },
        month_of(sinv["invoice_date"]),
    )
    sil = t["fin.supplier_invoice_line"]
    frames[f"{ACCT}/supplier_invoice_line"] = _frame(
        {
            "record_id": sil["source_record_id"],
            "supplier_code": sil["supplier_invoice_id"].map(sinv_sup),
            "supplier_invoice_number": sil["supplier_invoice_id"].map(sinv_no),
            "po_number": sil["po_line_id"].map(line_po["po_id"]).map(po_no),
            "po_line_number": sil["po_line_id"].map(line_po["line_number"]).astype(int).astype(str),
            "invoiced_quantity": qty(sil["invoiced_quantity"]),
            "unit_price": acct_money(sil["unit_price"], format_acct),
            "line_amount": acct_money(sil["line_amount"], format_acct),
        },
        month_of(sil["supplier_invoice_id"].map(sinv_dt)),
    )
    spay = t["fin.supplier_payment"]
    frames[f"{ACCT}/supplier_payment"] = _frame(
        {
            "record_id": spay["source_record_id"],
            "supplier_code": spay["supplier_invoice_id"].map(sinv_sup),
            "supplier_invoice_number": spay["supplier_invoice_id"].map(sinv_no),
            "payment_date": acct_date(spay["payment_date"]),
            "amount": acct_money(spay["amount"], format_acct),
        },
        month_of(spay["payment_date"]),
    )
    cinv = t["fin.customer_invoice"]
    cinv_no = cinv.set_index("customer_invoice_id")["invoice_number"]
    sh_ord = sh.set_index("shipment_id")["order_id"].map(order_no)
    frames[f"{ACCT}/customer_invoice"] = _frame(
        {
            "record_id": cinv["source_record_id"],
            "invoice_number": cinv["invoice_number"],
            "order_number": cinv["shipment_id"].map(sh_ord),
            "invoice_date": acct_date(cinv["invoice_date"]),
            "due_date": acct_date(cinv["due_date"]),
            "amount": acct_money(cinv["amount"], format_acct),
        },
        month_of(cinv["invoice_date"]),
    )
    crcpt = t["fin.customer_receipt"]
    frames[f"{ACCT}/customer_receipt"] = _frame(
        {
            "record_id": crcpt["source_record_id"],
            "invoice_number": crcpt["customer_invoice_id"].map(cinv_no),
            "receipt_date": acct_date(crcpt["receipt_date"]),
            "amount": acct_money(crcpt["amount"], format_acct),
        },
        month_of(crcpt["receipt_date"]),
    )
    bud = t["fin.budget"]
    frames[f"{ACCT}/budget"] = _frame(
        {
            "record_id": bud["source_record_id"],
            "department_name": bud["department_id"].map(dept_name),
            "budget_month": acct_date(bud["budget_month"]),
            "budget_type": bud["budget_type"],
            "budget_amount": acct_money(bud["budget_amount"], format_acct),
        },
        month_of(bud["budget_month"]),
    )
    opex = t["fin.operating_expense"]
    frames[f"{ACCT}/operating_expense"] = _frame(
        {
            "record_id": opex["source_record_id"],
            "department_name": opex["department_id"].map(dept_name),
            "expense_date": acct_date(opex["expense_date"]),
            "expense_category": opex["expense_category"],
            "amount": acct_money(opex["amount"], format_acct),
        },
        month_of(opex["expense_date"]),
    )
    return frames


def _snapshots(t: dict, history: dict) -> dict:
    """Monthly full snapshots of items, suppliers and supplier items from the history."""
    item = t["ref.item"]
    cats = t["ref.item_category"].set_index("category_id")
    depts = t["ref.product_department"].set_index("product_department_id")
    item_attr = pd.DataFrame(
        {
            "item_code": item["item_code"],
            "item_name": item["item_name"],
            "category_name": item["category_id"].map(cats["category_name"]),
            "product_department_name": item["category_id"]
            .map(cats["product_department_id"])
            .map(depts["product_department_name"]),
            "item_type": item["item_type"],
            "make_buy_flag": item["make_buy_flag"],
            "unit_of_measure": item["unit_of_measure"],
            "is_active": flag(item["is_active"]),
        }
    )
    h_item = history["ref.item"]
    months = sorted(h_item["month"].unique())
    price = h_item.set_index(["item_code", "month"])["list_price"]
    grid = pd.MultiIndex.from_product([months, item_attr["item_code"]], names=["month", "code"])
    snap = item_attr.set_index("item_code").loc[grid.get_level_values("code")].reset_index()
    snap["list_price"] = money(
        pd.Series(
            price.reindex(
                list(
                    zip(grid.get_level_values("code"), grid.get_level_values("month"), strict=True)
                )
            ).to_numpy()
        )
    )
    month = pd.Series(grid.get_level_values("month")).str.replace("-", "_")
    frames = {}
    oms = snap[snap["item_type"].ne("RAW_MATERIAL")]
    frames[f"{OMS}/item"] = _frame(
        {
            "item_code": oms["item_code"].to_numpy(),
            "item_name": oms["item_name"].to_numpy(),
            "list_price": oms["list_price"].to_numpy(),
        },
        month[oms.index],
    )
    cols = [
        "item_code",
        "item_name",
        "category_name",
        "product_department_name",
        "item_type",
        "make_buy_flag",
        "unit_of_measure",
        "list_price",
        "is_active",
    ]
    frames[f"{PWS}/item"] = _frame({c: snap[c].to_numpy() for c in cols}, month)

    sup = t["proc.supplier"].set_index("supplier_code")
    h_sup = history["proc.supplier"]
    frames[f"{PWS}/supplier"] = _frame(
        {
            "supplier_code": h_sup["supplier_code"].to_numpy(),
            "supplier_name": h_sup["supplier_code"].map(sup["supplier_name"]).to_numpy(),
            "classification": h_sup["supplier_code"].map(sup["classification"]).to_numpy(),
            "country_code": h_sup["supplier_code"].map(sup["country_code"]).to_numpy(),
            "payment_terms_days": h_sup["supplier_code"]
            .map(sup["payment_terms_days"])
            .astype(int)
            .astype(str)
            .to_numpy(),
            "status": h_sup["status"].to_numpy(),
        },
        h_sup["month"].str.replace("-", "_"),
    )
    si = t["proc.supplier_item"]
    code = t["proc.supplier"].set_index("supplier_id")["supplier_code"]
    lead = pd.Series(
        si["lead_time_days"].to_numpy(),
        index=pd.MultiIndex.from_arrays(
            [si["supplier_id"].map(code), si["item_id"].map(item.set_index("item_id")["item_code"])]
        ),
    )
    h_si = history["proc.supplier_item"]
    keys = list(zip(h_si["supplier_code"], h_si["item_code"], strict=True))
    frames[f"{PWS}/supplier_item"] = _frame(
        {
            "supplier_code": h_si["supplier_code"].to_numpy(),
            "item_code": h_si["item_code"].to_numpy(),
            "unit_price": cost(h_si["unit_price"]).to_numpy(),
            "lead_time_days": lead.reindex(keys).astype(int).astype(str).to_numpy(),
            "is_preferred": flag(h_si["is_preferred"]).to_numpy(),
        },
        h_si["month"].str.replace("-", "_"),
    )
    return frames


def reference_frames(t: dict) -> dict[str, pd.DataFrame]:
    """Clean reference files: truth columns with codes in place of surrogate keys."""
    loc_code = t["ref.location"].set_index("location_id")["location_code"]
    dept = t["ref.product_department"].set_index("product_department_id")
    out = {
        "state": t["ref.state"][["state_code", "state_name", "region"]],
        "location": t["ref.location"][
            ["location_code", "location_name", "location_type", "state_code"]
        ],
        "product_department": t["ref.product_department"][["product_department_name"]],
        "item_category": pd.DataFrame(
            {
                "category_name": t["ref.item_category"]["category_name"],
                "product_department_name": t["ref.item_category"]["product_department_id"].map(
                    dept["product_department_name"]
                ),
            }
        ),
        "department": t["ref.department"][["department_name"]],
        "reason_code": t["ref.reason_code"][["reason_code", "description", "reason_category"]],
        "service_area": pd.DataFrame(
            {
                "state_code": t["ref.service_area"]["state_code"],
                "location_code": t["ref.service_area"]["location_id"].map(loc_code),
                "distance_miles": money(t["ref.service_area"]["distance_miles"]),
            }
        ),
        "freight_rate": pd.DataFrame(
            {
                "ship_mode": t["ref.freight_rate"]["ship_mode"],
                "min_distance_miles": money(t["ref.freight_rate"]["min_distance_miles"]),
                "max_distance_miles": money(t["ref.freight_rate"]["max_distance_miles"]),
                "cost_per_unit": money(t["ref.freight_rate"]["cost_per_unit"]),
            }
        ),
    }
    return out
