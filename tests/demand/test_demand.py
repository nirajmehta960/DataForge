def test_volume_is_close_to_the_configured_base(demand):
    month = demand.orders.set_index("order_id")["order_datetime"].dt.to_period("M")
    per_month = demand.lines["order_id"].map(month).value_counts()
    assert 400 < per_month.mean() < 650


def test_segments_follow_configured_shares(demand):
    shares = demand.orders["segment"].value_counts(normalize=True)
    assert abs(shares["CONSUMER"] - 0.60) < 0.04


def test_fraud_is_consumer_only(demand):
    fraud = demand.orders[demand.orders["outcome"].eq("SUSPECTED_FRAUD")]
    assert fraud["segment"].eq("CONSUMER").all()


def test_net_amount_is_price_times_quantity_minus_discount(demand):
    lines = demand.lines
    expected = (lines["quantity"] * lines["unit_price"] - lines["discount_amount"]).round(2)
    assert (lines["net_amount"] - expected).abs().max() < 0.005


def test_same_seed_gives_identical_demand(demand, demand_again):
    assert demand.lines.equals(demand_again.lines)


def test_order_ids_follow_order_time_within_a_day(demand):
    orders = demand.orders.sort_values("order_id")
    by_day = orders.groupby(orders["order_datetime"].dt.date)["order_datetime"]
    assert by_day.apply(lambda s: s.is_monotonic_increasing).all()
