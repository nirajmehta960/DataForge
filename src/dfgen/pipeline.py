"""Run every slice A stage and write truth, history, extracts, issue log and manifest."""

import hashlib
import shutil
import subprocess
from importlib.metadata import version
from pathlib import Path

import pandas as pd

from dfgen.config import load_settings
from dfgen.content import load_content
from dfgen.demand import generate_demand
from dfgen.extracts import write_extracts
from dfgen.finance import generate_finance
from dfgen.master import build_master
from dfgen.output import write_manifest, write_table
from dfgen.prices import build_price_book
from dfgen.rng import Streams
from dfgen.schema import TABLES
from dfgen.sim.engine import simulate

GENERATED = [
    "raw/extracts",
    "processed/truth",
    "processed/manifest.json",
    "processed/dq_issue_log.csv",
    "processed/validation_report.json",
]


def config_hash(config_dir: Path) -> str:
    """SHA-256 over the relative path and bytes of every file under config_dir, sorted."""
    digest = hashlib.sha256()
    for path in sorted(p for p in Path(config_dir).rglob("*") if p.is_file()):
        digest.update(path.relative_to(config_dir).as_posix().encode("utf-8"))
        digest.update(path.read_bytes())
    return digest.hexdigest()


def git_commit() -> str:
    try:
        done = subprocess.run(
            ["git", "rev-parse", "HEAD"], capture_output=True, text=True, check=True
        )
        return done.stdout.strip()
    except (OSError, subprocess.CalledProcessError):
        return "unknown"


def sales_tables(settings, demand, sim) -> dict[str, pd.DataFrame]:
    """Orders and lines with the simulated status and any clearance discount applied."""
    orders = demand.orders
    status = orders["order_id"].map(sim.order_status)
    shipped_at = sim.tables["sales.shipment"].set_index("order_id")["ship_datetime"]
    backorder = status.eq("CANCELED") & orders["outcome"].eq("OPEN")
    # the engine cancels on the first day more than backorder_cancel_days after the order
    cancel_at = orders["order_datetime"] + pd.Timedelta(
        days=settings.fulfilment.backorder_cancel_days + 1
    )
    modified = orders["order_id"].map(shipped_at)
    modified = modified.where(modified.notna(), cancel_at.where(backorder))
    modified = pd.to_datetime(modified).fillna(orders["order_datetime"])
    sales_order = pd.DataFrame(
        {
            "order_id": orders["order_id"],
            "order_number": orders["order_number"],
            "customer_id": orders["customer_id"],
            "order_datetime": orders["order_datetime"],
            "order_status": status,
            "payment_type": orders["payment_type"],
            "source_system": "OMS",
            "source_record_id": orders["order_number"],
            "created_at": orders["order_datetime"],
            "modified_at": modified,
        }
    )
    lines = demand.lines.copy()
    clearance = sim.line_discount.set_index("order_line_id")
    hit = lines["order_line_id"].isin(clearance.index)
    for column in ["discount_amount", "net_amount"]:
        lines.loc[hit, column] = lines.loc[hit, "order_line_id"].map(clearance[column])
    number = lines["order_id"].map(orders.set_index("order_id")["order_number"])
    created = lines["order_id"].map(orders.set_index("order_id")["order_datetime"])
    sales_line = pd.DataFrame(
        {
            "order_line_id": lines["order_line_id"],
            "order_id": lines["order_id"],
            "item_id": lines["item_id"],
            "quantity": lines["quantity"],
            "unit_price": lines["unit_price"],
            "discount_amount": lines["discount_amount"],
            "net_amount": lines["net_amount"],
            "source_system": "OMS",
            "source_record_id": number + "-" + lines["line_number"].map(lambda n: f"{n:02d}"),
            "created_at": created,
            "modified_at": created,
        }
    )
    return {
        "sales.customer": demand.customers,
        "sales.sales_order": sales_order,
        "sales.sales_order_line": sales_line,
    }


def run(config_dir: Path, out_dir: Path, profile: str, seed: int | None) -> dict:
    """Generate one slice A run into out_dir and return the manifest."""
    config_dir, out_dir = Path(config_dir), Path(out_dir)
    settings = load_settings(config_dir, profile, seed)
    content = load_content(config_dir)
    streams = Streams(settings.seed)
    prices = build_price_book(settings, content, streams)
    master = build_master(settings, content, prices)
    demand = generate_demand(settings, content, master, prices, streams)
    sim = simulate(settings, master, prices, demand, streams)
    truth = master.tables | sim.tables | sales_tables(settings, demand, sim)
    truth |= generate_finance(settings, truth, prices, streams)
    missing = sorted(set(TABLES) - set(truth))
    if missing:
        raise ValueError(f"truth tables not produced: {missing}")

    out_dir.mkdir(parents=True, exist_ok=True)
    for name in GENERATED:
        target = out_dir / name
        if target.is_dir():
            shutil.rmtree(target)
        elif target.exists():
            target.unlink()
    processed_dir = out_dir / "processed"
    truth_dir = processed_dir / "truth"
    (out_dir / "feature").mkdir(parents=True, exist_ok=True)
    files = [write_table(truth[name], name, truth_dir) for name in TABLES]
    history_dir = truth_dir / "history"
    history_dir.mkdir(parents=True, exist_ok=True)
    for name, frame in master.history.items():
        path = history_dir / f"{name}.csv"
        frame.to_csv(path, index=False, lineterminator="\n", encoding="utf-8")
        files.append(path)
    log_path = processed_dir / "dq_issue_log.csv"
    write_extracts(truth, master.history, settings, streams, out_dir, log_path=log_path)
    files += sorted((out_dir / "raw" / "extracts").rglob("*.csv")) + [log_path]
    info = {
        "seed": settings.seed,
        "profile": profile,
        "dfgen_version": version("dfgen"),
        "git_commit": git_commit(),
        "pricing": settings.pricing.model_dump(),
        "config_hash": config_hash(config_dir),
    }
    return write_manifest(out_dir, info, files, manifest_path=processed_dir / "manifest.json")
