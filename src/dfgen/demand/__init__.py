"""Demand: customers, orders and order lines for every day of the run."""

from dataclasses import dataclass

import pandas as pd

from dfgen.demand.orders import draw_orders
from dfgen.demand.volume import daily_expected_lines


@dataclass(frozen=True, eq=False)
class Demand:
    customers: pd.DataFrame
    orders: pd.DataFrame
    lines: pd.DataFrame


def generate_demand(settings, content, master, prices, streams) -> Demand:
    """Balanced, seasonal demand; streams demand.volume and demand.orders."""
    expected = daily_expected_lines(settings, content, master, streams)
    customers, orders, lines = draw_orders(
        settings, content, master, prices, expected, streams.get("demand.orders")
    )
    return Demand(customers, orders, lines)
