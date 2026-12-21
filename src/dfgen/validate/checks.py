"""The slice A checks of a written run; each reads the truth tables from the context."""

import functools

import numpy as np
import pandas as pd

from dfgen.schema import FOREIGN_KEYS
from dfgen.validate.framework import Check, Outcome

SOURCE_OF_TYPE = {
    "OPENING_BALANCE": None,
    "PURCHASE_RECEIPT": "receipt_line_id",
    "SALES_SHIPMENT": "order_line_id",
    "TRANSFER_OUT": "transfer_id",
    "TRANSFER_IN": "transfer_id",
    "PRODUCTION_ISSUE": "production_issue_id",
    "PRODUCTION_RECEIPT": "production_order_id",
}
SOURCE_COLUMNS = [
    "receipt_line_id",
    "production_issue_id",
    "production_order_id",
    "transfer_id",
    "order_line_id",
]


def guarded(fn):
    """A check that raises reports a failure with the error instead of stopping the run."""

    @functools.wraps(fn)
    def run(ctx) -> Outcome:
        try:
            outcome = fn(ctx)
            return Outcome(bool(outcome.passed), outcome.detail, bool(outcome.skipped))
        except Exception as error:  # noqa: BLE001
            return Outcome(False, f"error: {type(error).__name__}: {error}")

    return run


def num(series: pd.Series) -> pd.Series:
    return pd.to_numeric(series.replace("", np.nan))


def day(series: pd.Series) -> pd.Series:
    return pd.to_datetime(series.replace("", np.nan)).dt.normalize()


@guarded
def foreign_keys(ctx) -> Outcome:
    t = ctx["truth"]
    bad = []
    for fk in FOREIGN_KEYS:
        child = t[fk.table][fk.column]
        child = child[child.ne("")]
        missing = ~child.isin(set(t[fk.ref_table][fk.ref_column]))
        if missing.any():
            bad.append(f"{fk.table}.{fk.column}: {int(missing.sum())}")
    return Outcome(not bad, "; ".join(bad) or "every key resolves")


@guarded
def process_dates(ctx) -> Outcome:
    t = ctx["truth"]
    po = t["proc.purchase_order"].set_index("po_id")["po_date"]
    gr = t["proc.goods_receipt"]
    early_gr = int((day(gr["receipt_date"]) < day(gr["po_id"].map(po))).sum())
    orders = t["sales.sales_order"].set_index("order_id")["order_datetime"]
    sh = t["sales.shipment"]
    early_sh = int((day(sh["ship_datetime"]) < day(sh["order_id"].map(orders))).sum())
    tr = t["inv.stock_transfer"]
    done = tr[tr["receipt_date"].ne("")]
    early_tr = int((day(done["receipt_date"]) < day(done["ship_date"])).sum())
    bad = early_gr + early_sh + early_tr
    detail = f"receipts {early_gr}, shipments {early_sh}, transfers {early_tr} out of order"
    return Outcome(bad == 0, detail)


def _movements(ctx) -> pd.DataFrame:
    tx = ctx["truth"]["inv.inventory_transaction"].copy()
    for c in ["transaction_id", "quantity", "value", "average_cost_after"]:
        tx[c] = num(tx[c])
    return tx.sort_values("transaction_id", kind="stable")


@guarded
def no_negative_stock(ctx) -> Outcome:
    tx = _movements(ctx)
    running = tx.groupby(["item_id", "location_id"])["quantity"].cumsum()
    low = float(running.min()) if len(running) else 0.0
    return Outcome(low >= -0.000001, f"lowest running quantity {low:.3f}")


