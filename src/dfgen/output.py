"""Write truth tables as deterministic CSV files and record a checksum manifest."""

import json
from pathlib import Path

import pandas as pd

from dfgen.download import file_record
from dfgen.schema import STANDARD, TABLES

KINDS = dict(STANDARD)


def _format(series: pd.Series, kind: str) -> pd.Series:
    missing = series.isna()
    if kind == "int":
        text = series.map(lambda v: str(int(v)) if pd.notna(v) else "")
    elif kind in ("dec2", "dec3", "dec4"):
        digits = int(kind[-1])
        text = series.map(lambda v: f"{float(v):.{digits}f}" if pd.notna(v) else "")
    elif kind == "date":
        text = pd.to_datetime(series).dt.strftime("%Y-%m-%d")
    elif kind == "datetime":
        text = pd.to_datetime(series).dt.strftime("%Y-%m-%d %H:%M:%S")
    elif kind == "flag":
        text = series.map(lambda v: ("1" if bool(v) else "0") if pd.notna(v) else "")
    else:
        text = series.astype(object).map(lambda v: "" if pd.isna(v) else str(v))
    return text.where(~missing, "")


COMPOSITE_PKS = {
    "proc.supplier_item": ["supplier_id", "item_id"],
    "inv.item_location_policy": ["item_id", "location_id"],
    "mfg.bom": ["finished_item_id", "component_item_id"],
}


def write_table(df: pd.DataFrame, name: str, out_dir: Path) -> Path:
    """Write one truth table with schema column order, primary-key sort and fixed formats."""
    table = TABLES[name]
    expected = table.names
    missing = [c for c in expected if c not in df.columns]
    extra = [c for c in df.columns if c not in expected]
    if missing or extra:
        raise ValueError(f"{name}: missing columns {missing}, extra columns {extra}")
    kinds = dict(table.columns) | KINDS
    sort_cols = COMPOSITE_PKS.get(name, [expected[0]])
    ordered = df[expected].sort_values(sort_cols, kind="stable")
    text = pd.DataFrame({c: _format(ordered[c], kinds[c]) for c in expected})
    out_dir.mkdir(parents=True, exist_ok=True)
    path = out_dir / f"{name}.csv"
    text.to_csv(path, index=False, lineterminator="\n", encoding="utf-8")
    return path


def write_manifest(
    out_dir: Path, info: dict, files: list[Path], manifest_path: Path | None = None
) -> dict:
    """Write manifest.json with info plus one checksum record per file, names relative."""
    records = []
    for path in files:
        record = file_record(path)
        record["name"] = Path(path).relative_to(out_dir).as_posix()
        records.append(record)
    manifest = {**info, "files": sorted(records, key=lambda r: r["name"])}
    target = manifest_path or (out_dir / "manifest.json")
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    return manifest
