from pathlib import Path

from dfgen.pipeline import run
from dfgen.validate import compare_manifests

ROOT = Path(__file__).parents[1]


def test_two_small_runs_with_one_seed_are_identical(tmp_path):
    a = run(ROOT / "config", tmp_path / "a", "small", 3)
    run(ROOT / "config", tmp_path / "b", "small", 3)
    assert a["files"]
    assert (
        compare_manifests(
            tmp_path / "a" / "processed" / "manifest.json",
            tmp_path / "b" / "processed" / "manifest.json",
        )
        == []
    )


def test_truth_has_every_table(tmp_path):
    from dfgen.schema import TABLES

    run(ROOT / "config", tmp_path, "small", 3)
    names = {p.name for p in (tmp_path / "processed" / "truth").glob("*.csv")}
    assert {f"{t}.csv" for t in TABLES} == names
