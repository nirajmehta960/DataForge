def test_every_state_has_one_serving_dc(master):
    area = master.tables["ref.service_area"]
    assert len(area) == 51
    assert set(area["location_id"]) <= {2, 3, 4, 5}


def test_california_is_served_by_dc_west(master):
    assert master.dc_for_state["CA"] == master.location_index["DC_WEST"]


def test_item_table_holds_products_and_raw_materials(master):
    items = master.tables["ref.item"]
    assert len(items) == 104
    assert items.loc[items["item_type"].eq("RAW_MATERIAL"), "list_price"].isna().all()


def test_every_table_has_the_schema_columns(master):
    from dfgen.schema import TABLES

    for name, df in master.tables.items():
        assert list(df.columns) == TABLES[name].names, name


def test_history_has_one_row_per_item_and_month(master):
    months = 24
    assert len(master.history["ref.item"]) == 92 * months


def test_item_price_history_versions_are_contiguous_and_end_at_current_price(master):
    import pandas as pd

    h = master.tables["ref.item_price_history"]
    items = master.tables["ref.item"].set_index("item_id")
    sellable = items.index[items["item_type"].ne("RAW_MATERIAL")]
    assert set(h["item_id"]) == set(sellable)
    for _, v in h.groupby("item_id"):
        v = v.sort_values("effective_from")
        assert v["effective_from"].iloc[0] == pd.Timestamp("2009-12-31")
        assert v["effective_to"].iloc[-1] == pd.Timestamp("9999-12-31")
        gaps = v["effective_from"].iloc[1:].to_numpy() - v["effective_to"].iloc[:-1].to_numpy()
        assert (gaps == pd.Timedelta(days=1)).all()
        assert (v["list_price"].diff().iloc[1:] != 0).all()
    current = h[h["effective_to"].eq(pd.Timestamp("9999-12-31"))].set_index("item_id")
    assert (current["list_price"] == items.loc[current.index, "list_price"]).all()


def test_item_price_history_collapses_unchanged_months():
    import pandas as pd

    from dfgen.master import item_price_history

    monthly = pd.DataFrame(
        {
            "item_code": ["A"] * 4,
            "month": ["2010-01", "2010-02", "2010-03", "2010-04"],
            "list_price": [10.0, 10.0, 12.0, 12.0],
        }
    )
    h = item_price_history(monthly, {"A": 7})
    assert h["effective_from"].tolist() == [pd.Timestamp("2009-12-31"), pd.Timestamp("2010-03-01")]
    assert h["effective_to"].tolist() == [pd.Timestamp("2010-02-28"), pd.Timestamp("9999-12-31")]
    assert h["list_price"].tolist() == [10.0, 12.0]
    assert h["item_id"].tolist() == [7, 7]


def test_preferred_supplier_rows_only_name_existing_suppliers(master):
    suppliers = set(master.tables["proc.supplier"]["supplier_id"])
    assert set(master.preferred["supplier_id"]) <= suppliers
    assert set(master.preferred["location_kind"]) == {"DC", "PLANT"}
