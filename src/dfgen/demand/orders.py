"""Draw orders, customers and order lines from the expected daily lines."""

import math

import numpy as np
import pandas as pd

from dfgen.config import Settings
from dfgen.content import Content
from dfgen.demand.volume import sellable_categories
from dfgen.prices import MONTHS, PriceBook

DAY_START, DAY_END = 6 * 3600, 23 * 3600 + 59 * 60


def _percent_range(bounds: tuple[float, float]) -> tuple[int, int]:
    return round(bounds[0] * 100), round(bounds[1] * 100)


def draw_orders(
    settings: Settings,
    content: Content,
    master,
    prices: PriceBook,
    expected: np.ndarray,
    rng: np.random.Generator,
):
    """Return (customers, orders, lines) frames; orders are numbered in time order per day."""
    demand = settings.demand
    segments = list(demand.segments)
    seg_cfg = [demand.segments[s] for s in segments]
    categories = sellable_categories(content)
    days = pd.date_range(settings.profile.start_date, settings.profile.end_date, freq="D")

    catalogue = content.catalogue
    cat_pos = {c: i for i, c in enumerate(categories)}
    item_cat = catalogue["category_name"].map(cat_pos).to_numpy()
    weight = catalogue["list_price_2019"].to_numpy() ** demand.item_price_exponent
    weight = weight / pd.Series(weight).groupby(item_cat).transform("sum").to_numpy()
    item_ids = catalogue["item_code"].map(master.item_index).to_numpy()
    bulky = catalogue["list_price_2019"].to_numpy() > demand.bulky_price_threshold
    list_matrix = prices.list_price.loc[catalogue["item_code"]].to_numpy()

    state = content.state
    state_codes = state["state_code"].tolist()
    pop = state["population_2020"].to_numpy()
    pop = pop / pop.sum()
    regions = ["NORTHEAST", "MIDWEST", "SOUTH", "WEST"]
    state_region = state["region"].map({r: i for i, r in enumerate(regions)}).to_numpy()
    pref = content.regional_preference.set_index("category_name").loc[categories, regions]
    pref = pref.to_numpy()
    cities = {
        code: (
            grp[["city", "postal_code"]].to_numpy(),
            (grp["population"] / grp["population"].sum()).to_numpy(),
        )
        for code, grp in content.us_city.groupby("state_code", sort=False)
    }

    modes = list(demand.ship_mode_shares)
    mode_p = np.array(list(demand.ship_mode_shares.values()))
    pay = [
        (list(c.payment_type_shares), np.cumsum(list(c.payment_type_shares.values())))
        for c in seg_cfg
    ]
    mean_lines = np.array([(c.lines_per_order[0] + c.lines_per_order[1]) / 2 for c in seg_cfg])
    fraud_p = demand.fraud_share / demand.segments["CONSUMER"].share
    consumer = segments.index("CONSUMER")
    cons_lo, cons_hi = _percent_range(demand.consumer_discount_rate)
    vol_lo, vol_hi = _percent_range(demand.volume_discount_rate)

    pools: dict[tuple[int, int], list[int]] = {}
    customers, orders, lines = [], [], []
    for d, day in enumerate(days):
        counts = rng.poisson(expected[d].sum(axis=1) / mean_lines)
        seg = np.repeat(np.arange(len(segments)), counts)
        n = len(seg)
        if n == 0:
            continue
        secs = rng.integers(DAY_START, DAY_END + 1, size=n)
        order = np.argsort(secs, kind="stable")
        seg, secs = seg[order], secs[order]
        states = rng.choice(len(state_codes), size=n, p=pop)
        lo = np.array([seg_cfg[s].lines_per_order[0] for s in seg])
        hi = np.array([seg_cfg[s].lines_per_order[1] for s in seg])
        n_lines = rng.integers(lo, hi + 1)
        repeat_u, mode_i, outcome_u, pay_u = (
            rng.random(n),
            rng.choice(4, n, p=mode_p),
            rng.random(n),
            rng.random(n),
        )
        month_i = (day.year - MONTHS[0].year) * 12 + day.month - 1
        cat_lines = expected[d]
        probs = {}
        for k in range(n):
            s, st = int(seg[k]), int(states[k])
            cfg = seg_cfg[s]
            pool = pools.setdefault((s, st), [])
            if pool and repeat_u[k] < cfg.repeat_probability:
                customer_id = pool[int(rng.integers(len(pool)))]
            else:
                customer_id = len(customers) + 1
                city_rows, city_p = cities[state_codes[st]]
                city, postal = city_rows[int(rng.choice(len(city_p), p=city_p))]
                stamp = day + pd.Timedelta(seconds=int(secs[k]))
                customers.append(
                    (
                        customer_id,
                        f"C{customer_id:07d}",
                        segments[s],
                        city,
                        state_codes[st],
                        postal,
                        stamp,
                    )
                )
                pool.append(customer_id)
            order_id = len(orders) + 1
            if outcome_u[k] < demand.canceled_share:
                outcome = "CANCELED"
            elif s == consumer and outcome_u[k] < demand.canceled_share + fraud_p:
                outcome = "SUSPECTED_FRAUD"
            else:
                outcome = "OPEN"
            names, cum = pay[s]
            payment = names[min(int(np.searchsorted(cum, pay_u[k], side="right")), len(names) - 1)]
            orders.append(
                (
                    order_id,
                    f"SO-{day.year}-{order_id:06d}",
                    customer_id,
                    day + pd.Timedelta(seconds=int(secs[k])),
                    segments[s],
                    state_codes[st],
                    master.dc_for_state[state_codes[st]],
                    modes[int(mode_i[k])],
                    payment,
                    outcome,
                )
            )

            key = (s, int(state_region[st]))
            if key not in probs:
                p = cat_lines[s][item_cat] * pref[item_cat, key[1]] * weight
                probs[key] = p / p.sum()
            picks = rng.choice(len(item_ids), size=int(n_lines[k]), replace=False, p=probs[key])
            u_lo, u_hi = cfg.units_per_line
            qty = rng.integers(u_lo, u_hi + 1, size=len(picks))
            order_rate = int(rng.integers(vol_lo, vol_hi + 1)) / 100 if s != consumer else 0.0
            for j, item in enumerate(picks):
                q = int(qty[j])
                if bulky[item]:
                    q = math.ceil(q / 4)
                price = float(list_matrix[item, month_i])
                if s == consumer:
                    hit = rng.random() < demand.consumer_discount_line_share
                    rate = int(rng.integers(cons_lo, cons_hi + 1)) / 100 if hit else 0.0
                else:
                    rate = order_rate
                gross = q * price
                discount = round(gross * rate, 2)
                lines.append(
                    (
                        len(lines) + 1,
                        order_id,
                        j + 1,
                        int(item_ids[item]),
                        float(q),
                        price,
                        discount,
                        round(gross - discount, 2),
                    )
                )

    customer_frame = pd.DataFrame(
        customers,
        columns=[
            "customer_id",
            "customer_code",
            "segment",
            "city",
            "state_code",
            "postal_code",
            "created_at",
        ],
    )
    customer_frame.insert(6, "source_system", "OMS")
    customer_frame.insert(7, "source_record_id", customer_frame["customer_code"])
    customer_frame["modified_at"] = customer_frame["created_at"]
    order_frame = pd.DataFrame(
        orders,
        columns=[
            "order_id",
            "order_number",
            "customer_id",
            "order_datetime",
            "segment",
            "state_code",
            "location_id",
            "ship_mode",
            "payment_type",
            "outcome",
        ],
    )
    line_frame = pd.DataFrame(
        lines,
        columns=[
            "order_line_id",
            "order_id",
            "line_number",
            "item_id",
            "quantity",
            "unit_price",
            "discount_amount",
            "net_amount",
        ],
    )
    return customer_frame, order_frame, line_frame
