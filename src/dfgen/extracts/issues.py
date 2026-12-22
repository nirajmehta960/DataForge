"""Plant the slice A data-quality issues in the extract frames and log every change."""

import numpy as np
import pandas as pd

OMS, PWS, ACCT = "order_management", "purchasing_warehouse", "accounting"
KG_TO_LB = 2.20462
STATE_ABBREVIATIONS = {
    "AL": "Ala.",
    "AZ": "Ariz.",
    "AR": "Ark.",
    "CA": "Calif.",
    "CO": "Colo.",
    "CT": "Conn.",
    "DE": "Del.",
    "DC": "D.C.",
    "FL": "Fla.",
    "GA": "Ga.",
    "IL": "Ill.",
    "IN": "Ind.",
    "KS": "Kan.",
    "KY": "Ky.",
    "LA": "La.",
    "MD": "Md.",
    "MA": "Mass.",
    "MI": "Mich.",
    "MN": "Minn.",
    "MS": "Miss.",
    "MO": "Mo.",
    "MT": "Mont.",
    "NE": "Neb.",
    "NV": "Nev.",
    "NH": "N.H.",
    "NJ": "N.J.",
    "NM": "N.M.",
    "NY": "N.Y.",
    "NC": "N.C.",
    "ND": "N.D.",
    "OK": "Okla.",
    "OR": "Ore.",
    "PA": "Pa.",
    "RI": "R.I.",
    "SC": "S.C.",
    "SD": "S.D.",
    "TN": "Tenn.",
    "TX": "Tex.",
    "VT": "Vt.",
    "VA": "Va.",
    "WA": "Wash.",
    "WV": "W.Va.",
    "WI": "Wis.",
    "WY": "Wyo.",
}
SHIP_MODE_SYNONYMS = {
    "STANDARD_CLASS": ["Std Class", "STANDARD", "Standard Class"],
    "SECOND_CLASS": ["2nd Class", "SECOND", "Second Class"],
    "FIRST_CLASS": ["1st Class", "FIRST", "First Class"],
    "SAME_DAY": ["Same Day", "SAMEDAY", "same day"],
}
ITEM_ABBREVIATIONS = {
    "Dumbbell": "DB",
    "Adjustable": "Adj.",
    "Kettlebell": "KB",
    "Olympic": "Oly",
    "Basketball": "BBall",
    "Football": "FBall",
    "Baseball": "BSB",
    "Training": "Trng",
    "Commercial": "Comm.",
    "Composite": "Comp.",
    "Exercise": "Ex.",
    "Performance": "Perf.",
}
TEXT_COLUMNS = {
    f"{OMS}/customer": ["customer_code", "segment", "city"],
    f"{OMS}/sales_order": ["order_number", "customer_code", "order_status", "payment_type"],
    f"{OMS}/sales_order_line": ["order_number", "item_code"],
    f"{OMS}/shipment": ["order_number", "ship_from", "ship_mode", "delivery_status"],
    f"{PWS}/purchase_order": ["po_number", "supplier_code", "location_code", "status"],
    f"{PWS}/purchase_order_line": ["po_number", "item_code"],
    f"{PWS}/goods_receipt": ["receipt_number", "po_number", "location_code"],
    f"{PWS}/goods_receipt_line": ["receipt_number", "po_number", "rejection_reason_code"],
    f"{PWS}/stock_transfer": [
        "transfer_number",
        "item_code",
        "from_location_code",
        "to_location_code",
    ],
    f"{PWS}/inventory_transaction": ["item_code", "location_code", "transaction_type"],
}
OMS_DATES = {
    f"{OMS}/customer": ["created"],
    f"{OMS}/sales_order": ["order_datetime"],
    f"{OMS}/shipment": ["ship_datetime"],
}


def _log(log, code, key, record_id, column, before, after) -> None:
    log.append(
        {
            "issue_code": code,
            "file_stem": key.split("/")[1],
            "record_id": record_id,
            "column": column,
            "original_value": before,
            "dirty_value": after,
        }
    )


def _touched(log, key, column) -> set:
    """Record ids whose cell in this file and column an earlier issue already changed."""
    stem = key.split("/")[1]
    return {e["record_id"] for e in log if e["file_stem"] == stem and e["column"] == column}


def _set(frames, key, mask, column, values, code, log, record=None) -> None:
    df = frames[key]
    done = _touched(log, key, column)
    keep = ~df.loc[mask, record or "record_id"].isin(done).to_numpy()
    if not np.isscalar(values):
        values = np.asarray(values, dtype=object)[keep]
    mask = np.asarray(mask).copy()
    mask[np.flatnonzero(mask)[~keep]] = False
    idx = df.index[mask]
    ids = df.loc[idx, record or "record_id"].tolist()
    before = df.loc[idx, column].tolist()
    df.loc[idx, column] = values
    for rid, b, a in zip(ids, before, df.loc[idx, column].tolist(), strict=True):
        _log(log, code, key, rid, column, b, a)


