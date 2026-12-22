import pandas as pd


def test_stock_never_goes_negative(result):
    tx = result.tables["inv.inventory_transaction"].sort_values("transaction_id")
    running = tx.groupby(["item_id", "location_id"])["quantity"].cumsum()
    assert running.min() > -1e-6


def test_canceled_and_fraud_orders_never_ship(result, demand):
    blocked = demand.orders.loc[demand.orders["outcome"].ne("OPEN"), "order_id"]
    assert not result.tables["sales.shipment"]["order_id"].isin(blocked).any()


def test_every_shipped_line_has_one_shipment_movement(result, demand):
    shipped = demand.lines[
        demand.lines["order_id"].isin(result.tables["sales.shipment"]["order_id"])
    ]
    moves = result.tables["inv.inventory_transaction"]
    sales = moves[moves["transaction_type"].eq("SALES_SHIPMENT")]
    assert sorted(sales["order_line_id"]) == sorted(shipped["order_line_id"])


def test_backorders_cancel_after_21_days(result, demand):
    canceled = result.order_status[result.order_status.eq("CANCELED")].index
    shipped = set(result.tables["sales.shipment"]["order_id"])
    assert not shipped.intersection(canceled)


def test_backorders_cancel_only_once_open_more_than_21_days(small_settings, result, demand):
    from dfgen.pipeline import sales_tables

    orders = sales_tables(small_settings, demand, result)["sales.sales_order"]
    backorders = orders[
        orders["order_status"].eq("CANCELED")
        & orders["order_id"].map(demand.orders.set_index("order_id")["outcome"]).eq("OPEN")
    ]
    assert len(backorders) > 0
    waited = (backorders["modified_at"] - backorders["order_datetime"]).dt.days
    limit = small_settings.fulfilment.backorder_cancel_days
    assert waited.eq(limit + 1).all()

    sh = result.tables["sales.shipment"].set_index("order_id")["ship_datetime"]
    days_open = (
        pd.to_datetime(sh).dt.normalize()
        - orders.set_index("order_id")["order_datetime"].reindex(sh.index).dt.normalize()
    ).dt.days
    assert days_open.max() <= limit + 1


def test_late_share_is_near_the_normal_rate(result):
    late = result.tables["sales.shipment"]["delivery_status"].eq("LATE").mean()
    assert 0.04 < late < 0.20


def test_simulation_is_deterministic(result, result_again):
    a = result.tables["inv.inventory_transaction"]
    b = result_again.tables["inv.inventory_transaction"]
    assert a.equals(b)


def test_most_open_orders_ship(result, demand):
    open_orders = demand.orders.loc[demand.orders["outcome"].eq("OPEN"), "order_id"]
    shipped = result.tables["sales.shipment"]["order_id"].isin(open_orders).sum()
    assert shipped / len(open_orders) > 0.80


def test_production_orders_consume_bom_and_produce_goods(result):
    mo = result.tables["mfg.production_order"]
    pi = result.tables["mfg.production_issue"]
    assert len(mo) > 0 and len(pi) > 0
    done = mo[mo["status"].eq("COMPLETED")]
    assert len(done) > 0
    assert (
        (done["good_quantity"] + done["scrap_quantity"] - done["planned_quantity"]).abs() < 1e-6
    ).all()


def test_opening_balances_are_dated_the_day_before_the_run(result, small_settings):
    from datetime import timedelta

    tx = result.tables["inv.inventory_transaction"]
    opening = tx[tx["transaction_type"].eq("OPENING_BALANCE")]
    assert len(opening) > 0
    day_before = small_settings.profile.start_date - timedelta(days=1)
    assert set(opening["transaction_date"]) == {day_before}


def test_transfers_move_made_products_from_the_plant(result):
    transfers = result.tables["inv.stock_transfer"]
    assert len(transfers) > 0
    assert transfers["from_location_id"].eq(1).all()


def test_few_purchase_orders_are_expedited(result):
    # Small-profile bound; the full profile expedites about 9 percent.
    pos = result.tables["proc.purchase_order"]
    assert pos["is_expedited"].mean() <= 0.40


def test_transfers_leave_on_the_transfer_weekday_unless_expedited(result, small_settings):
    transfers = result.tables["inv.stock_transfer"]
    weekday = small_settings.fulfilment.transfer_weekday
    off_day = transfers[[d.weekday() != weekday for d in transfers["ship_date"]]]
    assert off_day["is_expedited"].all()
    assert len(off_day) / len(transfers) <= 0.50
