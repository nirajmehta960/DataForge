from datetime import date

import pytest

from dfgen.sim.ledger import StockLedger

D = date(2010, 1, 2)


def test_receipts_recalculate_the_average_cost():
    ledger = StockLedger(n_items=1, n_locations=1)
    ledger.receive(1, 1, 10, 5.0, D, "OPENING_BALANCE", None, None)
    ledger.receive(1, 1, 10, 7.0, D, "PURCHASE_RECEIPT", "receipt_line_id", 1)
    assert ledger.average_cost(1, 1) == pytest.approx(6.0)


def test_issue_uses_the_current_average_and_is_negative():
    ledger = StockLedger(1, 1)
    ledger.receive(1, 1, 10, 6.0, D, "OPENING_BALANCE", None, None)
    value = ledger.issue(1, 1, 4, D, "SALES_SHIPMENT", "order_line_id", 9)
    row = ledger.to_frame().iloc[-1]
    assert value == pytest.approx(24.0)
    assert row["quantity"] == -4 and row["value"] == pytest.approx(-24.0)
    assert row["order_line_id"] == 9 and row["average_cost_after"] == pytest.approx(6.0)


def test_issue_beyond_stock_is_refused():
    ledger = StockLedger(1, 1)
    with pytest.raises(ValueError, match="negative"):
        ledger.issue(1, 1, 1, D, "SALES_SHIPMENT", "order_line_id", 1)


def test_emptying_a_site_clears_the_value():
    ledger = StockLedger(1, 1)
    ledger.receive(1, 1, 3, 1.0 / 3.0, D, "OPENING_BALANCE", None, None)
    ledger.issue(1, 1, 3, D, "SALES_SHIPMENT", "order_line_id", 1)
    assert ledger.on_hand(1, 1) == 0
    assert ledger.to_frame().iloc[-1]["average_cost_after"] == 0


def test_values_post_in_cents_so_movements_sum_to_the_stock_value():
    ledger = StockLedger(1, 1)
    ledger.receive(1, 1, 1000, 28.1937, D, "OPENING_BALANCE", None, None)
    for n in range(999):
        ledger.issue(1, 1, 1, D, "SALES_SHIPMENT", "order_line_id", n)
    values = ledger.to_frame()["value"]
    assert (values.round(2) == values).all()
    assert abs(values.sum() - ledger.val[1, 1]) < 1e-6
    ledger.issue(1, 1, 1, D, "SALES_SHIPMENT", "order_line_id", 999)
    assert abs(ledger.to_frame()["value"].sum()) < 1e-6
