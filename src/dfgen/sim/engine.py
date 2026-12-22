"""Daily simulation: shipments, backorders, purchasing, manufacturing and stock movements."""

import math
from dataclasses import dataclass
from datetime import date, datetime, time, timedelta

import numpy as np
import pandas as pd

from dfgen.sim.ledger import StockLedger
from dfgen.sim.procurement import Purchasing
from dfgen.sim.shipping import Shipping

OPEN_STATUSES = ["PENDING", "PENDING_PAYMENT", "PROCESSING", "ON_HOLD", "PAYMENT_REVIEW"]
HISTORY_TIMES = {
    "OPENING_BALANCE": time(0, 0),
    "PURCHASE_RECEIPT": time(10, 0),
    "PRODUCTION_ISSUE": time(8, 30),
    "PRODUCTION_RECEIPT": time(16, 0),
    "TRANSFER_IN": time(10, 0),
    "TRANSFER_OUT": time(12, 0),
    "SALES_SHIPMENT": time(14, 0),
}
TRANSFER_TIME = time(12, 0)
MO_TIME = time(7, 30)


@dataclass(frozen=True, eq=False)
class SimResult:
    tables: dict[str, pd.DataFrame]
    order_status: pd.Series
    line_discount: pd.DataFrame


@dataclass
class _ProdOrder:
    po_id: int
    number: str
    item_id: int
    planned_qty: float
    planned_start: date
    actual_start: date | None = None
    completion_date: date | None = None
    good_qty: float = 0.0
    scrap_qty: float = 0.0
    status: str = "PLANNED"
    delay_days: int = 0
    delay_reason: str | None = None
    delayed_by_po_line_id: int | None = None
    equip_checked: bool = False
    ready_after: date | None = None
    issued_value: float = 0.0
    modified: datetime | None = None


def _std(df: pd.DataFrame, system: str, record_ids, created, modified) -> pd.DataFrame:
    out = df.copy()
    out["source_system"] = system
    out["source_record_id"] = list(record_ids)
    out["created_at"] = list(created)
    out["modified_at"] = list(modified)
    return out


