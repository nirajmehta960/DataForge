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
