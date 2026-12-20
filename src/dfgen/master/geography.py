"""Build ref.service_area, ref.freight_rate and the state-to-DC lookups."""

import math

import pandas as pd

from dfgen.config import Settings
from dfgen.content import Content
from dfgen.master.reference import with_standard
from dfgen.prices import PriceBook

EARTH_RADIUS_MILES = 3958.8
SHIP_MODES = ["STANDARD_CLASS", "SECOND_CLASS", "FIRST_CLASS", "SAME_DAY"]
MODE_FACTOR = {"STANDARD_CLASS": 1.0, "SECOND_CLASS": 1.5, "FIRST_CLASS": 2.2, "SAME_DAY": 3.5}
BASE_COST_2019 = [4.00, 5.50, 7.00, 8.50]


def haversine_miles(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp, dl = p2 - p1, math.radians(lon2 - lon1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * EARTH_RADIUS_MILES * math.asin(math.sqrt(a))


def build_geography(
    settings: Settings,
    content: Content,
    prices: PriceBook,
    location: pd.DataFrame,
    last_month: pd.Period,
):
    """Return (tables, dc_for_state, distance): nearest DC per state by great-circle distance."""
    dcs = content.dc_location.merge(location[["location_code", "location_id"]])
    dcs = dcs[dcs["location_type"].eq("DC")]
    rows = []
    for st in content.state.itertuples(index=False):
        best = min(
            (haversine_miles(st.latitude, st.longitude, dc.latitude, dc.longitude), dc.location_id)
            for dc in dcs.itertuples(index=False)
        )
        rows.append((st.state_code, int(best[1]), round(best[0], 2)))
    area = pd.DataFrame(rows, columns=["state_code", "location_id", "distance_miles"])
    tables = {"ref.service_area": with_standard(area, "REF", area["state_code"])}

    bands = settings.fulfilment.distance_bands_miles
    factor = float(prices.freight_factor[last_month])
    rate_rows = []
    for mode in SHIP_MODES:
        for b, low in enumerate(bands):
            high = bands[b + 1] if b + 1 < len(bands) else float("nan")
            cost = round(BASE_COST_2019[b] * MODE_FACTOR[mode] * factor, 2)
            rate_rows.append((len(rate_rows) + 1, mode, float(low), high, cost))
    rate = pd.DataFrame(
        rate_rows,
        columns=[
            "freight_rate_id",
            "ship_mode",
            "min_distance_miles",
            "max_distance_miles",
            "cost_per_unit",
        ],
    )
    ids = [f"{m}-{int(lo)}" for _, m, lo, _, _ in rate_rows]
    tables["ref.freight_rate"] = with_standard(rate, "REF", ids)
    dc_for_state = dict(zip(area["state_code"], area["location_id"], strict=True))
    distance = dict(zip(area["state_code"], area["distance_miles"], strict=True))
    return tables, dc_for_state, distance