@guarded
def stock_roll_forward(ctx) -> Outcome:
    tx = _movements(ctx)
    if tx.empty:
        return Outcome(True, "no movements", skipped=True)
    keys = ["item_id", "location_id"]
    g = tx.groupby(keys)
    tx["qty_run"] = g["quantity"].cumsum()
    tx["val_run"] = g["value"].cumsum()
    tx["month"] = tx["transaction_date"].str[:7]
    ends = tx.groupby([*keys, "month"]).tail(1)
    gap = (ends["average_cost_after"] * ends["qty_run"] - ends["val_run"]).abs()
    tolerance = 0.01 * ends["qty_run"].abs() + 0.005
    bad = int((gap > tolerance).sum())
    return Outcome(bad == 0, f"{bad} item-site-months where value and quantity disagree")


@guarded
def one_source_per_movement(ctx) -> Outcome:
    tx = ctx["truth"]["inv.inventory_transaction"]
    filled = tx[SOURCE_COLUMNS].ne("")
    bad = 0
    for kind, rows in tx.groupby("transaction_type"):
        if kind not in SOURCE_OF_TYPE:
            bad += len(rows)
            continue
        column = SOURCE_OF_TYPE[kind]
        got = filled.loc[rows.index]
        expected = pd.DataFrame(False, index=rows.index, columns=SOURCE_COLUMNS)
        if column is not None:
            expected[column] = True
        bad += int((got != expected).any(axis=1).sum())
    return Outcome(bad == 0, f"{bad} movements with the wrong source columns")


@guarded
def blocked_orders_never_ship(ctx) -> Outcome:
    t = ctx["truth"]
    orders = t["sales.sales_order"]
    blocked = orders.loc[orders["order_status"].isin(["CANCELED", "SUSPECTED_FRAUD"]), "order_id"]
    shipped = int(t["sales.shipment"]["order_id"].isin(set(blocked)).sum())
    return Outcome(shipped == 0, f"{shipped} canceled or fraud orders shipped")


def _lines(ctx) -> pd.DataFrame:
    t = ctx["truth"]
    lines = t["sales.sales_order_line"].copy()
    orders = t["sales.sales_order"].set_index("order_id")
    lines["order_datetime"] = pd.to_datetime(lines["order_id"].map(orders["order_datetime"]))
    lines["net_amount"] = num(lines["net_amount"])
    return lines


@guarded
def balance(ctx) -> Outcome:
    settings = ctx["settings"]
    if settings.profile_name == "small":
        return Outcome(True, "skipped in the small profile", skipped=True)
    lines = _lines(ctx)
    months = pd.period_range(settings.profile.start_date, settings.profile.end_date, freq="M")
    lines["month"] = lines["order_datetime"].dt.to_period("M")
    empty = sorted(set(months) - set(lines["month"]))
    counts = lines.groupby(["item_id", "month"]).size().unstack(fill_value=0)
    thin = int((counts < 10).to_numpy().sum())
    share = lines.groupby("item_id")["net_amount"].sum() / lines["net_amount"].sum()
    top = float(share.max())
    ok = not empty and thin == 0 and top <= 0.05
    return Outcome(
        ok,
        f"months without orders {len(empty)}, product-months under 10 lines "
        f"{thin}, largest product revenue share {top:.3f}",
    )


@guarded
def state_share(ctx) -> Outcome:
    orders = ctx["truth"]["sales.sales_order"]
    if orders.empty:
        return Outcome(True, "no orders", skipped=True)
    customers = ctx["truth"]["sales.customer"].set_index("customer_id")["state_code"]
    got = orders["customer_id"].map(customers).value_counts(normalize=True)
    state = ctx["content"].state.set_index("state_code")["population_2020"]
    want = state / state.sum()
    gap = (got.reindex(want.index).fillna(0) - want).abs()
    return Outcome(bool((gap <= 0.01).all()), f"largest gap {gap.max():.4f} ({gap.idxmax()})")


@guarded
def late_share(ctx) -> Outcome:
    sh = ctx["truth"]["sales.shipment"]
    years = pd.to_datetime(sh["ship_datetime"]).dt.year
    window = sh[years.between(2010, 2019)]
    if window.empty:
        return Outcome(True, "no shipments in 2010 to 2019", skipped=True)
    late = float(window["delivery_status"].eq("LATE").mean())
    return Outcome(0.05 <= late <= 0.12, f"late share {late:.3f}")