class _Engine:
    def __init__(self, settings, master, prices, demand, streams) -> None:
        self.settings, self.master, self.prices = settings, master, prices
        self.fulfil, self.mfg = settings.fulfilment, settings.manufacturing
        self.rng = streams.get("sim.engine")
        self.ship_rng = streams.get("sim.shipping")
        self.mfg_rng = streams.get("sim.manufacturing")
        self.buyer = Purchasing(settings, master, prices, streams.get("sim.procurement"))
        self.shipping = Shipping(settings, master, prices)
        self.start, self.end = settings.profile.start_date, settings.profile.end_date
        self.days = list(pd.date_range(self.start, self.end, freq="D").date)
        loc = master.location_index
        self.plant = loc["PLANT"]
        self.dcs = sorted(v for k, v in loc.items() if k != "PLANT")
        self.dc_code = {v: k for k, v in loc.items()}
        self.ledger = StockLedger(len(master.item_index), len(loc))
        items = master.items
        self.products = items["item_id"].astype(int).tolist()
        self.made = set(items.loc[items["make_buy_flag"].eq("MAKE"), "item_id"].astype(int))
        self.raw_ids = master.raw_ids
        self.bom_map = master.bom_map
        self.conv_cost_2019 = master.conv_cost_2019
        self.item_price_2019 = dict(
            zip(items["item_id"].astype(int), items["list_price_2019"].astype(float), strict=True)
        )
        terms = master.supplier_terms
        self.mid_lead = {
            int(r.supplier_id): (int(r.lead_time_min) + int(r.lead_time_max)) // 2
            for r in terms.itertuples(index=False)
        }
        self.pref_dc: dict[int, list[tuple[date, date, int]]] = {}
        self.pref_plant: dict[int, list[tuple[date, date, int]]] = {}
        for r in master.preferred.itertuples():
            bucket = self.pref_dc if r.location_kind == "DC" else self.pref_plant
            bucket.setdefault(int(r.item_id), []).append(
                (r.from_date, r.to_date, int(r.supplier_id))
            )
        self.pairs = [(i, dc) for i in self.products for dc in self.dcs]
        self.pairs += [(i, self.plant) for i in sorted(self.made)]
        self.pairs += [(i, self.plant) for i in self.raw_ids]
        self.policy_pairs = list(self.pairs)
        self.wage_base = float(prices.wage_factor.iloc[0])
        self._load_demand(demand)

    def _load_demand(self, demand) -> None:
        orders, lines = demand.orders, demand.lines
        self.order_day = orders["order_datetime"].dt.date.to_numpy()
        self.order_loc = orders["location_id"].to_numpy()
        self.order_mode = orders["ship_mode"].to_numpy()
        self.order_outcome = orders["outcome"].to_numpy()
        self.order_segment = orders["segment"].to_numpy()
        self.order_number = orders["order_number"].to_numpy()
        self.order_ids = orders["order_id"].to_numpy()
        self.miles = orders["state_code"].map(self.master.distance).to_numpy()
        self.line_id = lines["order_line_id"].to_numpy()
        self.line_item = lines["item_id"].to_numpy()
        self.line_qty = lines["quantity"].to_numpy()
        self.line_price = lines["unit_price"].to_numpy()
        bounds = np.searchsorted(lines["order_id"].to_numpy(), self.order_ids, side="left")
        self.line_start = bounds
        self.line_end = np.append(bounds[1:], len(lines))
        day_idx = np.array([(d - self.start).days for d in self.order_day])
        self.day_first = np.searchsorted(day_idx, np.arange(len(self.days)), side="left")
        self.day_last = np.searchsorted(day_idx, np.arange(len(self.days)), side="right")

        n_items, n_locs = self.ledger.qty.shape
        dem = np.zeros((len(self.days), n_items, n_locs))
        open_line = np.repeat(self.order_outcome == "OPEN", self.line_end - self.line_start)
        line_day = np.repeat(day_idx, self.line_end - self.line_start)
        line_loc = np.repeat(self.order_loc, self.line_end - self.line_start)
        np.add.at(
            dem,
            (line_day[open_line], self.line_item[open_line], line_loc[open_line]),
            self.line_qty[open_line],
        )
        made = sorted(self.made)
        dem[:, made, self.plant] = dem[:, made][:, :, self.dcs].sum(axis=2)
        for fid in made:
            fg_dem = dem[:, fid, self.plant]
            for cid, q_per in self.bom_map[fid]:
                dem[:, cid, self.plant] += fg_dem * q_per
        self.cum = np.concatenate([np.zeros((1, n_items, n_locs)), dem.cumsum(axis=0)])

    def avg_daily(self, d: int) -> np.ndarray:
        """Average daily demand of the last 90 days; the first 90 days use the first 90 days."""
        window = self.fulfil.rop_history_days
        if d < window:
            n = min(window, len(self.days))
            return (self.cum[n] - self.cum[0]) / n
        return (self.cum[d] - self.cum[d - window]) / window

    def planning_rate(self, d: int) -> np.ndarray:
        """Daily demand rate for the coming quarter using last year's seasonal ratio."""
        trail = self.avg_daily(d)
        window, year = self.fulfil.rop_history_days, 365
        if d < year + window or d - year + window > len(self.days):
            return trail
        next_ly = (self.cum[d - year + window] - self.cum[d - year]) / window
        trail_ly = (self.cum[d - year] - self.cum[d - year - window]) / window
        ratio = np.divide(next_ly, trail_ly, out=np.ones_like(trail), where=trail_ly > 0)
        return trail * np.clip(ratio, 0.5, 2.5)

    def preferred(self, item: int, day: date, plant: bool = False) -> int | None:
        bucket = self.pref_plant if plant else self.pref_dc
        for frm, to, supplier in bucket.get(item, []):
            if frm <= day <= to:
                return supplier
        return None

    def run(self) -> SimResult:
        n_items, n_locs = self.ledger.qty.shape
        self.rop = np.zeros((n_items, n_locs))
        self.roq = np.zeros((n_items, n_locs))
        self.waiting = np.zeros((n_items, n_locs))
        self.transit = np.zeros((n_items, n_locs))
        self.queues = {dc: [] for dc in self.dcs}
        self.ready: dict[int, date] = {}
        self.status: dict[int, str] = {}
        self.clearance: dict[tuple[int, int], float] = {}
        self.discounts: list[tuple[int, float, float]] = []
        self.shipments: list[tuple] = []
        self.transfers: list[list] = []
        self.arrivals: dict[date, list[int]] = {}
        self.prod_orders: list[_ProdOrder] = []
        self.prod_issues: list[tuple] = []
        self.wip_qty: dict[int, float] = {}
        self.last_raw_po_line: dict[int, int] = {}
        self.policy_day = self.start
        self._opening()
        for d, day in enumerate(self.days):
            if day.day == 1:
                self._clearance(d)
            if d == 0 or (day.day == 1 and day.month in (1, 4, 7, 10)):
                self._policy(d, day)
            self._receive(day)
            self._produce(day)
            self._new_orders(d, day)
            self._ship(day)
            self._cancel_backorders(day)
            self._replenish(day)
        return self._result()

    def _made_opening_cost(self, item: int) -> float:
        factor = float(self.prices.wage_factor.iloc[0])
        return round(self.mfg.target_cost_share * self.item_price_2019[item] * factor, 4)

    def _opening(self) -> None:
        avg = self.avg_daily(0)
        before = self.start - timedelta(days=1)
        days = self.fulfil.opening_stock_days
        for item, loc in self.pairs:
            qty = math.ceil(days * avg[item, loc])
            if qty <= 0:
                continue
            if item in self.raw_ids:
                supplier = self.preferred(item, self.start, plant=True)
                if supplier is None:
                    continue
                cost = self.buyer.unit_price(supplier, item, self.start)
            elif item in self.made:
                cost = self._made_opening_cost(item)
            else:
                supplier = self.preferred(item, self.start)
                if supplier is None:
                    continue
                cost = self.buyer.unit_price(supplier, item, self.start)
            self.ledger.receive(item, loc, float(qty), cost, before, "OPENING_BALANCE", None, None)

    def _clearance(self, d: int) -> None:
        avg = self.avg_daily(d)
        self.clearance = {}
        lo, hi = self.fulfil.clearance_rate
        for item in self.products:
            for dc in self.dcs:
                on_hand = self.ledger.qty[item, dc]
                if on_hand <= 0:
                    continue
                demand = avg[item, dc]
                cover = on_hand / demand if demand > 0 else math.inf
                if cover > self.fulfil.clearance_days_of_supply:
                    self.clearance[(item, dc)] = float(self.rng.uniform(lo, hi))

    def _lead_time(self, item: int, loc: int, day: date) -> int:
        if item in self.raw_ids:
            supplier = self.preferred(item, day, plant=True)
            return self.mid_lead[supplier] if supplier is not None else 30
        if loc == self.plant:
            return self.mfg.production_days + 2
        if item in self.made:
            return 7 + self.fulfil.plant_transfer_days[self.dc_code[loc]]
        supplier = self.preferred(item, day)
        return self.mid_lead[supplier] if supplier is not None else 30

    def _policy(self, d: int, day: date) -> None:
        avg = self.planning_rate(d)
        self.policy_day = day
        for item, loc in self.pairs:
            a = avg[item, loc]
            lead = self._lead_time(item, loc, day)
            roq_days = (
                self.mfg.raw_material_roq_days
                if item in self.raw_ids
                else self.fulfil.reorder_quantity_days
            )
            self.rop[item, loc] = a * lead + self.fulfil.safety_stock_days * a
            self.roq[item, loc] = math.ceil(roq_days * a - 1e-9)

    def _receive(self, day: date) -> None:
        due = self.buyer.due(day)
        for receipt_line_id, item, accepted, price in self.buyer.receive(day, due):
            if accepted <= 0:
                continue
            receipt_id = self.buyer.receipt_lines[receipt_line_id - 1][1]
            loc = self.buyer.receipts[receipt_id - 1][3]
            self.ledger.receive(
                item,
                loc,
                accepted,
                price,
                day,
                "PURCHASE_RECEIPT",
                "receipt_line_id",
                receipt_line_id,
            )
        for transfer_id in self.arrivals.pop(day, []):
            t = self.transfers[transfer_id - 1]
            item, dc, qty, unit_cost = t[2], t[4], t[7], t[10]
            self.ledger.receive(
                item, dc, qty, unit_cost, day, "TRANSFER_IN", "transfer_id", transfer_id
            )
            self.transit[item, dc] -= qty
            t[11] = True

    def _produce(self, day: date) -> None:
        month = pd.Period(day, "M")
        wage_factor = float(self.prices.wage_factor[month])
        y_lo, y_hi = self.mfg.yield_rate
        d_lo, d_hi = self.mfg.equipment_delay_days
        for mo in self.prod_orders:
            if mo.status == "IN_PROGRESS" and mo.completion_date == day:
                good = float(
                    max(1, round(mo.planned_qty * float(self.mfg_rng.uniform(y_lo, y_hi))))
                )
                mo.good_qty = good
                mo.scrap_qty = round(mo.planned_qty - good, 3)
                conv = self.conv_cost_2019[mo.item_id] * wage_factor * mo.planned_qty
                unit_cost = (mo.issued_value + conv) / good
                self.ledger.receive(
                    mo.item_id,
                    self.plant,
                    good,
                    unit_cost,
                    day,
                    "PRODUCTION_RECEIPT",
                    "production_order_id",
                    mo.po_id,
                )
                mo.status = "COMPLETED"
                mo.modified = datetime.combine(day, HISTORY_TIMES["PRODUCTION_RECEIPT"])
                self.wip_qty[mo.item_id] -= mo.planned_qty

        for mo in self.prod_orders:
            if mo.status != "PLANNED":
                continue
            if mo.ready_after is not None and day < mo.ready_after:
                continue
            missing_cid = None
            for cid, q_per in self.bom_map[mo.item_id]:
                need_q = round(mo.planned_qty * q_per, 3)
                if self.ledger.qty[cid, self.plant] < need_q - 1e-9:
                    missing_cid = cid
                    break
            if missing_cid is not None:
                if mo.delay_reason is None:
                    mo.delay_reason = "MATERIAL_SHORTAGE"
                    mo.delayed_by_po_line_id = self.last_raw_po_line.get(missing_cid)
                continue
            if not mo.equip_checked:
                mo.equip_checked = True
                if (
                    mo.delay_reason is None
                    and self.mfg_rng.random() < self.mfg.equipment_issue_share
                ):
                    mo.delay_reason = "EQUIPMENT_ISSUE"
                    mo.ready_after = day + timedelta(
                        days=int(self.mfg_rng.integers(d_lo, d_hi + 1))
                    )
                    continue
            issued_total = 0.0
            issue_stamp = datetime.combine(day, HISTORY_TIMES["PRODUCTION_ISSUE"])
            for cid, q_per in self.bom_map[mo.item_id]:
                need_q = round(mo.planned_qty * q_per, 3)
                issue_id = len(self.prod_issues) + 1
                val = self.ledger.issue(
                    cid,
                    self.plant,
                    need_q,
                    day,
                    "PRODUCTION_ISSUE",
                    "production_issue_id",
                    issue_id,
                )
                issued_total += val
                self.prod_issues.append((issue_id, mo.po_id, cid, day, need_q, issue_stamp))
            mo.issued_value = issued_total
            mo.actual_start = day
            mo.delay_days = (day - mo.planned_start).days
            mo.completion_date = day + timedelta(days=self.mfg.production_days)
            mo.status = "IN_PROGRESS"
            mo.modified = issue_stamp

    def _new_orders(self, d: int, day: date) -> None:
        for oi in range(self.day_first[d], self.day_last[d]):
            dc = int(self.order_loc[oi])
            for li in range(self.line_start[oi], self.line_end[oi]):
                rate = self.clearance.get((int(self.line_item[li]), dc))
                if rate is not None:
                    gross = self.line_qty[li] * self.line_price[li]
                    discount = round(gross * rate, 2)
                    self.discounts.append(
                        (int(self.line_id[li]), discount, round(gross - discount, 2))
                    )
            if self.order_outcome[oi] != "OPEN":
                self.status[oi] = str(self.order_outcome[oi])
                continue
            self.ready[oi] = self.shipping.ready_day(day, self.order_mode[oi])
            self.queues[dc].append(oi)
            for li in range(self.line_start[oi], self.line_end[oi]):
                self.waiting[self.line_item[li], dc] += self.line_qty[li]

    def _ship(self, day: date) -> None:
        month = pd.Period(day, "M")
        lo, hi = self.fulfil.late_extra_days
        qty = self.ledger.qty
        for dc in self.dcs:
            remaining = []
            for oi in self.queues[dc]:
                span = range(self.line_start[oi], self.line_end[oi])
                if self.ready[oi] > day or any(
                    qty[self.line_item[li], dc] < self.line_qty[li] - 1e-9 for li in span
                ):
                    remaining.append(oi)
                    continue
                for li in span:
                    item = int(self.line_item[li])
                    self.ledger.issue(
                        item,
                        dc,
                        float(self.line_qty[li]),
                        day,
                        "SALES_SHIPMENT",
                        "order_line_id",
                        int(self.line_id[li]),
                    )
                    self.waiting[item, dc] -= self.line_qty[li]
                mode = self.order_mode[oi]
                minutes = int(self.ship_rng.integers(0, 241))
                late = (
                    int(self.ship_rng.integers(lo, hi + 1))
                    if (self.ship_rng.random() < self.fulfil.normal_late_share)
                    else 0
                )
                actual = (
                    (day - self.order_day[oi]).days
                    + self.shipping.transit_days(mode, self.miles[oi])
                    + late
                )
                freight = self.shipping.freight_cost(
                    [(int(self.line_item[li]), float(self.line_qty[li])) for li in span],
                    mode,
                    self.miles[oi],
                    month,
                )
                stamp = datetime.combine(day, time(14, 0)) + timedelta(minutes=minutes)
                self.shipments.append((oi, dc, stamp, mode, actual, freight))
                self.status[oi] = "SHIPPED"
            self.queues[dc] = remaining

    def _cancel_backorders(self, day: date) -> None:
        """Cancel orders still unshipped more than backorder_cancel_days after the order day.

        Runs after the day's shipping, so with 21 days an order has a last chance to ship on day 22
        and is canceled at the end of that day.
        """
        limit = timedelta(days=self.fulfil.backorder_cancel_days)
        for dc in self.dcs:
            remaining = []
            for oi in self.queues[dc]:
                if day - self.order_day[oi] > limit:
                    self.status[oi] = "CANCELED"
                    for li in range(self.line_start[oi], self.line_end[oi]):
                        self.waiting[self.line_item[li], dc] -= self.line_qty[li]
                else:
                    remaining.append(oi)
            self.queues[dc] = remaining

    def _overdue(self, day: date) -> np.ndarray:
        """Quantity per item and DC held in queued orders already past their ready day."""
        overdue = np.zeros_like(self.waiting)
        for dc in self.dcs:
            for oi in self.queues[dc]:
                if self.ready[oi] <= day:
                    span = slice(self.line_start[oi], self.line_end[oi])
                    np.add.at(overdue[:, dc], self.line_item[span], self.line_qty[span])
        return overdue

    def _replenish(self, day: date) -> None:
        qty = self.ledger.qty
        is_transfer_day = day.weekday() == self.fulfil.transfer_weekday
        short = self._overdue(day) > qty + 1e-9
        for item, loc in self.pairs:
            on_order = self.buyer.on_order(item, loc) + self.transit[item, loc]
            if loc == self.plant and item in self.made:
                on_order += self.wip_qty.get(item, 0.0)
            position = qty[item, loc] + on_order - self.waiting[item, loc]
            rop = self.rop[item, loc]
            if position >= rop and not (position < 0):
                continue
            need = max(self.roq[item, loc], math.ceil(rop - position - 1e-9))
            if need <= 0:
                continue
            if item in self.raw_ids:
                supplier = self.preferred(item, day, plant=True)
                if supplier is not None:
                    self.buyer.place(day, loc, supplier, [(item, float(need))], False)
                    self.last_raw_po_line[item] = self.buyer.lines[-1].po_line_id
            elif loc == self.plant:
                if need >= 1:
                    mo_id = len(self.prod_orders) + 1
                    mo = _ProdOrder(
                        mo_id,
                        f"MO-{day.year}-{mo_id:06d}",
                        item,
                        float(need),
                        day + timedelta(days=1),
                    )
                    self.prod_orders.append(mo)
                    self.wip_qty[item] = self.wip_qty.get(item, 0.0) + float(need)
            elif item in self.made:
                expedite = bool(short[item, loc])
                if is_transfer_day or expedite:
                    self._transfer(
                        item, loc, day, min(need, math.floor(qty[item, self.plant])), expedite
                    )
            else:
                expedite = bool(short[item, loc])
                supplier = self.preferred(item, day)
                if supplier is not None:
                    self.buyer.place(day, loc, supplier, [(item, float(need))], expedite)

    def _transfer(self, item: int, dc: int, day: date, quantity: float, expedite: bool) -> None:
        if quantity < 1:
            return
        transfer_id = len(self.transfers) + 1
        value = self.ledger.issue(
            item, self.plant, float(quantity), day, "TRANSFER_OUT", "transfer_id", transfer_id
        )
        arrive = day + timedelta(days=self.fulfil.plant_transfer_days[self.dc_code[dc]])
        cost = 0.0
        if expedite:
            cost = round(float(self.rng.uniform(*self.fulfil.expedite_cost_rate)) * value, 2)
        self.transfers.append(
            [
                transfer_id,
                f"TR-{day.year}-{transfer_id:06d}",
                item,
                self.plant,
                dc,
                day,
                arrive,
                float(quantity),
                expedite,
                cost,
                value / quantity,
                False,
            ]
        )
        self.arrivals.setdefault(arrive, []).append(transfer_id)
        self.transit[item, dc] += quantity

    def _result(self) -> SimResult:
        statuses = []
        for oi in range(len(self.order_ids)):
            status = self.status.get(oi)
            if status == "SHIPPED":
                status = "COMPLETE" if self.order_segment[oi] == "CONSUMER" else "CLOSED"
            elif status is None:
                status = OPEN_STATUSES[int(self.rng.integers(len(OPEN_STATUSES)))]
            statuses.append(status)
        order_status = pd.Series(statuses, index=pd.Index(self.order_ids, name="order_id"))

        ship = pd.DataFrame(
            {
                "shipment_id": range(1, len(self.shipments) + 1),
                "order_id": [self.order_ids[s[0]] for s in self.shipments],
                "ship_from_location_id": [s[1] for s in self.shipments],
                "ship_datetime": [s[2] for s in self.shipments],
                "ship_mode": [s[3] for s in self.shipments],
                "scheduled_ship_days": [
                    self.settings.demand.promised_days[s[3]] for s in self.shipments
                ],
                "actual_ship_days": [s[4] for s in self.shipments],
                "delivery_status": [self.shipping.status(s[3], s[4]) for s in self.shipments],
                "freight_cost": [s[5] for s in self.shipments],
            }
        )
        ship = _std(
            ship,
            "OMS",
            [f"{self.order_number[s[0]]}-SH" for s in self.shipments],
            ship["ship_datetime"],
            ship["ship_datetime"],
        )

        tr_cols = [
            "transfer_id",
            "transfer_number",
            "item_id",
            "from_location_id",
            "to_location_id",
            "ship_date",
            "receipt_date",
            "quantity",
            "is_expedited",
            "expedite_cost",
        ]
        tr = pd.DataFrame([t[:10] for t in self.transfers], columns=tr_cols)
        arrived = [t[11] for t in self.transfers]
        tr["receipt_date"] = [t[6] if t[11] else None for t in self.transfers]
        created = [datetime.combine(t[5], TRANSFER_TIME) for t in self.transfers]
        modified = [
            datetime.combine(t[6], time(10, 0)) if a else c
            for t, a, c in zip(self.transfers, arrived, created, strict=True)
        ]
        tr = _std(tr, "PWS", tr["transfer_number"], created, modified)

        mo_df = pd.DataFrame(
            [
                (
                    m.po_id,
                    m.number,
                    m.item_id,
                    self.plant,
                    m.planned_qty,
                    m.planned_start,
                    m.actual_start,
                    m.completion_date if m.status == "COMPLETED" else None,
                    m.good_qty,
                    m.scrap_qty,
                    m.status,
                    m.delay_days,
                    m.delay_reason,
                    m.delayed_by_po_line_id,
                )
                for m in self.prod_orders
            ],
            columns=[
                "production_order_id",
                "production_order_number",
                "item_id",
                "location_id",
                "planned_quantity",
                "planned_start_date",
                "actual_start_date",
                "completion_date",
                "good_quantity",
                "scrap_quantity",
                "status",
                "delay_days",
                "delay_reason_code",
                "delayed_by_po_line_id",
            ],
        )
        mo_df["delayed_by_po_line_id"] = mo_df["delayed_by_po_line_id"].astype("Int64")
        mo_created = [datetime.combine(m.planned_start, MO_TIME) for m in self.prod_orders]
        mo_mod = [m.modified or c for m, c in zip(self.prod_orders, mo_created, strict=True)]
        mo_df = _std(mo_df, "PWS", [m.number for m in self.prod_orders], mo_created, mo_mod)

        pi_df = pd.DataFrame(
            [r[:5] for r in self.prod_issues],
            columns=[
                "production_issue_id",
                "production_order_id",
                "component_item_id",
                "issue_date",
                "issued_quantity",
            ],
        )
        pi_ids = [f"PI-{r[0]:07d}" for r in self.prod_issues]
        pi_stamps = [r[5] for r in self.prod_issues]
        pi_df = _std(pi_df, "PWS", pi_ids, pi_stamps, pi_stamps)

        tx = self.ledger.to_frame()
        stamps = [
            datetime.combine(d, HISTORY_TIMES[k])
            for d, k in zip(tx["transaction_date"], tx["transaction_type"], strict=True)
        ]
        tx = _std(tx, "PWS", [f"IT-{i:09d}" for i in tx["transaction_id"]], stamps, stamps)

        code_of_item = {v: k for k, v in self.master.item_index.items()}
        pol = pd.DataFrame(
            {
                "item_id": [i for i, _ in self.policy_pairs],
                "location_id": [loc for _, loc in self.policy_pairs],
                "reorder_point": [
                    round(float(self.rop[i, loc]), 3) for i, loc in self.policy_pairs
                ],
                "reorder_quantity": [float(self.roq[i, loc]) for i, loc in self.policy_pairs],
            }
        )
        stamp = datetime.combine(self.policy_day, time(0, 0))
        pol = _std(
            pol,
            "PWS",
            [f"{code_of_item[i]}-{self.dc_code[loc]}" for i, loc in self.policy_pairs],
            [stamp] * len(pol),
            [stamp] * len(pol),
        )

        tables = {
            "sales.shipment": ship,
            "inv.stock_transfer": tr,
            "inv.inventory_transaction": tx,
            "inv.item_location_policy": pol,
            "mfg.production_order": mo_df,
            "mfg.production_issue": pi_df,
        }
        tables |= self.buyer.frames()
        discount = pd.DataFrame(
            self.discounts, columns=["order_line_id", "discount_amount", "net_amount"]
        )
        return SimResult(tables, order_status, discount)


def simulate(settings, master, prices, demand, streams) -> SimResult:
    """Run every day of the profile in order."""
    return _Engine(settings, master, prices, demand, streams).run()
