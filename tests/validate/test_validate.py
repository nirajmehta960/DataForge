import pandas as pd
import pytest

from dfgen.schema import TABLES
from dfgen.validate.framework import overall

STD = ["PWS", "IT", "2010-01-01 00:00:00", "2010-01-01 00:00:00"]


@pytest.fixture
def tmp_run_with_negative_stock(tmp_path):
    truth = tmp_path / "processed" / "truth"
    truth.mkdir(parents=True)
    for name, table in TABLES.items():
        pd.DataFrame(columns=table.names).to_csv(truth / f"{name}.csv", index=False)
    rows = [
        [
            1,
            1,
            2,
            "2010-01-01",
            "OPENING_BALANCE",
            1,
            5.0,
            5.0,
            5.0,
            None,
            None,
            None,
            None,
            None,
            *STD,
        ],
        [
            2,
            1,
            2,
            "2010-01-02",
            "SALES_SHIPMENT",
            -2,
            5.0,
            -10.0,
            5.0,
            None,
            None,
            None,
            None,
            1,
            *STD,
        ],
    ]
    columns = TABLES["inv.inventory_transaction"].names
    pd.DataFrame(rows, columns=columns).to_csv(truth / "inv.inventory_transaction.csv", index=False)
    return tmp_path


def r(severity, passed, skipped=False):
    return {"severity": severity, "passed": passed, "skipped": skipped}


def test_critical_failure_halts():
    assert overall([r("CRITICAL", False), r("WARNING", True)]) == "HALT"


def test_warning_failure_alerts():
    assert overall([r("CRITICAL", True), r("WARNING", False)]) == "ALERT"


def test_skipped_checks_do_not_fail_the_run():
    assert overall([r("INFO", False, skipped=True)]) == "CONTINUE"


def test_negative_stock_is_caught(tmp_run_with_negative_stock, small_settings):
    from dfgen.validate import run_validation

    report = run_validation(tmp_run_with_negative_stock, small_settings)
    failed = {c["name"] for c in report["checks"] if not c["passed"]}
    assert "no_negative_stock" in failed and report["result"] == "HALT"


def _write_finance_run(tmp_path, segment, receipt_date):
    truth = tmp_path / "processed" / "truth"
    truth.mkdir(parents=True)
    for name, table in TABLES.items():
        pd.DataFrame(columns=table.names).to_csv(truth / f"{name}.csv", index=False)
    rows = {
        "sales.customer": [[1, "C1", segment, "Austin", "TX", "73301", *STD]],
        "sales.sales_order": [[1, "SO-1", 1, "2010-01-05 10:00:00", "COMPLETE", "DEBIT", *STD]],
        "sales.shipment": [
            [1, 1, 1, "2010-01-08 10:00:00", "STANDARD", 4, 4, "ON_TIME", 5.0, *STD]
        ],
        "fin.customer_invoice": [[1, "CI-1", 1, "2010-01-08", "2010-02-07", 100.0, *STD]],
        "fin.customer_receipt": [[1, 1, receipt_date, 100.0, *STD]],
    }
    for name, data in rows.items():
        pd.DataFrame(data, columns=TABLES[name].names).to_csv(truth / f"{name}.csv", index=False)
    return tmp_path


@pytest.mark.parametrize(
    ("segment", "receipt_date", "ok"),
    [
        ("CONSUMER", "2010-01-05", True),  # rule (m): pays at order, before the invoice
        ("CONSUMER", "2010-01-08", False),  # consumer not paid on the order date
        ("BUSINESS", "2010-02-07", True),  # pays on terms
        ("BUSINESS", "2010-01-05", False),  # credit customer paid before being invoiced
    ],
)
def test_finance_dates_follow_payment_rule(tmp_path, small_settings, segment, receipt_date, ok):
    from dfgen.validate.checks import finance_dates

    run = _write_finance_run(tmp_path, segment, receipt_date)
    truth_dir = run / "processed" / "truth"
    truth = {
        n: pd.read_csv(truth_dir / f"{n}.csv", dtype=str, keep_default_na=False) for n in TABLES
    }
    outcome = finance_dates({"truth": truth, "settings": small_settings})
    assert outcome.passed is ok, outcome.detail


