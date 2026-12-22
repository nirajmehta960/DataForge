import shutil
from pathlib import Path

import pandas as pd
import pytest
import yaml

from dfgen.pipeline import run

ROOT = Path(__file__).parents[2]
CONFIG = ROOT / "config"


@pytest.fixture(scope="module")
def run_dir(tmp_path_factory):
    out = tmp_path_factory.mktemp("run")
    run(CONFIG, out, "small", 5)
    return out


@pytest.fixture(scope="module")
def issue_log(run_dir):
    return pd.read_csv(run_dir / "processed" / "dq_issue_log.csv", dtype=str)


def test_every_logged_record_exists_in_its_file(run_dir, issue_log):
    cells = issue_log[issue_log["record_id"].ne("*")]
    for row in cells.groupby("issue_code").head(5).itertuples():
        files = (run_dir / "raw" / "extracts").rglob(f"{row.file_stem}*.csv")
        text = "".join(f.read_text(encoding="latin-1") for f in files)
        assert str(row.record_id) in text, row.issue_code


def test_price_typos_are_near_the_configured_rate(run_dir, issue_log, small_settings):
    lines = len(pd.read_csv(run_dir / "processed" / "truth" / "sales.sales_order_line.csv"))
    planted = issue_log["issue_code"].eq("DQ08").sum()
    expected = lines * small_settings.dirty["DQ08"].rate
    assert abs(planted - expected) <= max(5, 0.5 * expected)


def test_order_management_files_are_latin1_with_us_dates(run_dir):
    path = run_dir / "raw" / "extracts" / "order_management" / "sales_order.csv"
    rows = path.read_bytes().decode("latin-1").splitlines()[1:]
    us_dates = sum(1 for r in rows if r.split(",")[3][2:3] == "/")
    assert us_dates / len(rows) > 0.9


def test_switching_an_issue_off_plants_none(tmp_path):
    config = tmp_path / "config"
    shutil.copytree(CONFIG, config)
    dirty = yaml.safe_load((config / "dirty_data.yaml").read_text())
    dirty["DQ04"]["enabled"] = False
    (config / "dirty_data.yaml").write_text(yaml.safe_dump(dirty))
    run(config, tmp_path / "out", "small", 5)
    log = pd.read_csv(tmp_path / "out" / "processed" / "dq_issue_log.csv", dtype=str)
    assert not log["issue_code"].eq("DQ04").any()


def test_extracts_carry_no_surrogate_keys(run_dir):
    for path in (run_dir / "raw" / "extracts").rglob("*.csv"):
        header = path.read_text(encoding="latin-1").splitlines()[0].split(",")
        assert not [c for c in header if c.endswith("_id") and not c.endswith("record_id")], (
            path.name
        )


def test_near_duplicate_customers_get_codes_from_c9000000(issue_log):
    dq16 = issue_log[issue_log["issue_code"].eq("DQ16") & issue_log["file_stem"].eq("customer")]
    assert len(dq16) > 0
    assert dq16["dirty_value"].str.startswith("C9").all()


def test_item_name_differences_hit_about_ten_percent_of_items(issue_log):
    items = issue_log.loc[issue_log["issue_code"].eq("DQ17"), "record_id"].nunique()
    assert 4 <= items <= 18


def test_quantities_keep_three_decimals():
    from dfgen.extracts.mapping import qty

    values = pd.Series([1792.249, 1_000_000.0, 12.0, 0.125, None])
    assert qty(values).tolist() == ["1792.249", "1000000", "12", "0.125", ""]


def test_no_cell_carries_two_logged_issues(issue_log):
    cells = issue_log[issue_log["column"].notna() & issue_log["column"].ne("file_month")]
    assert not cells.duplicated(["file_stem", "record_id", "column"]).any()


def test_duplicate_rows_are_identical_copies(run_dir):
    for system, stem, encoding in [
        ("order_management", "sales_order_line", "latin-1"),
        ("purchasing_warehouse", "inventory_transaction", "utf-8"),
        ("accounting", "supplier_invoice_line", "utf-8"),
    ]:
        path = run_dir / "raw" / "extracts" / system / f"{stem}.csv"
        df = pd.read_csv(path, dtype=str, encoding=encoding)
        dupes = df[df["record_id"].duplicated(keep=False)]
        assert len(dupes) > 0
        assert len(dupes.drop_duplicates()) == dupes["record_id"].nunique()


def test_accounting_extracts_format_currency_and_dates(run_dir):
    path = run_dir / "raw" / "extracts" / "accounting" / "customer_invoice.csv"
    df = pd.read_csv(path, dtype=str)
    assert df["amount"].str.startswith("$").all()
    assert df["invoice_date"].str.match(r"^\d{2}-[A-Z][a-z]{2}-\d{4}$").all()


def test_formatted_amounts_are_logged_once_per_column(issue_log):
    dq07 = issue_log[issue_log["issue_code"].eq("DQ07")]
    assert dq07["record_id"].eq("*").all()
    assert set(zip(dq07["file_stem"], dq07["column"], strict=True)) == {
        ("supplier_invoice_line", "unit_price"),
        ("supplier_invoice_line", "line_amount"),
        ("supplier_payment", "amount"),
        ("customer_invoice", "amount"),
        ("customer_receipt", "amount"),
        ("budget", "budget_amount"),
        ("operating_expense", "amount"),
    }
    assert dq07["dirty_value"].str.match(r"^\$[\d,]+\.\d{2}$").all()
    assert not dq07["original_value"].str.contains(r"[$,]").any()


def _amount_frames():
    from dfgen.extracts.issues import ACCT_AMOUNTS

    values = ["1234.5", "12.00", "", "1000000.00"]
    return {
        key: pd.DataFrame(
            {"record_id": [f"R{i}" for i in range(len(values))]} | {c: values for c in cols}
        )
        for key, cols in ACCT_AMOUNTS.items()
    }


def test_formatted_amounts_below_full_rate_are_logged_per_cell():
    import numpy as np

    from dfgen.extracts.issues import plant_dq07

    frames, log = _amount_frames(), []
    plant_dq07(frames, 0.5, np.random.default_rng(1), log)
    df = frames["accounting/customer_invoice"]
    formatted = df["amount"].str.startswith("$")
    logged = {e["record_id"] for e in log if e["file_stem"] == "customer_invoice"}
    assert 0 < formatted.sum() < 3
    assert logged == set(df.loc[formatted, "record_id"])
    assert df.loc[df["record_id"].eq("R2"), "amount"].item() == ""


def test_formatted_amounts_at_full_rate_draw_no_random_numbers():
    import numpy as np

    from dfgen.extracts.issues import plant_dq07

    frames, log, rng = _amount_frames(), [], np.random.default_rng(1)
    state = rng.bit_generator.state
    plant_dq07(frames, 1.0, rng, log)
    assert rng.bit_generator.state == state
    assert frames["accounting/budget"]["budget_amount"].tolist() == [
        "$1,234.50",
        "$12.00",
        "",
        "$1,000,000.00",
    ]
    assert len(log) == 7


def test_snapshot_and_batch_month_columns_present(run_dir):
    pws = run_dir / "raw" / "extracts" / "purchasing_warehouse"
    oms = run_dir / "raw" / "extracts" / "order_management"
    for name in ("item.csv", "supplier.csv", "supplier_item.csv"):
        cols = pd.read_csv(pws / name, nrows=0).columns
        assert "snapshot_month" in cols
    assert "batch_month" in pd.read_csv(oms / "sales_order_line.csv", nrows=0).columns
    assert "batch_month" in pd.read_csv(pws / "inventory_transaction.csv", nrows=0).columns