@guarded
def price_ranges_2019(ctx) -> Outcome:
    history = ctx["history"].get("ref.item")
    if history is None or not history["month"].str.startswith("2019").any():
        return Outcome(True, "the run does not cover 2019", skipped=True)
    h = history[history["month"].str.startswith("2019")]
    avg = num(h["list_price"]).groupby(h["item_code"]).mean()
    cat = ctx["content"].catalogue.set_index("item_code")
    pounds = cat["weight_kg"] * 2.20462
    per_unit = avg / pounds.where(cat["price_unit"].eq("LB"), 1.0).reindex(avg.index)
    low, high = cat["price_min_2019"].reindex(avg.index), cat["price_max_2019"].reindex(avg.index)
    outside = per_unit[(per_unit < low - 1e-9) | (per_unit > high + 1e-9)]
    return Outcome(
        outside.empty, f"{len(outside)} products outside the range: {', '.join(outside.index[:5])}"
    )


@guarded
def rejection_share(ctx) -> Outcome:
    r = ctx["truth"]["proc.goods_receipt_line"]
    received = num(r["received_quantity"]).sum()
    if not received:
        return Outcome(True, "no receipts", skipped=True)
    share = float(num(r["rejected_quantity"]).sum() / received)
    return Outcome(0.01 <= share <= 0.03, f"rejected share {share:.4f}")


@guarded
def split_share(ctx) -> Outcome:
    r = ctx["truth"]["proc.goods_receipt_line"]
    if r.empty:
        return Outcome(True, "no receipts", skipped=True)
    share = float((r.groupby("po_line_id").size() >= 2).mean())
    return Outcome(0.10 <= share <= 0.20, f"lines with two or more receipts {share:.3f}")


@guarded
def manufacturing_integrity(ctx) -> Outcome:
    mo = ctx["truth"]["mfg.production_order"]
    if mo.empty:
        return Outcome(True, "no production orders", skipped=True)
    done = mo[mo["status"].eq("COMPLETED")]
    if done.empty:
        return Outcome(True, "no completed production orders", skipped=True)
    planned = num(done["planned_quantity"])
    good = num(done["good_quantity"])
    scrap = num(done["scrap_quantity"])
    qty_bad = int(((good + scrap - planned).abs() > 1e-6).sum())
    early_start = int((day(done["actual_start_date"]) < day(done["planned_start_date"])).sum())
    early_done = int((day(done["completion_date"]) < day(done["actual_start_date"])).sum())
    bad_po_fk = int(
        (mo["delayed_by_po_line_id"].ne("") & mo["delay_reason_code"].ne("MATERIAL_SHORTAGE")).sum()
    )
    bad_delay = int(
        (
            (num(done["delay_days"]).eq(0) & done["delay_reason_code"].ne(""))
            | (num(done["delay_days"]).gt(0) & done["delay_reason_code"].eq(""))
        ).sum()
    )
    bad = qty_bad + early_start + early_done + bad_po_fk + bad_delay
    return Outcome(
        bad == 0,
        f"qty mismatches {qty_bad}, early starts {early_start}, "
        f"early completions {early_done}, bad delay links {bad_po_fk}, "
        f"delay/reason mismatches {bad_delay}",
    )


@guarded
def customer_invoice_reconciliation(ctx) -> Outcome:
    t = ctx["truth"]
    sh = t["sales.shipment"]
    inv = t["fin.customer_invoice"]
    if sh.empty:
        return Outcome(True, "no shipments", skipped=True)
    lines = t["sales.sales_order_line"].copy()
    lines["net_amount"] = num(lines["net_amount"])
    order_tot = lines.groupby("order_id")["net_amount"].sum()
    sh_ord = sh.set_index("shipment_id")["order_id"]
    expected = inv["shipment_id"].map(sh_ord).map(order_tot).round(2)
    diff = (num(inv["amount"]) - expected).abs()
    bad = int((diff > 0.01).sum()) + abs(len(inv) - len(sh))
    return Outcome(bad == 0, f"invoices {len(inv)} vs shipments {len(sh)}, bad amounts {bad}")


