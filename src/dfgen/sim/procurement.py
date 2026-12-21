"""Purchase orders, delivery behaviour drawn at order time, and goods receipts."""

import math
from dataclasses import dataclass, field
from datetime import date, datetime, time, timedelta

import numpy as np
import pandas as pd

from dfgen.prices import MONTHS

REASONS = ["DAMAGED", "WRONG_SPEC", "LATE_SHIPMENT"]
PO_TIME, GR_TIME = time(8, 0), time(10, 0)


@dataclass(eq=False)
class Delivery:
    due_date: date
    po_id: int
    po_line_id: int
    item_id: int
    quantity: float
    rejected: float
    reason: str | None


@dataclass
class _Order:
    po_id: int
    po_number: str
    supplier_id: int
    location_id: int
    po_date: date
    expected: date
    lead_days: int
    is_expedited: bool
    expedite_rate: float
    expedite_cost: float = 0.0
    modified: datetime | None = None
    lines: list[int] = field(default_factory=list)


@dataclass
class _Line:
    po_line_id: int
    po_id: int
    line_number: int
    item_id: int
    ordered: float
    unit_price: float
    canceled: float = 0.0
    received: float = 0.0
    first_due: date | None = None
    modified: datetime | None = None


def _month_pos(day: date) -> int:
    return (day.year - MONTHS[0].year) * 12 + day.month - 1


