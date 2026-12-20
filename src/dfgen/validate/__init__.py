"""Validate a written run and compare two manifests."""

import json
from pathlib import Path

import pandas as pd

from dfgen.config import Settings
from dfgen.content import load_content
from dfgen.schema import TABLES
from dfgen.validate.checks import CHECKS
from dfgen.validate.framework import run_checks


def _read(path: Path) -> pd.DataFrame:
    return pd.read_csv(path, dtype=str, keep_default_na=False)


def run_validation(run_dir: Path, settings: Settings, config_dir: Path = Path("config")) -> dict:
    """Run every check on run_dir/processed/truth and write validation_report.json."""
    run_dir = Path(run_dir)
    processed_dir = run_dir / "processed"
    truth_dir = processed_dir / "truth"
    truth = {name: _read(truth_dir / f"{name}.csv") for name in TABLES}
    history_dir = truth_dir / "history"
    history = {p.stem: _read(p) for p in sorted(history_dir.glob("*.csv"))}
    context = {
        "truth": truth,
        "history": history,
        "settings": settings,
        "content": load_content(Path(config_dir)),
    }
    return run_checks(CHECKS, context, processed_dir / "validation_report.json")


def compare_manifests(a: Path, b: Path) -> list[str]:
    """Names of files whose checksums differ, or that only one manifest lists."""
    first = {f["name"]: f["sha256"] for f in json.loads(Path(a).read_text())["files"]}
    second = {f["name"]: f["sha256"] for f in json.loads(Path(b).read_text())["files"]}
    return sorted(n for n in first.keys() | second.keys() if first.get(n) != second.get(n))
