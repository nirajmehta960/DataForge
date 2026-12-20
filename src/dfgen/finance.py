"""Generate the fin.* tables from the finished sales, procurement and reference tables."""

from datetime import date, datetime, time, timedelta

import pandas as pd

from dfgen.config import Settings
from dfgen.prices import PriceBook
from dfgen.rng import Streams

CATEGORIES = ("SALARIES", "RENT", "UTILITIES", "OTHER")
DOC_TIME = time(9, 0)


def _std(df: pd.DataFrame, record_ids, created, modified=None) -> pd.DataFrame:
    out = df.copy()
    out["source_system"] = "ACCT"
    out["source_record_id"] = list(record_ids)
    out["created_at"] = list(created)
    out["modified_at"] = out["created_at"] if modified is None else list(modified)
    return out


def _customer_ar(settings: Settings, truth: dict, rng) -> tuple[pd.DataFrame, pd.DataFrame]:
    cfg = settings.finance
    end = settings.profile.end_date
    sh = truth["sales.shipment"].sort_values("shipment_id", kind="stable").reset_index(drop=True)
    orders = truth["sales.sales_order"].set_index("order_id")
    cust_seg = truth["sales.customer"].set_index("customer_id")["segment"]
    line_totals = truth["sales.sales_order_line"].groupby("order_id")["net_amount"].sum()

    order_ids = sh["order_id"]
    order_dt = pd.to_datetime(order_ids.map(orders["order_datetime"]))
    ship_dt = pd.to_datetime(sh["ship_datetime"])
    invoice_dates = ship_dt.dt.date.tolist()
    segments = order_ids.map(orders["customer_id"]).map(cust_seg).tolist()
    amounts = order_ids.map(line_totals).round(2).tolist()
    due_dates = [
        d if seg == "CONSUMER" else d + timedelta(days=30)
        for d, seg in zip(invoice_dates, segments, strict=True)
    ]
    inv_numbers = [f"CI-{d.year}-{i:06d}" for i, d in enumerate(invoice_dates, start=1)]
    inv_stamps = [datetime.combine(d, DOC_TIME) for d in invoice_dates]

    invoices = _std(
        pd.DataFrame(
            {
                "customer_invoice_id": range(1, len(sh) + 1),
                "invoice_number": inv_numbers,
                "shipment_id": sh["shipment_id"].astype(int).tolist(),
                "invoice_date": invoice_dates,
                "due_date": due_dates,
                "amount": amounts,
            }
        ),
        inv_numbers,
        inv_stamps,
    )

    late_lo, late_hi = cfg.customer_late_days
    late_u = rng.random(len(sh))
    late_d = rng.integers(late_lo, late_hi + 1, size=len(sh))
    receipt_rows = []
    receipt_ids = []
    receipt_stamps = []
    for k, (seg, o_dt, due, amt) in enumerate(
        zip(segments, order_dt.dt.date.tolist(), due_dates, amounts, strict=True)
    ):
        pay_date = o_dt if seg == "CONSUMER" else due
        if seg != "CONSUMER" and late_u[k] < cfg.customer_late_share:
            pay_date = due + timedelta(days=int(late_d[k]))
        if pay_date > end:
            continue
        rid = len(receipt_rows) + 1
        receipt_rows.append((rid, k + 1, pay_date, amt))
        receipt_ids.append(f"CR-{pay_date.year}-{rid:06d}")
        receipt_stamps.append(datetime.combine(pay_date, DOC_TIME))

    receipts = _std(
        pd.DataFrame(
            receipt_rows,
            columns=["customer_receipt_id", "customer_invoice_id", "receipt_date", "amount"],
        ),
        receipt_ids,
        receipt_stamps,
    )
    return invoices, receipts


