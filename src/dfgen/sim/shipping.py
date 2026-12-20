"""Customer shipping: DC ready days, transit days and freight cost."""

import math
from bisect import bisect_right
from datetime import date, timedelta

import pandas as pd

from dfgen.master.geography import BASE_COST_2019, MODE_FACTOR


class Shipping:
    def __init__(self, settings, master, prices) -> None:
        self.fulfil = settings.fulfilment
        self.promised = settings.demand.promised_days
        self.factor = prices.freight_factor
        self.units = {
            int(r.item_id): max(1, math.ceil(r.weight_kg / self.fulfil.freight_weight_unit_kg))
            for r in master.items.itertuples(index=False)
        }
        self.queues: dict[int, list[int]] = {}

    def ready_day(self, order_day: date, mode: str) -> date:
        return order_day + timedelta(days=self.fulfil.handling_days[mode])

    def band(self, miles: float) -> int:
        return max(0, bisect_right(self.fulfil.distance_bands_miles, miles) - 1)

    def transit_days(self, mode: str, miles: float) -> int:
        return int(self.fulfil.transit_days[mode][self.band(miles)])

    def freight_cost(
        self, lines: list[tuple[int, float]], mode: str, miles: float, month: pd.Period
    ) -> float:
        """Sum of quantity times freight units times the mode and band rate of the month."""
        rate = BASE_COST_2019[self.band(miles)] * MODE_FACTOR[mode] * float(self.factor[month])
        return round(sum(q * self.units[item] * rate for item, q in lines), 2)

    def status(self, mode: str, actual_days: int) -> str:
        promised = self.promised[mode]
        if actual_days > promised:
            return "LATE"
        return "ADVANCE" if actual_days < promised else "ON_TIME"
