"""Expected order lines per day, segment and category, before any stock exists."""

import numpy as np
import pandas as pd

from dfgen.config import Settings
from dfgen.content import Content


def sellable_categories(content: Content) -> list[str]:
    return content.segment_category_mix["category_name"].tolist()


def daily_expected_lines(settings: Settings, content: Content, master, streams) -> np.ndarray:
    """Array of days by segments by categories, in segment-setting and mix-file order."""
    rng = streams.get("demand.volume")
    demand = settings.demand
    days = pd.date_range(settings.profile.start_date, settings.profile.end_date, freq="D")
    categories = sellable_categories(content)
    segments = list(demand.segments)
    months = pd.period_range(days[0], days[-1], freq="M")
    noise = rng.uniform(1 - demand.noise, 1 + demand.noise, size=(len(months), len(categories)))

    mix = content.segment_category_mix.set_index("category_name").loc[categories, segments]
    season = content.seasonality.set_index("category_name").loc[categories]
    season = season[[f"m{m:02d}" for m in range(1, 13)]].to_numpy()
    order_share = np.array([demand.segments[s].share for s in segments])
    mean_lines = np.array([sum(demand.segments[s].lines_per_order) / 2 for s in segments])
    shares = order_share * mean_lines / (order_share * mean_lines).sum()

    month_pos = (days.year - days[0].year) * 12 + days.month - days[0].month
    base = settings.profile.base_lines_per_month / days.days_in_month.to_numpy()
    base = base * (1 + demand.annual_growth) ** (month_pos.to_numpy() / 12)
    per_cat = season[:, days.month - 1].T * noise[month_pos]
    lines = base[:, None, None] * shares[None, :, None] * mix.to_numpy().T[None, :, :]
    return lines * per_cat[:, None, :]