def _pick(rng, n, rate) -> np.ndarray:
    return rng.random(n) < rate


def plant_dq01(frames, rate, rng, log) -> None:
    """Exact duplicate rows next to the original; planted last so each copy matches."""
    for key in [
        f"{OMS}/sales_order_line",
        f"{PWS}/inventory_transaction",
        f"{ACCT}/supplier_invoice_line",
    ]:
        df = frames[key]
        mask = _pick(rng, len(df), rate)
        for rid in df.loc[mask, "record_id"]:
            _log(log, "DQ01", key, rid, "", "", "duplicate row")
        frames[key] = df.loc[np.repeat(df.index, 1 + mask.astype(int))].reset_index(drop=True)


def plant_dq02(frames, rate, rng, log) -> None:
    for key, column in [
        (f"{OMS}/customer", "city"),
        (f"{PWS}/purchase_order", "expected_delivery_date"),
        (f"{OMS}/shipment", "ship_mode"),
    ]:
        mask = _pick(rng, len(frames[key]), rate)
        _set(frames, key, mask, column, "", "DQ02", log)


def plant_dq03(frames, rate, rng, log) -> None:
    for key, columns in OMS_DATES.items():
        for column in columns:
            df = frames[key]
            mask = _pick(rng, len(df), rate) & df[column].str.len().eq(16)
            us = df.loc[mask, column]
            iso = us.str[6:10] + "-" + us.str[0:2] + "-" + us.str[3:5] + us.str[10:]
            _set(frames, key, mask, column, iso.to_numpy(), "DQ03", log)


def plant_dq04(frames, rate, rng, log, state_names: dict[str, str]) -> None:
    key = f"{OMS}/customer"
    df = frames[key]
    mask = _pick(rng, len(df), rate)
    style = rng.integers(0, 4, size=int(mask.sum()))
    values = []
    for code, s in zip(df.loc[mask, "state"], style, strict=True):
        name = state_names[code]
        values.append(
            [name.lower(), name.title(), STATE_ABBREVIATIONS.get(code, name), name.upper()][int(s)]
        )
    _set(frames, key, mask, "state", values, "DQ04", log)


def plant_dq05(frames, rate, rng, log) -> None:
    for key, columns in TEXT_COLUMNS.items():
        df = frames[key]
        mask = _pick(rng, len(df), rate)
        rows = df.index[mask]
        col_pick = rng.integers(0, len(columns), size=len(rows))
        how = rng.integers(0, 4, size=len(rows))
        done = {c: _touched(log, key, c) for c in columns}
        for row, c, h in zip(rows, col_pick, how, strict=True):
            column = columns[int(c)]
            before = df.at[row, column]
            if not before or df.at[row, "record_id"] in done[column]:
                continue
            after = ["  " + before, before + "  ", before.lower(), before.title()][int(h)]
            if after == before:
                after = before + "  "
            df.at[row, column] = after
            _log(log, "DQ05", key, df.at[row, "record_id"], column, before, after)


def plant_dq06(frames, rate, rng, log) -> None:
    key = f"{OMS}/customer"
    df = frames[key]
    mask = df["zip"].str.startswith("0") & _pick(rng, len(df), rate)
    _set(frames, key, mask, "zip", df.loc[mask, "zip"].str.lstrip("0").to_numpy(), "DQ06", log)


def _parse_money(text: str) -> float:
    return float(str(text).replace("$", "").replace(",", ""))


def _fmt_like(sample: str, value: float) -> str:
    return f"${value:,.2f}" if str(sample).startswith("$") else f"{value:.2f}"


ACCT_AMOUNTS = {
    f"{ACCT}/supplier_invoice_line": ["unit_price", "line_amount"],
    f"{ACCT}/supplier_payment": ["amount"],
    f"{ACCT}/customer_invoice": ["amount"],
    f"{ACCT}/customer_receipt": ["amount"],
    f"{ACCT}/budget": ["budget_amount"],
    f"{ACCT}/operating_expense": ["amount"],
}
WHOLE_COLUMN = "*"


