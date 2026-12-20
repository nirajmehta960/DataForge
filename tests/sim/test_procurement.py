from datetime import date, timedelta

import pytest

from dfgen.rng import Streams
from dfgen.sim.procurement import Purchasing


def _dc_rows(master):
    return master.preferred[master.preferred["location_kind"].eq("DC")]


@pytest.fixture
def purchasing(small_settings, master, price_book):
    return Purchasing(small_settings, master, price_book, Streams(1).get("sim.procurement"))


@pytest.fixture(scope="module")
def purchasing_run(small_settings, master, price_book):
    buyer = Purchasing(small_settings, master, price_book, Streams(1).get("sim.procurement"))
    rows = _dc_rows(master).head(20)
    start = date(2010, 1, 1)
    for k in range(200):
        row = rows.iloc[k % len(rows)]
        buyer.place(
            start + timedelta(days=k), 2, int(row.supplier_id), [(int(row.item_id), 50.0)], False
        )
    day = start
    while day <= date(2011, 12, 31):
        buyer.receive(day, buyer.due(day))
        day += timedelta(days=1)
    return buyer.frames()


def test_lines_for_one_supplier_and_day_share_one_order(purchasing, master):
    row = _dc_rows(master).iloc[0]
    day = date(2010, 1, 6)
    first = purchasing.place(day, 2, int(row.supplier_id), [(int(row.item_id), 10.0)], False)
    second = purchasing.place(day, 2, int(row.supplier_id), [(int(row.item_id), 5.0)], False)
    assert first == second


def test_every_ordered_unit_is_received_rejected_or_canceled(purchasing_run):
    lines = purchasing_run["proc.purchase_order_line"]
    received = (
        purchasing_run["proc.goods_receipt_line"].groupby("po_line_id")["received_quantity"].sum()
    )
    settled = (
        received.reindex(lines["po_line_id"]).fillna(0).to_numpy()
        + lines["canceled_quantity"].to_numpy()
    )
    assert (abs(settled - lines["ordered_quantity"].to_numpy()) < 1e-6).all()


def test_accepted_plus_rejected_equals_received(purchasing_run):
    r = purchasing_run["proc.goods_receipt_line"]
    assert (
        (r["accepted_quantity"] + r["rejected_quantity"] - r["received_quantity"]).abs() < 1e-9
    ).all()


def test_receipt_never_precedes_the_order(purchasing_run):
    po = purchasing_run["proc.purchase_order"].set_index("po_id")
    gr = purchasing_run["proc.goods_receipt"]
    assert (gr["receipt_date"].to_numpy() >= po.loc[gr["po_id"], "po_date"].to_numpy()).all()


def test_cancel_open_lines_leaves_goods_in_transit(small_settings, master, price_book):
    buyer = Purchasing(small_settings, master, price_book, Streams(2).get("sim.procurement"))
    row = _dc_rows(master).iloc[0]
    buyer.place(date(2010, 3, 1), 2, int(row.supplier_id), [(int(row.item_id), 40.0)], False)
    buyer.cancel_open_lines(date(2010, 3, 2), {int(row.item_id)}, date(2010, 3, 2))
    lines = buyer.frames()["proc.purchase_order_line"]
    assert lines["canceled_quantity"].iloc[0] == 40.0
    assert buyer.frames()["proc.purchase_order"]["status"].iloc[0] == "CANCELED"
    assert buyer.on_order(int(row.item_id), 2) == 0


def test_some_lines_arrive_in_two_deliveries(purchasing_run):
    counts = purchasing_run["proc.goods_receipt_line"].groupby("po_line_id").size()
    share = (counts >= 2).mean()
    assert 0.03 < share < 0.30
