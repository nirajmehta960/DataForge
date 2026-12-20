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


def test_preferred_supplier_rows_only_name_existing_suppliers(master):
    suppliers = set(master.tables["proc.supplier"]["supplier_id"])
    assert set(master.preferred["supplier_id"]) <= suppliers
    assert set(master.preferred["location_kind"]) == {"DC", "PLANT"}