@guarded
def supplier_payment_reconciliation(ctx) -> Outcome:
    t = ctx["truth"]
    inv = t["fin.supplier_invoice"]
    sil = t["fin.supplier_invoice_line"].copy()
    pay = t["fin.supplier_payment"]
    if inv.empty:
        return Outcome(True, "no supplier invoices", skipped=True)
    sil["line_amount"] = num(sil["line_amount"])
    tot = sil.groupby("supplier_invoice_id")["line_amount"].sum().round(2)
    expected = pay["supplier_invoice_id"].map(tot)
    bad = int(((num(pay["amount"]) - expected).abs() > 0.01).sum())
    return Outcome(bad == 0, f"{bad} supplier payments disagree with invoice lines")


@guarded
def gross_margin_range(ctx) -> Outcome:
    settings = ctx["settings"]
    if settings.profile_name == "small":
        return Outcome(True, "skipped in the small profile", skipped=True)
    t = ctx["truth"]
    sh = t["sales.shipment"].set_index("order_id")["ship_datetime"]
    lines = t["sales.sales_order_line"].copy()
    lines = lines[lines["order_id"].isin(sh.index)]
    tx = t["inv.inventory_transaction"]
    sales_tx = tx[tx["transaction_type"].eq("SALES_SHIPMENT")].copy()
    sales_tx["cogs"] = -num(sales_tx["value"])
    lines["cogs"] = lines["order_line_id"].map(sales_tx.set_index("order_line_id")["cogs"])
    lines["rev"] = num(lines["net_amount"])
    item_cat = t["ref.item"].set_index("item_id")["category_id"]
    cat_dept = t["ref.item_category"].set_index("category_id")["product_department_id"]
    dept_name = t["ref.product_department"].set_index("product_department_id")[
        "product_department_name"
    ]
    lines["dept"] = lines["item_id"].map(item_cat).map(cat_dept).map(dept_name)
    lines["year"] = pd.to_datetime(lines["order_id"].map(sh)).dt.year
    grp = lines.groupby(["dept", "year"])[["rev", "cogs"]].sum()
    gm = (grp["rev"] - grp["cogs"]) / grp["rev"]
    outside = gm[(gm < 0.30) | (gm > 0.55)]
    return Outcome(
        outside.empty,
        f"margin range {gm.min():.3f} to {gm.max():.3f}; {len(outside)} dept-years outside 30-55%",
    )


CHECKS = [
    Check("foreign_keys", "CRITICAL", foreign_keys),
    Check("process_dates", "CRITICAL", process_dates),
    Check("no_negative_stock", "CRITICAL", no_negative_stock),
    Check("stock_roll_forward", "CRITICAL", stock_roll_forward),
    Check("one_source_per_movement", "CRITICAL", one_source_per_movement),
    Check("blocked_orders_never_ship", "CRITICAL", blocked_orders_never_ship),
    Check("manufacturing_integrity", "CRITICAL", manufacturing_integrity),
    Check("customer_invoice_reconciliation", "CRITICAL", customer_invoice_reconciliation),
    Check("balance", "WARNING", balance),
    Check("state_share", "WARNING", state_share),
    Check("late_share", "WARNING", late_share),
    Check("price_ranges_2019", "WARNING", price_ranges_2019),
    Check("rejection_share", "WARNING", rejection_share),
    Check("split_share", "WARNING", split_share),
    Check("supplier_payment_reconciliation", "WARNING", supplier_payment_reconciliation),
    Check("gross_margin_range", "WARNING", gross_margin_range),
]