def _supplier_ap(
    settings: Settings, truth: dict, rng
) -> tuple[pd.DataFrame, pd.DataFrame, pd.DataFrame]:
    cfg = settings.finance
    end = settings.profile.end_date
    gr = truth["proc.goods_receipt"].sort_values("receipt_id", kind="stable")
    grl = truth["proc.goods_receipt_line"].sort_values("receipt_line_id", kind="stable")
    po = truth["proc.purchase_order"].set_index("po_id")
    pol = truth["proc.purchase_order_line"].set_index("po_line_id")
    terms = truth["proc.supplier"].set_index("supplier_id")["payment_terms_days"].astype(int)

    lines_by_gr: dict[int, list] = {}
    for row in grl.itertuples(index=False):
        lines_by_gr.setdefault(int(row.receipt_id), []).append(row)

    inv_rows, line_rows = [], []
    inv_rec_ids, line_rec_ids = [], []
    inv_stamps, line_stamps = [], []
    delay_lo, delay_hi = cfg.supplier_invoice_delay_days
    qty_lo, qty_hi = cfg.invoice_qty_variance_rate
    price_lo, price_hi = cfg.invoice_price_variance_rate
    sup_seq: dict[int, int] = {}

    for rec in gr.itertuples(index=False):
        rec_lines = lines_by_gr.get(int(rec.receipt_id), [])
        if not rec_lines:
            continue
        supplier_id = int(po.loc[rec.po_id, "supplier_id"])
        rec_date = rec.receipt_date if isinstance(rec.receipt_date, date) else rec.receipt_date
        inv_date = rec_date + timedelta(days=int(rng.integers(delay_lo, delay_hi + 1)))
        if inv_date > end:
            continue
        due_date = inv_date + timedelta(days=int(terms.loc[supplier_id]))
        sup_seq[supplier_id] = sup_seq.get(supplier_id, 0) + 1
        inv_id = len(inv_rows) + 1
        inv_no = f"SI-{supplier_id:02d}-{sup_seq[supplier_id]:05d}"
        stamp = datetime.combine(inv_date, DOC_TIME)
        inv_rows.append((inv_id, supplier_id, inv_no, inv_date, due_date))
        inv_rec_ids.append(f"{supplier_id:02d}-{inv_no}")
        inv_stamps.append(stamp)

        billed_lines = []
        for gr_line in rec_lines:
            po_line_id = int(gr_line.po_line_id)
            po_price = float(pol.loc[po_line_id, "unit_price"])
            qty = float(gr_line.accepted_quantity)
            if qty <= 0:
                continue
            if rng.random() < cfg.invoice_qty_variance_share:
                bump = 1.0 + float(rng.uniform(qty_lo, qty_hi))
                qty = round(max(qty + 1.0, qty * bump), 3)
            price = po_price
            if rng.random() < cfg.invoice_price_variance_share:
                price = round(po_price * (1.0 + float(rng.uniform(price_lo, price_hi))), 4)
            amt = round(qty * price, 2)
            lid = len(line_rows) + 1
            line_rows.append((lid, inv_id, po_line_id, qty, price, amt))
            line_rec_ids.append(f"{supplier_id:02d}-{inv_no}-{len(billed_lines) + 1:02d}")
            line_stamps.append(stamp)
            billed_lines.append((po_line_id, qty, price, amt))

        if not billed_lines:
            inv_rows.pop()
            inv_rec_ids.pop()
            inv_stamps.pop()
            continue

        if rng.random() < cfg.duplicate_supplier_invoice_share:
            dup_id = len(inv_rows) + 1
            dup_no = f"{inv_no}-DUP"
            inv_rows.append((dup_id, supplier_id, dup_no, inv_date, due_date))
            inv_rec_ids.append(f"{supplier_id:02d}-{dup_no}")
            inv_stamps.append(stamp)
            for n, (po_line_id, qty, price, amt) in enumerate(billed_lines, start=1):
                lid = len(line_rows) + 1
                line_rows.append((lid, dup_id, po_line_id, qty, price, amt))
                line_rec_ids.append(f"{supplier_id:02d}-{dup_no}-{n:02d}")
                line_stamps.append(stamp)

    sup_inv = _std(
        pd.DataFrame(
            inv_rows,
            columns=[
                "supplier_invoice_id",
                "supplier_id",
                "supplier_invoice_number",
                "invoice_date",
                "due_date",
            ],
        ),
        inv_rec_ids,
        inv_stamps,
    )
    sup_inv_line = _std(
        pd.DataFrame(
            line_rows,
            columns=[
                "supplier_invoice_line_id",
                "supplier_invoice_id",
                "po_line_id",
                "invoiced_quantity",
                "unit_price",
                "line_amount",
            ],
        ),
        line_rec_ids,
        line_stamps,
    )

    totals = sup_inv_line.groupby("supplier_invoice_id")["line_amount"].sum()
    pay_rows, pay_rec_ids, pay_stamps = [], [], []
    late_lo, late_hi = cfg.supplier_late_days
    for inv in sup_inv.itertuples(index=False):
        pay_date = inv.due_date
        if rng.random() < cfg.supplier_late_share:
            pay_date = inv.due_date + timedelta(days=int(rng.integers(late_lo, late_hi + 1)))
        if pay_date > end:
            continue
        pid = len(pay_rows) + 1
        amt = round(float(totals.loc[inv.supplier_invoice_id]), 2)
        pay_rows.append((pid, int(inv.supplier_invoice_id), pay_date, amt))
        pay_rec_ids.append(f"SP-{pay_date.year}-{pid:06d}")
        pay_stamps.append(datetime.combine(pay_date, DOC_TIME))

    sup_pay = _std(
        pd.DataFrame(
            pay_rows,
            columns=["supplier_payment_id", "supplier_invoice_id", "payment_date", "amount"],
        ),
        pay_rec_ids,
        pay_stamps,
    )
    return sup_inv, sup_inv_line, sup_pay


