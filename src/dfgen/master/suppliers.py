"""Build proc.supplier, proc.supplier_item, the preferred-supplier table and supplier history."""

from datetime import date, timedelta

import pandas as pd

from dfgen.config import Settings
from dfgen.content import Content
from dfgen.master.reference import OPENING, with_standard
from dfgen.prices import PriceBook


def _approval(active_from: str) -> pd.Timestamp:
    return max(OPENING, pd.Timestamp(active_from))


def _open_on(frm, to, day: str) -> bool:
    return isinstance(frm, str) and frm <= day and (not isinstance(to, str) or to >= day)


def build_suppliers(
    settings: Settings,
    content: Content,
    prices: PriceBook,
    item_index: dict[str, int],
    months: pd.PeriodIndex,
):
    """Return (tables, preferred, history, terms) for suppliers approved by the run end."""
    end = settings.profile.end_date
    end_text = end.isoformat()
    last_month = months[-1]
    sup = content.suppliers[content.suppliers["active_from"] <= end_text].reset_index(drop=True)
    sup_id = {c: i for i, c in enumerate(sup["supplier_code"], start=1)}
    inactive = sup["active_to"].notna() & (sup["active_to"] < end_text)
    created = sup["active_from"].map(_approval)
    modified = created.where(
        ~inactive, sup["active_to"].map(lambda d: pd.Timestamp(d) + timedelta(days=1))
    )
    supplier = pd.DataFrame(
        {
            "supplier_id": range(1, len(sup) + 1),
            "supplier_code": sup["supplier_code"],
            "supplier_name": sup["supplier_name"],
            "classification": sup["classification"],
            "country_code": sup["country_code"],
            "payment_terms_days": sup["payment_terms_days"].astype(int),
            "status": inactive.map({True: "INACTIVE", False: "ACTIVE"}),
        }
    )
    tables = {
        "proc.supplier": with_standard(supplier, "PWS", sup["supplier_code"], created, modified)
    }

    si = content.supplier_items[content.supplier_items["supplier_code"].isin(sup_id)]
    si = si.reset_index(drop=True)
    pairs = list(zip(si["supplier_code"], si["item_code"], strict=True))
    assert len(set(pairs)) == len(pairs), "supplier_items.csv repeats a supplier and item pair"
    terms = sup.set_index("supplier_code")
    price_rows = prices.supplier_price.loc[pairs, months]
    month_ends = [m.end_time.date().isoformat() for m in months]

    item_hist, si_hist, sup_hist = [], [], []
    modified_si = []
    for k, row in enumerate(si.itertuples(index=False)):
        approved = terms.loc[row.supplier_code, "active_from"]
        series = price_rows.iloc[k]
        events = [_approval(approved)]
        changed = series.ne(series.shift()) & (series.index > months[0])
        events += [m.start_time for m in series.index[changed.to_numpy()]]
        if isinstance(row.preferred_from, str) and row.preferred_from <= end_text:
            events.append(pd.Timestamp(row.preferred_from))
        if isinstance(row.preferred_to, str) and row.preferred_to < end_text:
            events.append(pd.Timestamp(row.preferred_to) + timedelta(days=1))
        modified_si.append(max(e for e in events if e <= pd.Timestamp(end)))
        for m, m_end in zip(months, month_ends, strict=True):
            if approved <= m_end:
                si_hist.append(
                    (
                        row.supplier_code,
                        row.item_code,
                        str(m),
                        float(series[m]),
                        _open_on(row.preferred_from, row.preferred_to, m_end),
                    )
                )
    supplier_item = pd.DataFrame(
        {
            "supplier_id": si["supplier_code"].map(sup_id),
            "item_id": si["item_code"].map(item_index),
            "unit_price": price_rows[last_month].to_numpy(),
            "lead_time_days": [
                int(terms.loc[c, "lead_time_min"] + terms.loc[c, "lead_time_max"]) // 2
                for c in si["supplier_code"]
            ],
            "is_preferred": [
                _open_on(f, t, end_text)
                for f, t in zip(si["preferred_from"], si["preferred_to"], strict=True)
            ],
        }
    )
    created_si = si["supplier_code"].map(lambda c: _approval(terms.loc[c, "active_from"]))
    tables["proc.supplier_item"] = with_standard(
        supplier_item, "PWS", [f"{s}-{i}" for s, i in pairs], created_si.to_numpy(), modified_si
    )

    make = set(content.catalogue.loc[content.catalogue["make_buy_flag"].eq("MAKE"), "item_code"])
    bought = set(content.catalogue["item_code"]) - make
    used = si[si["preferred_from"].notna() & (si["preferred_from"] <= end_text)]
    preferred = (
        pd.DataFrame(
            {
                "item_id": used["item_code"].map(item_index),
                "location_kind": used["item_code"].map(lambda c: "DC" if c in bought else "PLANT"),
                "supplier_id": used["supplier_code"].map(sup_id),
                "from_date": used["preferred_from"].map(date.fromisoformat),
                "to_date": used["preferred_to"].map(
                    lambda d: date.fromisoformat(d) if isinstance(d, str) else date.max
                ),
            }
        )
        .sort_values(["item_id", "from_date"], kind="stable")
        .reset_index(drop=True)
    )

    for code in content.catalogue["item_code"]:
        for m in months:
            item_hist.append((code, str(m), float(prices.list_price.loc[code, m])))
    for row in sup.itertuples(index=False):
        for m, m_end in zip(months, month_ends, strict=True):
            if row.active_from <= m_end:
                gone = isinstance(row.active_to, str) and row.active_to < m_end
                sup_hist.append((row.supplier_code, str(m), "INACTIVE" if gone else "ACTIVE"))
    history = {
        "ref.item": pd.DataFrame(item_hist, columns=["item_code", "month", "list_price"]),
        "proc.supplier_item": pd.DataFrame(
            si_hist, columns=["supplier_code", "item_code", "month", "unit_price", "is_preferred"]
        ),
        "proc.supplier": pd.DataFrame(sup_hist, columns=["supplier_code", "month", "status"]),
    }
    supplier_terms = pd.DataFrame(
        {
            "supplier_id": supplier["supplier_id"],
            "supplier_code": sup["supplier_code"],
            "country_code": sup["country_code"],
            "lead_time_min": sup["lead_time_min"].astype(int),
            "lead_time_max": sup["lead_time_max"].astype(int),
            "on_time_rate": sup["on_time_rate"],
        }
    )
    return tables, preferred, history, supplier_terms
