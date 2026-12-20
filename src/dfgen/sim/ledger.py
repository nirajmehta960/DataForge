"""Stock ledger at moving weighted average cost per item and location."""

import numpy as np
import pandas as pd

SOURCE_COLUMNS = [
    "receipt_line_id",
    "production_issue_id",
    "production_order_id",
    "transfer_id",
    "order_line_id",
]
COLUMNS = [
    "item_id",
    "location_id",
    "transaction_date",
    "transaction_type",
    "quantity",
    "unit_cost",
    "value",
    "average_cost_after",
    *SOURCE_COLUMNS,
]


class StockLedger:
    def __init__(self, n_items: int, n_locations: int) -> None:
        self.qty = np.zeros((n_items + 1, n_locations + 1))
        self.val = np.zeros((n_items + 1, n_locations + 1))
        self.rows: dict[str, list] = {c: [] for c in COLUMNS}

    def on_hand(self, item_id: int, location_id: int) -> float:
        return float(self.qty[item_id, location_id])

    def average_cost(self, item_id: int, location_id: int) -> float:
        q = self.qty[item_id, location_id]
        return float(self.val[item_id, location_id] / q) if q > 1e-9 else 0.0

    def _append(self, item_id, location_id, day, kind, qty, unit_cost, value, column, source):
        r = self.rows
        r["item_id"].append(item_id)
        r["location_id"].append(location_id)
        r["transaction_date"].append(day)
        r["transaction_type"].append(kind)
        r["quantity"].append(qty)
        r["unit_cost"].append(unit_cost)
        r["value"].append(value)
        r["average_cost_after"].append(self.average_cost(item_id, location_id))
        for c in SOURCE_COLUMNS:
            r[c].append(source if c == column else None)

    def receive(
        self,
        item_id,
        location_id,
        quantity,
        unit_cost,
        day,
        transaction_type,
        source_column,
        source_id,
    ) -> None:
        value = round(quantity * unit_cost, 2)
        self.qty[item_id, location_id] += quantity
        self.val[item_id, location_id] += value
        self._append(
            item_id,
            location_id,
            day,
            transaction_type,
            float(quantity),
            float(unit_cost),
            float(value),
            source_column,
            source_id,
        )

    def issue(
        self, item_id, location_id, quantity, day, transaction_type, source_column, source_id
    ) -> float:
        """Issue at the current average cost, valued in cents; return the positive value."""
        on_hand = self.qty[item_id, location_id]
        if quantity > on_hand + 1e-9:
            raise ValueError(
                f"stock would go negative for item {item_id} at location {location_id}"
            )
        unit_cost = self.average_cost(item_id, location_id)
        if quantity >= on_hand - 1e-9:
            value = round(float(self.val[item_id, location_id]), 2)
            self.qty[item_id, location_id] = 0.0
            self.val[item_id, location_id] = 0.0
        else:
            value = round(quantity * unit_cost, 2)
            self.qty[item_id, location_id] -= quantity
            self.val[item_id, location_id] -= value
        self._append(
            item_id,
            location_id,
            day,
            transaction_type,
            -float(quantity),
            unit_cost,
            -value,
            source_column,
            source_id,
        )
        return value

    def to_frame(self) -> pd.DataFrame:
        frame = pd.DataFrame(self.rows, columns=COLUMNS)
        for c in SOURCE_COLUMNS:
            frame[c] = frame[c].astype("Int64")
        frame.insert(0, "transaction_id", np.arange(1, len(frame) + 1))
        return frame
