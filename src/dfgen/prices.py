"""Turn the 2019 anchors and simple synthetic annual drift into monthly prices."""

import math
from dataclasses import dataclass

import numpy as np
import pandas as pd

from dfgen.config import Settings
from dfgen.content import Content
from dfgen.rng import Streams

MONTHS = pd.period_range("2010-01", "2019-12", freq="M")
INDEX_WINDOW = pd.period_range("2009-01", "2019-12", freq="M")


@dataclass(frozen=True, eq=False)
class PriceBook:
    months: pd.PeriodIndex
    list_price: pd.DataFrame
    supplier_price: pd.DataFrame
    freight_factor: pd.Series
    wage_factor: pd.Series
    cpi_factor: pd.Series


def drift_series(annual_drift: float, noise: float = 0.0, rng=None) -> pd.Series:
    """Monthly ratio curve across 2009-01 to 2019-12 scaled so the 2019 average equals 1.0."""
    steps = np.arange(len(INDEX_WINDOW), dtype=float) / 12.0
    values = (1.0 + annual_drift) ** steps
    if noise > 0.0 and rng is not None:
        values = values * rng.uniform(1.0 - noise, 1.0 + noise, size=len(INDEX_WINDOW))
    series = pd.Series(values, index=INDEX_WINDOW)
    return series / series[series.index.year == 2019].mean()


def _half_year(r: pd.Series) -> pd.Series:
    halves = r.groupby([r.index.year, (r.index.month > 6).astype(int)]).mean()
    keys = [(m.year - 1, 1) if m.month <= 6 else (m.year, 0) for m in MONTHS]
    return pd.Series([halves[k] for k in keys], index=MONTHS)


def _previous_quarter(r: pd.Series) -> pd.Series:
    quarters = r.groupby(r.index.asfreq("Q")).mean()
    return pd.Series([quarters[m.asfreq("Q") - 1] for m in MONTHS], index=MONTHS)


def _previous_month(r: pd.Series) -> pd.Series:
    return pd.Series([r[m - 1] for m in MONTHS], index=MONTHS)


def _retail(p: float) -> float:
    return math.floor(p) + 0.99 if p >= 10 else round(p, 2)


def build_price_book(
    settings: Settings, content: Content, streams: Streams | None = None
) -> PriceBook:
    """Monthly list and supplier prices for 2010-01 to 2019-12 from synthetic drift."""
    cfg = settings.pricing
    rng = (streams or Streams(settings.seed)).get("prices")
    sell_ratio = drift_series(cfg.selling_annual_drift)
    cost_ratio = drift_series(cfg.cost_annual_drift, cfg.cost_monthly_noise, rng)
    half = _half_year(sell_ratio)

    list_rows = {}
    for item in content.catalogue.itertuples(index=False):
        list_rows[item.item_code] = [_retail(item.list_price_2019 * f) for f in half]
    list_price = pd.DataFrame.from_dict(list_rows, orient="index", columns=MONTHS)
    list_price.index.name = "item_code"

    catalogue = content.catalogue.set_index("item_code")
    raw = content.raw_materials.set_index("item_code")
    stand_in = settings.procurement.stand_in_supplier_code
    product_cost_factor = _previous_quarter(cost_ratio)
    material_cost_factor = _previous_month(cost_ratio)

    supplier_rows = {}
    for row in content.supplier_items.itertuples(index=False):
        if row.item_code in catalogue.index:
            item = catalogue.loc[row.item_code]
            share = (
                settings.procurement.stand_in_cost_share
                if row.supplier_code == stand_in
                else item.cost_share_2019
            )
            base, factor, digits = item.list_price_2019 * share, product_cost_factor, 2
        else:
            item = raw.loc[row.item_code]
            base, factor, digits = item.price_2019, material_cost_factor, 4
        supplier_rows[(row.supplier_code, row.item_code)] = (
            (base * factor * (1 + row.price_offset)).round(digits).to_numpy()
        )
    supplier_price = pd.DataFrame.from_dict(supplier_rows, orient="index", columns=MONTHS)
    supplier_price.index = pd.MultiIndex.from_tuples(
        supplier_price.index, names=["supplier_code", "item_code"]
    )
    return PriceBook(
        months=MONTHS,
        list_price=list_price,
        supplier_price=supplier_price.sort_index(),
        freight_factor=drift_series(cfg.freight_annual_drift).loc[MONTHS],
        wage_factor=drift_series(cfg.wage_annual_drift).loc[MONTHS],
        cpi_factor=drift_series(cfg.expense_annual_drift).loc[MONTHS],
    )
