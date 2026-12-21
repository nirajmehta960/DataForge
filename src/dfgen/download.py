"""Download the DataCo calibration files and compute CSV file checksum records."""

import csv
import hashlib
import json
from collections.abc import Callable
from datetime import UTC, datetime
from pathlib import Path

import kagglehub

DATASET_HANDLE = "shashwatwork/dataco-smart-supply-chain-for-big-data-analysis"
DATASET_URL = f"https://www.kaggle.com/datasets/{DATASET_HANDLE}"
ORIGINAL_URL = "https://data.mendeley.com/datasets/8gx2fvg2k6/5"
LICENSE = "CC BY 4.0"


def kaggle_fetch(handle: str, *, output_dir: str, force_download: bool) -> str:
    return kagglehub.dataset_download(handle, output_dir=output_dir, force_download=force_download)


def file_record(path: Path) -> dict:
    """Return name, size, data-row count and SHA-256 of one CSV file read as latin-1."""
    data = path.read_bytes()
    with path.open(encoding="latin-1", newline="") as handle:
        rows = sum(1 for _ in csv.reader(handle)) - 1
    return {
        "name": path.name,
        "bytes": len(data),
        "rows": rows,
        "sha256": hashlib.sha256(data).hexdigest(),
    }


def download_dataco(
    raw_dir: Path,
    manifest_path: Path,
    fetch: Callable[..., str] | None = None,
) -> dict:
    fetch = fetch or kaggle_fetch
    raw_dir.mkdir(parents=True, exist_ok=True)
    fetch(DATASET_HANDLE, output_dir=str(raw_dir), force_download=True)
    files = sorted(p for p in raw_dir.iterdir() if p.suffix.lower() == ".csv")
    manifest = {
        "dataset": DATASET_HANDLE,
        "url": DATASET_URL,
        "original_url": ORIGINAL_URL,
        "license": LICENSE,
        "retrieved_at": datetime.now(UTC).isoformat(timespec="seconds"),
        "files": [file_record(p) for p in files],
    }
    manifest_path.parent.mkdir(parents=True, exist_ok=True)
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n")
    return manifest