def plant_dq07(frames, rate, rng, log) -> None:
    """Accounting amounts written as currency text, $1,234.56.

    At rate 1.0 the whole column is formatted (the accounting system's export convention), and
    the log carries one entry per file and column with record_id '*' and a sample value, so the
    log stays small and later issues can still plant in those cells. Below 1.0 the chosen rows are
    formatted and logged cell by cell; no random numbers are drawn at 1.0, so the other issues
    land on the same rows either way.
    """
    for key, columns in ACCT_AMOUNTS.items():
        df = frames[key]
        whole = rate >= 1.0
        mask = np.ones(len(df), dtype=bool) if whole else _pick(rng, len(df), rate)
        for column in columns:
            target = mask & df[column].ne("").to_numpy()
            values = [f"${_parse_money(v):,.2f}" for v in df.loc[target, column]]
            if whole:
                if not target.any():
                    continue
                first = df.index[target][0]
                before = df.at[first, column]
                df.loc[target, column] = values
                _log(log, "DQ07", key, WHOLE_COLUMN, column, before, df.at[first, column])
            else:
                _set(frames, key, target, column, values, "DQ07", log)


def plant_dq08(frames, rate, rng, log) -> None:
    for key in [f"{OMS}/sales_order_line", f"{ACCT}/supplier_invoice_line"]:
        df = frames[key]
        mask = _pick(rng, len(df), rate)
        factor = np.where(rng.random(int(mask.sum())) < 0.5, 10, 100)
        values = [
            _fmt_like(p, _parse_money(p) * f)
            for p, f in zip(df.loc[mask, "unit_price"], factor, strict=True)
        ]
        _set(frames, key, mask, "unit_price", values, "DQ08", log)


def plant_dq09(frames, rate, rng, log) -> None:
    for key, column in [
        (f"{OMS}/sales_order_line", "quantity"),
        (f"{PWS}/goods_receipt_line", "received_quantity"),
    ]:
        df = frames[key]
        mask = _pick(rng, len(df), rate) & ~df[column].str.startswith("-")
        _set(frames, key, mask, column, ("-" + df.loc[mask, column]).to_numpy(), "DQ09", log)


def plant_dq10(frames, rate, rng, log) -> None:
    key = f"{OMS}/sales_order"
    mask = _pick(rng, len(frames[key]), rate)
    values = [f"C8{int(n):06d}" for n in rng.integers(0, 10**6, size=int(mask.sum()))]
    _set(frames, key, mask, "customer_code", values, "DQ10", log)
    key = f"{ACCT}/supplier_invoice_line"
    mask = _pick(rng, len(frames[key]), rate)
    values = [f"PO-2099-{int(n):06d}" for n in rng.integers(0, 10**6, size=int(mask.sum()))]
    _set(frames, key, mask, "po_number", values, "DQ10", log)


def plant_dq11(frames, rate, rng, log) -> None:
    """Stored totals disagree with their underlying line calculation."""
    for key, col in [
        (f"{ACCT}/customer_invoice", "amount"),
        (f"{ACCT}/supplier_invoice_line", "line_amount"),
    ]:
        df = frames[key]
        mask = _pick(rng, len(df), rate)
        deltas = rng.uniform(5.0, 50.0, size=int(mask.sum()))
        signs = np.where(rng.random(int(mask.sum())) < 0.5, -1.0, 1.0)
        values = [
            _fmt_like(v, max(0.01, _parse_money(v) + s * d))
            for v, s, d in zip(df.loc[mask, col], signs, deltas, strict=True)
        ]
        _set(frames, key, mask, col, values, "DQ11", log)


def plant_dq15(frames, rate, rng, log) -> None:
    """Raw-material receipt lines written in pounds instead of kilograms."""
    key = f"{PWS}/goods_receipt_line"
    df = frames[key]
    eligible = df["_uom"].eq("KG").to_numpy()
    mask = eligible & _pick(rng, len(df), rate)
    if not mask.any():
        return
    for col in ["received_quantity", "accepted_quantity", "rejected_quantity"]:
        vals = [
            f"{float(v) * KG_TO_LB:.3f}".rstrip("0").rstrip(".") if v else ""
            for v in df.loc[mask, col]
        ]
        _set(frames, key, mask, col, vals, "DQ15", log)


def plant_dq12(frames, rate, rng, log) -> None:
    key = f"{OMS}/shipment"
    df = frames[key]
    mask = _pick(rng, len(df), rate) & df["ship_mode"].isin(SHIP_MODE_SYNONYMS)
    pick = rng.integers(0, 3, size=int(mask.sum()))
    values = [
        SHIP_MODE_SYNONYMS[m][int(p)] for m, p in zip(df.loc[mask, "ship_mode"], pick, strict=True)
    ]
    _set(frames, key, mask, "ship_mode", values, "DQ12", log)
    key = f"{OMS}/sales_order"
    df = frames[key]
    mask = _pick(rng, len(df), rate)
    pick = rng.integers(0, 2, size=int(mask.sum()))
    values = [
        [s.replace("_", " ").title(), s.lower()][int(p)]
        for s, p in zip(df.loc[mask, "order_status"], pick, strict=True)
    ]
    _set(frames, key, mask, "order_status", values, "DQ12", log)