def _opex_and_budgets(
    settings: Settings, truth: dict, prices: PriceBook, rng
) -> tuple[pd.DataFrame, pd.DataFrame]:
    cfg = settings.finance
    months = pd.period_range(settings.profile.start_date, settings.profile.end_date, freq="M")
    depts = truth["ref.department"]
    dept_id = dict(zip(depts["department_name"], depts["department_id"].astype(int), strict=True))
    growth = settings.demand.annual_growth
    cpi_base = float(prices.cpi_factor[months[0]])
    wage_base = float(prices.wage_factor[months[0]])

    exp_rows, exp_ids, exp_stamps = [], [], []
    for k, month in enumerate(months):
        month_end = month.end_time.date()
        stamp = datetime.combine(month_end, DOC_TIME)
        headcount_factor = (1.0 + growth) ** (k / 12.0)
        wage_ratio = float(prices.wage_factor[month]) / wage_base
        cpi_ratio = float(prices.cpi_factor[month]) / cpi_base
        for dept_name, cats in cfg.dept_monthly_opex_2010.items():
            did = dept_id[dept_name]
            for cat in CATEGORIES:
                base = cats[cat]
                if cat == "SALARIES":
                    val = base * headcount_factor * wage_ratio
                elif cat == "OTHER":
                    val = base * headcount_factor * cpi_ratio
                else:
                    val = base * cpi_ratio
                val *= float(rng.uniform(1.0 - cfg.expense_noise, 1.0 + cfg.expense_noise))
                eid = len(exp_rows) + 1
                exp_rows.append((eid, did, month_end, cat, round(val, 2)))
                exp_ids.append(f"EX-{month.strftime('%Y%m')}-{did}-{cat}")
                exp_stamps.append(stamp)

    opex = _std(
        pd.DataFrame(
            exp_rows,
            columns=["expense_id", "department_id", "expense_date", "expense_category", "amount"],
        ),
        exp_ids,
        exp_stamps,
    )

    opex_m = opex.copy()
    opex_m["month"] = pd.to_datetime(opex_m["expense_date"]).dt.to_period("M")
    actual_op = opex_m.groupby(["department_id", "month"])["amount"].sum()

    inv = truth["fin.supplier_invoice"].copy()
    inv["month"] = pd.to_datetime(inv["invoice_date"]).dt.to_period("M")
    inv_totals = (
        truth["fin.supplier_invoice_line"].groupby("supplier_invoice_id")["line_amount"].sum()
    )
    inv["amount"] = inv["supplier_invoice_id"].map(inv_totals).fillna(0.0)
    actual_pur = inv.groupby("month")["amount"].sum()

    lo, hi = cfg.budget_growth_rate
    proc_id = dept_id["Procurement"]
    bud_rows, bud_ids, bud_stamps = [], [], []
    for month in months:
        month_start = month.start_time.date()
        stamp = datetime.combine(month_start, DOC_TIME)
        prev = month - 12
        for did in sorted(dept_id.values()):
            base = float(actual_op.get((did, prev if prev in months else month), 0.0))
            mult = 1.0 + float(rng.uniform(lo, hi)) if prev in months else rng.uniform(0.97, 1.05)
            bid = len(bud_rows) + 1
            bud_rows.append((bid, did, month_start, "OPERATING", round(base * float(mult), 2)))
            bud_ids.append(f"BG-{month.strftime('%Y%m')}-{did}-OPERATING")
            bud_stamps.append(stamp)
        base_p = float(actual_pur.get(prev if prev in months else month, 0.0))
        mult_p = 1.0 + float(rng.uniform(lo, hi)) if prev in months else rng.uniform(0.97, 1.05)
        bid = len(bud_rows) + 1
        bud_rows.append((bid, proc_id, month_start, "PURCHASING", round(base_p * float(mult_p), 2)))
        bud_ids.append(f"BG-{month.strftime('%Y%m')}-{proc_id}-PURCHASING")
        bud_stamps.append(stamp)

    budget = _std(
        pd.DataFrame(
            bud_rows,
            columns=["budget_id", "department_id", "budget_month", "budget_type", "budget_amount"],
        ),
        bud_ids,
        bud_stamps,
    )
    return opex, budget


def generate_finance(
    settings: Settings, truth: dict[str, pd.DataFrame], prices: PriceBook, streams: Streams
) -> dict[str, pd.DataFrame]:
    """Return all seven fin.* tables built from the finished sales, procurement and ref tables."""
    rng = streams.get("finance")
    cust_inv, cust_rcpt = _customer_ar(settings, truth, rng)
    sup_inv, sup_inv_line, sup_pay = _supplier_ap(settings, truth, rng)
    full_truth = truth | {
        "fin.supplier_invoice": sup_inv,
        "fin.supplier_invoice_line": sup_inv_line,
    }
    opex, budget = _opex_and_budgets(settings, full_truth, prices, rng)
    return {
        "fin.customer_invoice": cust_inv,
        "fin.customer_receipt": cust_rcpt,
        "fin.supplier_invoice": sup_inv,
        "fin.supplier_invoice_line": sup_inv_line,
        "fin.supplier_payment": sup_pay,
        "fin.operating_expense": opex,
        "fin.budget": budget,
    }
