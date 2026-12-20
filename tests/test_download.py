import hashlib
import json
from pathlib import Path

from typer.testing import CliRunner

from dfgen import download
from dfgen.cli import app

ROWS = "a,b\n1,x\n2,y\n"


def fake_fetch(handle: str, *, output_dir: str, force_download: bool) -> str:
    out = Path(output_dir)
    (out / "one.csv").write_bytes(ROWS.encode("latin-1"))
    (out / "two.csv").write_bytes("c\n\xe9\n".encode("latin-1"))
    return output_dir


def test_file_record_counts_rows_and_hashes_bytes(tmp_path):
    path = tmp_path / "one.csv"
    path.write_bytes(ROWS.encode("latin-1"))
    record = download.file_record(path)
    assert record == {
        "name": "one.csv",
        "bytes": len(ROWS),
        "rows": 2,
        "sha256": hashlib.sha256(ROWS.encode("latin-1")).hexdigest(),
    }


def test_download_writes_manifest_for_every_csv(tmp_path):
    manifest_path = tmp_path / "manifests" / "dataco.json"
    manifest = download.download_dataco(tmp_path / "raw", manifest_path, fetch=fake_fetch)
    assert [f["name"] for f in manifest["files"]] == ["one.csv", "two.csv"]
    assert manifest["files"][1]["rows"] == 1
    assert manifest["dataset"] == download.DATASET_HANDLE
    assert json.loads(manifest_path.read_text()) == manifest


def test_download_command_uses_given_paths(tmp_path, monkeypatch):
    monkeypatch.setattr(download, "kaggle_fetch", fake_fetch)
    result = CliRunner().invoke(
        app,
        ["download", "--raw-dir", str(tmp_path / "raw"), "--manifest", str(tmp_path / "m.json")],
    )
    assert result.exit_code == 0
    assert (tmp_path / "m.json").exists()
