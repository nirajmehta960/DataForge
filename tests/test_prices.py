import pandas as pd


def test_anchor_year_keeps_the_2019_list_price(price_book, content):
    item = content.catalogue.iloc[0]
    got = price_book.list_price.loc[item["item_code"], pd.Period("2019-07", "M")]
    assert abs(got - item["list_price_2019"]) < 1.5


def test_list_price_changes_only_in_january_and_july(price_book):
    row = price_book.list_price.iloc[0]
    changes = row[row.diff().fillna(0) != 0].index
    assert all(m.month in (1, 7) for m in changes)


def test_synthetic_drift_raises_prices_over_the_decade(price_book, content):
    rm = content.raw_materials
    steel = rm.loc[rm["item_name"].eq("Steel bar"), "item_code"].iloc[0]
    rows = price_book.supplier_price.xs(steel, level="item_code")
    assert rows.iloc[0][pd.Period("2019-12", "M")] > rows.iloc[0][pd.Period("2010-01", "M")]


def test_drift_series_2019_average_equals_one():
    from dfgen.prices import drift_series
    from dfgen.rng import Streams

    s = drift_series(0.025, noise=0.015, rng=Streams(7).get("prices"))
    assert abs(s[s.index.year == 2019].mean() - 1.0) < 1e-12
    assert s[pd.Period("2019-12", "M")] > s[pd.Period("2009-01", "M")]
