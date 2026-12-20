"""Source extracts: order management and purchasing files with planted issues, and the log."""

from pathlib import Path

import pandas as pd

from dfgen.extracts.issues import PLANTERS
from dfgen.extracts.mapping import OMS, build_frames, reference_frames

LOG_COLUMNS = ["issue_code", "file_stem", "record_id", "column", "original_value", "dirty_value"]
SNAPSHOT_TABLES = {"item", "supplier", "supplier_item"}
BATCH_MONTH_TABLES = {"sales_order_line", "inventory_transaction"}


def _write(df: pd.DataFrame, path: Path, encoding: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    df.to_csv(path, index=False, lineterminator="\n", encoding=encoding)


def write_extracts(
    truth, history, settings, streams, out_dir: Path, log_path: Path | None = None
) -> pd.DataFrame:
    """Write one CSV per extract table under out_dir/raw/extracts and the DQ log."""
    rng = streams.get("extracts.issues")
    dq07 = settings.dirty.get("DQ07")
    frames = build_frames(truth, history, format_acct=bool(dq07 and dq07.enabled))
    states = dict(
        zip(truth["ref.state"]["state_code"], truth["ref.state"]["state_name"], strict=True)
    )
    log: list[dict] = []
    for code, plant in PLANTERS:
        issue = settings.dirty.get(code)
        if issue is None or not issue.enabled:
            continue
        if code == "DQ04":
            plant(frames, issue.rate, rng, log, states)
        else:
            plant(frames, issue.rate, rng, log)

    root = Path(out_dir) / "raw" / "extracts"
    for key, df in frames.items():
        system, stem = key.split("/")
        encoding = "latin-1" if system == OMS else "utf-8"
        columns = [c for c in df.columns if not c.startswith("_")]
        ordered = df.sort_values(["_month", "_order"], kind="stable")
        out_df = ordered[columns].copy()
        if stem in SNAPSHOT_TABLES:
            out_df.insert(0, "snapshot_month", ordered["_month"].str.replace("_", "-").to_numpy())
        elif stem in BATCH_MONTH_TABLES:
            out_df["batch_month"] = ordered["_month"].str.replace("_", "-").to_numpy()
        _write(out_df, root / system / f"{stem}.csv", encoding)
    for name, df in reference_frames(truth).items():
        _write(df, root / "reference" / f"{name}.csv", "utf-8")

    issue_log = pd.DataFrame(log, columns=LOG_COLUMNS)
    target = log_path or (Path(out_dir) / "processed" / "dq_issue_log.csv")
    _write(issue_log, target, "utf-8")
    return issue_log
