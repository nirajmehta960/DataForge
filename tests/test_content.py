def test_catalogue_has_92_products_in_12_categories(content):
    assert len(content.catalogue) == 92
    assert content.catalogue["category_name"].nunique() == 12


def test_every_category_of_the_catalogue_is_known(content):
    assert set(content.catalogue["category_name"]) <= set(content.categories["category_name"])


def test_states_cover_50_states_and_dc(content):
    assert len(content.state) == 51
    assert set(content.us_city["state_code"]) == set(content.state["state_code"])


def test_zip_codes_keep_leading_zeros(content):
    assert content.us_city["postal_code"].str.len().eq(5).all()


def test_seasonality_rows_average_one(content):
    months = [f"m{m:02d}" for m in range(1, 13)]
    assert content.seasonality[months].mean(axis=1).round(2).eq(1.0).all()


def test_segment_mix_columns_sum_to_one(content):
    sums = content.segment_category_mix[["CONSUMER", "BUSINESS", "INSTITUTION"]].sum()
    assert sums.round(6).eq(1.0).all()


def test_every_bought_product_has_a_preferred_supplier_on_every_day(content):
    bought = content.catalogue.loc[content.catalogue["make_buy_flag"].eq("BUY"), "item_code"]
    rows = content.supplier_items
    for day in ["2010-01-01", "2015-06-30", "2019-12-31"]:
        open_rows = rows[
            (rows["preferred_from"] <= day) & (rows["preferred_to"].fillna("9999") >= day)
        ]
        assert set(bought) <= set(open_rows["item_code"]), day


def test_every_made_product_has_three_to_six_components(content):
    made = content.catalogue.loc[content.catalogue["make_buy_flag"].eq("MAKE"), "item_code"]
    counts = content.bom.groupby("finished_item_code").size().reindex(made).fillna(0)
    assert counts.between(3, 6).all()