@pytest.fixture(scope="module")
def small_truth(tmp_path_factory):
    from pathlib import Path

    from dfgen.pipeline import run

    out = tmp_path_factory.mktemp("run")
    run(Path(__file__).parents[2] / "config", out, "small", 5)
    truth_dir = out / "processed" / "truth"
    return {
        n: pd.read_csv(truth_dir / f"{n}.csv", dtype=str, keep_default_na=False) for n in TABLES
    }


def _ctx(truth, small_settings, **changes):
    return {"truth": {**truth, **changes}, "settings": small_settings}


def test_movement_and_arithmetic_checks_pass_on_a_clean_run(small_truth, small_settings):
    from dfgen.validate.checks import (
        document_arithmetic,
        movements_match_documents,
        supplier_payment_reconciliation,
    )

    for check in (movements_match_documents, document_arithmetic, supplier_payment_reconciliation):
        outcome = check(_ctx(small_truth, small_settings))
        assert outcome.passed, outcome.detail


@pytest.mark.parametrize("kind", ["SALES_SHIPMENT", "PURCHASE_RECEIPT", "PRODUCTION_ISSUE"])
@pytest.mark.parametrize("damage", ["missing", "doubled", "quantity"])
def test_movements_match_documents_catches_damage(small_truth, small_settings, kind, damage):
    from dfgen.validate.checks import movements_match_documents

    tx = small_truth["inv.inventory_transaction"]
    rows = tx.index[tx["transaction_type"].eq(kind)]
    assert len(rows), kind
    row = rows[len(rows) // 2]
    if damage == "missing":
        tx = tx.drop(index=row)
    elif damage == "doubled":
        tx = pd.concat([tx, tx.loc[[row]]], ignore_index=True)
    else:
        tx = tx.copy()
        tx.loc[row, "quantity"] = str(float(tx.loc[row, "quantity"]) * 2)
    outcome = movements_match_documents(
        _ctx(small_truth, small_settings, **{"inv.inventory_transaction": tx})
    )
    assert not outcome.passed
    assert f"{'doubled' if damage == 'doubled' else damage} 1" in outcome.detail, outcome.detail


@pytest.mark.parametrize(
    ("table", "column", "value"),
    [
        ("sales.sales_order_line", "net_amount", "99999.99"),
        ("fin.supplier_invoice_line", "line_amount", "0.01"),
        ("fin.customer_receipt", "amount", "0.01"),
    ],
)
def test_document_arithmetic_catches_a_wrong_amount(
    small_truth, small_settings, table, column, value
):
    from dfgen.validate.checks import document_arithmetic

    df = small_truth[table].copy()
    assert len(df), table
    df.loc[df.index[0], column] = value
    outcome = document_arithmetic(_ctx(small_truth, small_settings, **{table: df}))
    assert not outcome.passed, outcome.detail


def test_compare_manifests_names_changed_and_missing_files(tmp_path):
    import json

    from dfgen.validate import compare_manifests

    a, b = tmp_path / "a.json", tmp_path / "b.json"
    a.write_text(
        json.dumps({"files": [{"name": "x", "sha256": "1"}, {"name": "y", "sha256": "2"}]})
    )
    b.write_text(
        json.dumps(
            {
                "files": [
                    {"name": "x", "sha256": "1"},
                    {"name": "y", "sha256": "3"},
                    {"name": "z", "sha256": "4"},
                ]
            }
        )
    )
    assert compare_manifests(a, b) == ["y", "z"]


def test_a_check_returning_numpy_booleans_still_writes_the_report(tmp_path):
    import numpy as np

    from dfgen.validate.checks import guarded
    from dfgen.validate.framework import Check, Outcome, run_checks

    check = Check("numpy", "WARNING", guarded(lambda ctx: Outcome(np.float64(1.0) > 0, "x")))
    report = run_checks([check], {}, tmp_path / "report.json")
    assert report["checks"][0]["passed"] is True
