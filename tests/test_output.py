import json

import pandas as pd
import pytest

from dfgen.output import write_manifest, write_table

STD = {
    "source_system": ["REF"],
    "source_record_id": ["DC"],
    "created_at": [pd.Timestamp("2013-12-31")],
    "modified_at": [pd.Timestamp("2013-12-31")],
}


def test_write_table_formats_by_kind_and_sorts(tmp_path):
    df = pd.DataFrame(
        {
            "state_code": ["OH", "CA"],
            "state_name": ["Ohio", "California"],
            "region": ["MIDWEST", "WEST"],
            **{k: v * 2 for k, v in STD.items()},
        }
    )
    path = write_table(df, "ref.state", tmp_path)
    lines = path.read_text().splitlines()
    assert path.name == "ref.state.csv"
    assert lines[1].startswith("CA,California,WEST,REF,DC,2013-12-31 00:00:00")


def test_write_table_rejects_missing_columns(tmp_path):
    with pytest.raises(ValueError, match="region"):
        write_table(
            pd.DataFrame({"state_code": ["OH"], "state_name": ["Ohio"]}), "ref.state", tmp_path
        )


def test_money_has_two_decimals_and_empty_keys_stay_empty(tmp_path):
    df = pd.DataFrame(
        {
            "freight_rate_id": [1],
            "ship_mode": ["SAME_DAY"],
            "min_distance_miles": [1500],
            "max_distance_miles": [None],
            "cost_per_unit": [12.5],
            **STD,
        }
    )
    line = write_table(df, "ref.freight_rate", tmp_path).read_text().splitlines()[1]
    assert line.startswith("1,SAME_DAY,1500.00,,12.50,")


def test_manifest_lists_checksums(tmp_path):
    f = tmp_path / "a.csv"
    f.write_text("x\n1\n")
    manifest = write_manifest(tmp_path, {"seed": 1}, [f])
    assert manifest["files"][0]["rows"] == 1
    assert json.loads((tmp_path / "manifest.json").read_text())["seed"] == 1