class Purchasing:
    def __init__(self, settings, master, prices, rng: np.random.Generator) -> None:
        self.cfg = settings.procurement
        self.fulfil = settings.fulfilment
        self.rng = rng
        terms = master.supplier_terms.set_index("supplier_id")
        self.terms = terms
        self.overseas = {int(s): c != "US" for s, c in terms["country_code"].items()}
        code_of_item = {i: c for c, i in master.item_index.items()}
        price = prices.supplier_price
        self.price_rows = {}
        for k, (s_code, i_code) in enumerate(price.index):
            match = terms.index[terms["supplier_code"].eq(s_code)]
            if len(match):
                self.price_rows[(int(match[0]), master.item_index[i_code])] = k
        self.price_matrix = price.to_numpy()
        self.code_of_item = code_of_item
        self.orders: list[_Order] = []
        self.lines: list[_Line] = []
        self.today: dict[tuple[date, int, int], int] = {}
        self.pending: dict[date, list[Delivery]] = {}
        self.line_deliveries: dict[int, list[Delivery]] = {}
        self.open_qty: dict[tuple[int, int], float] = {}
        self.receipts: list[tuple] = []
        self.receipt_lines: list[tuple] = []

    def on_order(self, item_id: int, location_id: int) -> float:
        return self.open_qty.get((item_id, location_id), 0.0)

    def unit_price(self, supplier_id: int, item_id: int, day: date) -> float:
        return float(self.price_matrix[self.price_rows[(supplier_id, item_id)], _month_pos(day)])

    def _lead_days(self, supplier_id: int, day: date, expedited: bool) -> int:
        t = self.terms.loc[supplier_id]
        lead = float(self.rng.integers(int(t.lead_time_min), int(t.lead_time_max) + 1))
        if expedited:
            lead *= self.fulfil.expedite_lead_time_factor
        return max(1, round(lead))

    def _on_time_rate(self, supplier_id: int, day: date) -> float:
        return float(self.terms.loc[supplier_id, "on_time_rate"])

    def _deliveries(self, order: _Order, line: _Line, day: date) -> list[Delivery]:
        cfg, rng = self.cfg, self.rng
        due = order.expected
        if rng.random() < 1 - self._on_time_rate(order.supplier_id, day):
            due += timedelta(
                days=int(rng.integers(cfg.late_delay_days[0], cfg.late_delay_days[1] + 1))
            )
        parts = [(due, line.ordered)]
        if rng.random() < cfg.split_delivery_share and line.ordered >= 2:
            first = max(1.0, math.floor(line.ordered * rng.uniform(*cfg.split_first_share)))
            gap = int(rng.integers(cfg.split_gap_days[0], cfg.split_gap_days[1] + 1))
            second_due = due + timedelta(days=gap)
            parts = [(due, first)]
            remainder = line.ordered - first
            limit = order.expected + timedelta(days=cfg.remainder_cancel_late_days)
            if second_due > limit:
                line.canceled = remainder
                line.modified = datetime.combine(due, GR_TIME)
            else:
                parts.append((second_due, remainder))
        out = []
        for part_due, qty in parts:
            rejected, reason = 0.0, None
            if rng.random() < cfg.rejection_line_share:
                share = rng.uniform(*cfg.rejection_rate)
                rejected = float(min(qty, math.ceil(qty * share)))
                reason = REASONS[int(rng.integers(len(REASONS)))]
            out.append(
                Delivery(
                    part_due, order.po_id, line.po_line_id, line.item_id, qty, rejected, reason
                )
            )
        line.first_due = parts[0][0]
        return out

    def place(
        self,
        day: date,
        location_id: int,
        supplier_id: int,
        lines: list[tuple[int, float]],
        expedited: bool,
    ) -> int:
        """Add lines to the supplier's order for the site and day; returns the po_id."""
        key = (day, supplier_id, location_id)
        if key in self.today:
            order = self.orders[self.today[key] - 1]
            order.is_expedited = order.is_expedited or expedited
        else:
            po_id = len(self.orders) + 1
            lead = self._lead_days(supplier_id, day, expedited)
            rate = float(self.rng.uniform(*self.fulfil.expedite_cost_rate))
            order = _Order(
                po_id,
                f"PO-{day.year}-{po_id:06d}",
                supplier_id,
                location_id,
                day,
                day + timedelta(days=lead),
                lead,
                expedited,
                rate,
            )
            self.orders.append(order)
            self.today[key] = po_id
        for item_id, qty in lines:
            line = _Line(
                len(self.lines) + 1,
                order.po_id,
                len(order.lines) + 1,
                item_id,
                float(qty),
                self.unit_price(supplier_id, item_id, day),
            )
            self.lines.append(line)
            order.lines.append(line.po_line_id)
            if expedited:
                order.expedite_cost += order.expedite_rate * line.ordered * line.unit_price
            deliveries = self._deliveries(order, line, day)
            self.line_deliveries[line.po_line_id] = deliveries
            for d in deliveries:
                self.pending.setdefault(d.due_date, []).append(d)
            k = (item_id, location_id)
            self.open_qty[k] = self.open_qty.get(k, 0.0) + line.ordered - line.canceled
        return order.po_id

    def due(self, day: date) -> list[Delivery]:
        due = self.pending.pop(day, [])
        return [d for d in due if d in self.line_deliveries.get(d.po_line_id, [])]

    def receive(self, day: date, deliveries: list[Delivery]) -> list[tuple[int, int, float, float]]:
        """One receipt per order and day; returns accepted quantities at the order price."""
        out = []
        by_po: dict[int, list[Delivery]] = {}
        for d in deliveries:
            by_po.setdefault(d.po_id, []).append(d)
        stamp = datetime.combine(day, GR_TIME)
        for po_id in sorted(by_po):
            order = self.orders[po_id - 1]
            receipt_id = len(self.receipts) + 1
            number = f"GR-{day.year}-{receipt_id:06d}"
            self.receipts.append((receipt_id, number, po_id, order.location_id, day, stamp))
            for n, d in enumerate(by_po[po_id], start=1):
                line = self.lines[d.po_line_id - 1]
                accepted = d.quantity - d.rejected
                receipt_line_id = len(self.receipt_lines) + 1
                self.receipt_lines.append(
                    (
                        receipt_line_id,
                        receipt_id,
                        d.po_line_id,
                        d.quantity,
                        accepted,
                        d.rejected,
                        d.reason,
                        f"{number}-{n:02d}",
                        stamp,
                    )
                )
                line.received += d.quantity
                line.modified = stamp
                order.modified = stamp
                self.line_deliveries[d.po_line_id].remove(d)
                self.open_qty[(d.item_id, order.location_id)] -= d.quantity
                out.append((receipt_line_id, d.item_id, accepted, line.unit_price))
        return out

    def cancel_open_lines(
        self,
        day: date,
        item_ids: set[int],
        shipped_before: date,
        supplier_ids: set[int] | None = None,
    ) -> None:
        """Cancel unreceived quantity of open lines whose first delivery is after the date."""
        stamp = datetime.combine(day, GR_TIME)
        for line in self.lines:
            waiting = self.line_deliveries.get(line.po_line_id, [])
            if line.item_id not in item_ids or not waiting or line.first_due <= shipped_before:
                continue
            order = self.orders[line.po_id - 1]
            if supplier_ids is not None and order.supplier_id not in supplier_ids:
                continue
            qty = sum(d.quantity for d in waiting)
            line.canceled += qty
            line.modified = stamp
            order.modified = stamp
            self.open_qty[(line.item_id, order.location_id)] -= qty
            self.line_deliveries[line.po_line_id] = []

    def _status(self, order: _Order) -> str:
        lines = [self.lines[i - 1] for i in order.lines]
        received = sum(x.received for x in lines)
        if all(x.received + x.canceled >= x.ordered - 1e-9 for x in lines):
            return "CANCELED" if received == 0 else "CLOSED"
        return "PARTIALLY_RECEIVED" if received > 0 else "OPEN"

    def frames(self) -> dict[str, pd.DataFrame]:
        po = pd.DataFrame(
            [
                (
                    o.po_id,
                    o.po_number,
                    o.supplier_id,
                    o.location_id,
                    o.po_date,
                    o.expected,
                    self._status(o),
                    o.is_expedited,
                    round(o.expedite_cost, 2),
                    "PWS",
                    o.po_number,
                    datetime.combine(o.po_date, PO_TIME),
                    o.modified or datetime.combine(o.po_date, PO_TIME),
                )
                for o in self.orders
            ],
            columns=[
                "po_id",
                "po_number",
                "supplier_id",
                "location_id",
                "po_date",
                "expected_delivery_date",
                "status",
                "is_expedited",
                "expedite_cost",
                "source_system",
                "source_record_id",
                "created_at",
                "modified_at",
            ],
        )
        pol = pd.DataFrame(
            [
                (
                    x.po_line_id,
                    x.po_id,
                    x.line_number,
                    x.item_id,
                    x.ordered,
                    x.unit_price,
                    x.canceled,
                    "PWS",
                    f"{self.orders[x.po_id - 1].po_number}-{x.line_number:02d}",
                    datetime.combine(self.orders[x.po_id - 1].po_date, PO_TIME),
                    x.modified or datetime.combine(self.orders[x.po_id - 1].po_date, PO_TIME),
                )
                for x in self.lines
            ],
            columns=[
                "po_line_id",
                "po_id",
                "line_number",
                "item_id",
                "ordered_quantity",
                "unit_price",
                "canceled_quantity",
                "source_system",
                "source_record_id",
                "created_at",
                "modified_at",
            ],
        )
        gr = pd.DataFrame(
            [(*r[:5], "PWS", r[1], r[5], r[5]) for r in self.receipts],
            columns=[
                "receipt_id",
                "receipt_number",
                "po_id",
                "location_id",
                "receipt_date",
                "source_system",
                "source_record_id",
                "created_at",
                "modified_at",
            ],
        )
        grl = pd.DataFrame(
            [(*r[:7], "PWS", r[7], r[8], r[8]) for r in self.receipt_lines],
            columns=[
                "receipt_line_id",
                "receipt_id",
                "po_line_id",
                "received_quantity",
                "accepted_quantity",
                "rejected_quantity",
                "rejection_reason_code",
                "source_system",
                "source_record_id",
                "created_at",
                "modified_at",
            ],
        )
        return {
            "proc.purchase_order": po,
            "proc.purchase_order_line": pol,
            "proc.goods_receipt": gr,
            "proc.goods_receipt_line": grl,
        }