def plant_dq13(frames, rate, rng, log) -> None:
    key = f"{OMS}/shipment"
    df = frames[key]
    mask = _pick(rng, len(df), rate)
    early = rng.random(int(mask.sum())) < 0.5
    back = rng.integers(1, 11, size=int(mask.sum()))
    values = []
    for current, order_dt, e, b in zip(
        df.loc[mask, "ship_datetime"], df.loc[mask, "_order_datetime"], early, back, strict=True
    ):
        if e:
            values.append(
                (pd.Timestamp(order_dt) - pd.Timedelta(days=int(b))).strftime("%m/%d/%Y %H:%M")
            )
        elif len(current) == 16 and current[2] == "/":
            values.append(current[:6] + "2052" + current[10:])
        else:
            values.append("2052" + current[4:])
    _set(frames, key, mask, "ship_datetime", values, "DQ13", log)


def _next_month(m: str) -> str:
    year, month = int(m[:4]), int(m[5:7])
    return f"{year + month // 12}_{month % 12 + 1:02d}"


def plant_dq14(frames, rate, rng, log) -> None:
    for key in [f"{OMS}/sales_order_line", f"{PWS}/inventory_transaction"]:
        df = frames[key]
        mask = _pick(rng, len(df), rate)
        before = df.loc[mask, "_month"]
        df.loc[mask, "_month"] = before.map(_next_month).to_numpy()
        for rid, b in zip(df.loc[mask, "record_id"], before, strict=True):
            _log(log, "DQ14", key, rid, "file_month", b, _next_month(b))


def plant_dq16(frames, rate, rng, log) -> None:
    key, orders_key = f"{OMS}/customer", f"{OMS}/sales_order"
    customers, orders = frames[key], frames[orders_key]
    counts = orders["customer_code"].value_counts()
    eligible = customers["customer_code"].map(counts).fillna(0).ge(2).to_numpy()
    mask = eligible & _pick(rng, len(customers), rate)
    by_code = orders.groupby("customer_code", sort=False).indices
    copies = []
    for n, row in enumerate(customers.index[mask]):
        old = customers.at[row, "customer_code"]
        new = f"C{9000000 + n:07d}"
        copy = customers.loc[row].copy()
        city = copy["city"]
        if len(city) > 3:
            pos = int(rng.integers(1, len(city)))
            if rng.random() < 0.5:
                city = city[:pos] + city[pos + 1 :]
            else:
                city = city[:pos] + "aeiou"[int(rng.integers(0, 5))] + city[pos + 1 :]
        copy["customer_code"], copy["record_id"], copy["city"] = new, new, city
        copy["_order"] = customers.at[row, "_order"] + 0.5
        copies.append(copy)
        _log(log, "DQ16", key, new, "customer_code", old, new)
        mine = orders.index[by_code[old]][1:]
        switch = mine[rng.random(len(mine)) < 0.5]
        for o in switch:
            orders.at[o, "customer_code"] = new
            _log(log, "DQ16", orders_key, orders.at[o, "record_id"], "customer_code", old, new)
    if copies:
        frames[key] = pd.concat([customers, pd.DataFrame(copies)], ignore_index=True)


def plant_dq17(frames, rate, rng, log) -> None:
    key = f"{OMS}/item"
    df = frames[key]
    codes = sorted(df["item_code"].unique())
    names = df.drop_duplicates("item_code").set_index("item_code")["item_name"]
    for code in codes:
        name = names[code]
        if rng.random() >= rate:
            continue
        words = name.split()
        if any(w in ITEM_ABBREVIATIONS for w in words):
            short = " ".join(ITEM_ABBREVIATIONS.get(w, w) for w in words)
        else:
            longest = max(words, key=len)
            short = name.replace(longest, longest[:4] + ".", 1)
        if short == name:
            continue
        df.loc[df["item_code"].eq(code), "item_name"] = short
        _log(log, "DQ17", key, code, "item_name", name, short)


PLANTERS = [
    ("DQ07", plant_dq07),
    ("DQ02", plant_dq02),
    ("DQ03", plant_dq03),
    ("DQ04", plant_dq04),
    ("DQ16", plant_dq16),
    ("DQ05", plant_dq05),
    ("DQ06", plant_dq06),
    ("DQ08", plant_dq08),
    ("DQ09", plant_dq09),
    ("DQ10", plant_dq10),
    ("DQ11", plant_dq11),
    ("DQ12", plant_dq12),
    ("DQ13", plant_dq13),
    ("DQ14", plant_dq14),
    ("DQ15", plant_dq15),
    ("DQ17", plant_dq17),
    ("DQ01", plant_dq01),
]
