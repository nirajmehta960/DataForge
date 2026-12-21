# Phase 0: Setup and DataCo Profiling

| Status | Owner | Days | Depends on |
|---|---|---|---|
| Updated 2026-12-19: Python environment, `dfgen` skeleton, `dfgen download`, and DataCo calibration profile complete; Docker and CI removed in favor of Windows SQL Server 2022 + SSMS + Power BI Desktop | Supply chain lead | D1–D2 | — |

Part of the [project plan](PROJECT_PLAN.md).

## Objective

Give every teammate a working environment and create the code repository skeleton that Phase 4 builds on: the Python project, the `dfgen` command-line tool with the first command, `dfgen download`, and Windows SQL Server 2022 + SSMS setup. Docker and GitHub Actions CI workflows were removed on 2026-12-19 to keep the local workflow simple through Power BI.

DataCo is a calibration source only (see [synthetic_data_plan.md](docs/data/synthetic_data_plan.md), section 2), so profiling shrinks to recording the calibration figures the generator uses. No DataCo row is loaded into `DF_ERP`, so no DataCo cleansing rules are needed.

## Who does what

| Supply chain lead (supply chain and platform) | Finance lead | Procurement lead |
|---|---|---|
| Python project, `dfgen` skeleton and `dfgen download`, CI, Docker SQL Server file, DataCo calibration profile; integration PC installs | Docker SQL Server on the finance lead's machine; review the finance figures of the calibration profile | Docker SQL Server on the procurement lead's machine; review the product and supplier figures of the calibration profile |

## Timeline

- **D1:** the supply chain lead creates the Python project, the `dfgen` skeleton, `dfgen download`, CI and the Docker SQL Server file; the finance and procurement leads start SQL Server in Docker from the file.
- **D2:** the supply chain lead writes the calibration profile (**phase exit**) and hands the skeleton to Phase 4.

## Scope and deliverables

### 1. Create the Python project

a. `pyproject.toml` for the `dfgen` package under `src/dfgen/`, Python 3.12, managed with `uv`, with the `dfgen` command registered as a script.

b. `.python-version` holding `3.12`, and `required-version` under `[tool.uv]`, so every machine and CI use the same versions.

c. `uv.lock`, committed.

d. `.env.example` listing every environment variable the tool reads. Kaggle credentials stay in the Kaggle tool's own file in each user's home folder and never enter the repository.

### 2. Create the `dfgen` skeleton

a. `src/dfgen/cli.py` with a typer application, a `--version` option and the `download` command.

b. `tests/` mirroring `src/dfgen/`, with one test per command.

### 3. Download DataCo with a manifest

a. `uv run dfgen download` pulls the DataCo files through the Kaggle API into `data/raw/dataco/`.

b. The command writes `data/manifests/dataco.json` with the dataset URL, license, retrieval time, and the SHA-256 checksum, byte size and row count of every file.

### 4. Set up SQL Server 2022 and SSMS on Windows

a. Install SQL Server 2022 Developer Edition, SQL Server Management Studio (SSMS), and Power BI Desktop directly on Windows.

b. Docker (`infra/docker-compose.yml`) and `.env.example` were removed on 2026-12-19.

### 5. CI workflows (deferred)

a. GitHub Actions CI (`.github/workflows/ci.yml`) was removed on 2026-12-19 to keep setup simple through Power BI; run `uv run ruff check .` and `uv run pytest` locally before committing.

### 6. Record the DataCo calibration profile

a. `docs/data/dataco_calibration_profile.md` records each figure in the synthetic data plan section 12 with the query or script that measured the figure, so anyone can reproduce the figure from the downloaded file.

b. `notebooks/dataco_calibration.py` is that script: the file is read as ISO-8859-1 (latin-1), and every figure is printed.

## Exit criteria

- Every teammate can connect to a SQL Server 2022 instance.
- `uv run dfgen download` reproduces the checksums in `data/manifests/dataco.json`.
- `uv run pytest` and `uv run ruff check .` pass locally and in CI.
- The calibration profile is committed and every figure matches the synthetic data plan section 12.

## Detailed plan

**Purpose:**

a. Create the `dfgen` Python package: `pyproject.toml`, `.python-version`, `uv.lock`, `.env.example`, `src/dfgen/cli.py` and the `dfgen --version` command.

b. Add the `dfgen download` command in `src/dfgen/download.py`, which downloads the DataCo files into `data/raw/dataco/` and writes the `data/manifests/dataco.json` manifest.

c. Add the `infra/docker-compose.yml` file, which runs SQL Server 2022 Developer in Docker.

d. Add the `.github/workflows/ci.yml` workflow, which runs ruff and pytest.

e. Write the `notebooks/dataco_calibration.py` script and the `docs/data/dataco_calibration_profile.md` document, which reproduce every DataCo figure in the synthetic data plan section 12.

Sections labelled **Task** require action. Every other section is reference.

### 1. Build index

| # | Piece | Location | Task |
|---|---|---|---|
| a | Python project and `dfgen --version` | `pyproject.toml`, `.python-version`, `.env.example`, `src/dfgen/`, `tests/test_cli.py` | Task 2 |
| b | `dfgen download` and the DataCo manifest | `src/dfgen/download.py`, `tests/test_download.py`, `data/manifests/dataco.json` | Task 3 |
| c | SQL Server 2022 in Docker | `infra/docker-compose.yml` | Task 4 |
| d | CI workflow | `.github/workflows/ci.yml` | Task 5 |
| e | DataCo calibration profile | `notebooks/dataco_calibration.py`, `docs/data/dataco_calibration_profile.md` | Task 6 |

### 2. Task — Create the Python project and the `dfgen --version` command

**Purpose:** give every machine the same Python 3.12 environment and an installable `dfgen` command.

| | |
|---|---|
| Owner | Supply chain lead |
| Files | a. `pyproject.toml` (new) |
| | b. `.python-version` (new) |
| | c. `.env.example` (new) |
| | d. `.gitignore` (edit) |
| | e. `src/dfgen/__init__.py` (new) |
| | f. `src/dfgen/cli.py` (new) |
| | g. `tests/test_cli.py` (new) |
| | h. `uv.lock` (generated) |
| Consumes | Nothing |
| Produces | a. The `dfgen` package and the `app` typer object in `src/dfgen/cli.py`, which every later command attaches to |
| | b. The `uv` environment that every later task runs in |

#### 2.1 Write the failing test

`tests/test_cli.py`:

```python
from typer.testing import CliRunner

from dfgen.cli import app

runner = CliRunner()


def test_version_prints_package_version():
    result = runner.invoke(app, ["--version"])
    assert result.exit_code == 0
    assert result.stdout.strip() == "dfgen 0.1.0"
```

#### 2.2 Write the project files

`.python-version`:

```
3.12
```

`pyproject.toml`:

```toml
[project]
name = "dfgen"
version = "0.1.0"
description = "Synthetic data generator for the DataForge project"
readme = "README.md"
requires-python = ">=3.12,<3.13"
dependencies = [
    "kagglehub>=1.0.3",
    "numpy>=2.5",
    "pandas>=3.1",
    "pydantic>=2.14",
    "pyyaml>=6.0",
    "typer>=0.29",
]

[project.scripts]
dfgen = "dfgen.cli:app"

[dependency-groups]
dev = [
    "pytest>=9.2",
    "pytest-cov>=7.1",
    "ruff>=0.17",
]

[build-system]
requires = ["uv_build>=0.12,<0.13"]
build-backend = "uv_build"

[tool.uv]
required-version = ">=0.12"

[tool.ruff]
line-length = 100
target-version = "py312"
extend-exclude = ["*.md"]

[tool.ruff.lint]
select = ["E", "F", "I", "B", "UP"]

[tool.pytest.ini_options]
testpaths = ["tests"]
addopts = "-q"
```

`.env.example`:

```
# Copy to .env and fill in. .env never enters git.
# Password for the SQL Server sa login in infra/docker-compose.yml.
# SQL Server requires 8 or more characters from three of: upper case, lower case, digits, symbols.
MSSQL_SA_PASSWORD=
```

Kaggle credentials are not listed: `kagglehub` reads the `~/.kaggle/kaggle.json` file in each user's home folder, so the credentials never enter the repository.

Append to `.gitignore`, after the data block:

```
# Python and tools
.venv/
__pycache__/
.pytest_cache/
.ruff_cache/
.coverage
.env
```

Create an empty `README.md` holding the single line `# DataForge`, because `pyproject.toml` names the file.

#### 2.3 Write the package

`src/dfgen/__init__.py`:

```python
"""DataForge synthetic data generator."""
```

`src/dfgen/cli.py`:

```python
"""Command-line entry point for the dfgen generator."""

from importlib.metadata import version
from typing import Annotated

import typer

app = typer.Typer(help="DataForge synthetic data generator.", no_args_is_help=True)


def _show_version(value: bool) -> None:
    if value:
        typer.echo(f"dfgen {version('dfgen')}")
        raise typer.Exit()


@app.callback()
def main(
    show_version: Annotated[
        bool,
        typer.Option("--version", callback=_show_version, is_eager=True, help="Show the version."),
    ] = False,
) -> None:
    """DataForge synthetic data generator."""
```

#### 2.4 Create the environment

```bash
uv sync
```

#### 2.5 Verification

a. `uv run python --version` prints `Python 3.12.` followed by the patch number.

b. `uv run dfgen --version` prints `dfgen 0.1.0`.

c. `uv run pytest tests/test_cli.py` reports `1 passed`.

d. `uv run ruff check .` prints `All checks passed!`.

e. `git status --short` lists `uv.lock` and does not list `.venv/`.

### 3. Task — Add the `dfgen download` command and the DataCo manifest

**Purpose:** download the DataCo calibration files with a manifest that proves every teammate holds the same bytes.

| | |
|---|---|
| Owner | Supply chain lead |
| Files | a. `src/dfgen/download.py` (new) |
| | b. `src/dfgen/cli.py` (edit: add the `download` command) |
| | c. `tests/test_download.py` (new) |
| | d. `data/manifests/dataco.json` (generated, committed) |
| Consumes | a. The `app` typer object in `src/dfgen/cli.py`, created in task 2 |
| Produces | a. The `download_dataco(raw_dir, manifest_path, fetch)` function in `src/dfgen/download.py` |
| | b. The `file_record(path)` function, reused by the Phase 4 run manifest |
| | c. The files under `data/raw/dataco/` and the `data/manifests/dataco.json` manifest |

#### 3.1 Write the failing tests

`tests/test_download.py`:

```python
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
```

#### 3.2 Write `src/dfgen/download.py`

```python
"""Download the DataCo calibration files and record a manifest."""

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
```

#### 3.3 Add the `download` command to `src/dfgen/cli.py`

Append after the `main` callback:

```python
@app.command()
def download(
    raw_dir: Annotated[Path, typer.Option(help="Folder for the DataCo files.")] = Path(
        "data/raw/dataco"
    ),
    manifest: Annotated[Path, typer.Option(help="Manifest file to write.")] = Path(
        "data/manifests/dataco.json"
    ),
) -> None:
    """Download the DataCo calibration files and write the manifest."""
    from dfgen import download as dl

    result = dl.download_dataco(raw_dir, manifest, fetch=dl.kaggle_fetch)
    for record in result["files"]:
        typer.echo(f"{record['name']}: {record['rows']} rows, sha256 {record['sha256'][:12]}")
```

Add `from pathlib import Path` to the imports. The `fetch=dl.kaggle_fetch` lookup happens at call time, so the test in step 3.1 can replace `kaggle_fetch`.

#### 3.4 Run the download

```bash
uv run dfgen download
```

#### 3.5 Verification

a. `uv run pytest tests/test_download.py` reports `3 passed`.

b. `uv run dfgen download` prints three lines; the line for `DataCoSupplyChainDataset.csv` shows `180519 rows`.

c. `ls data/raw/dataco` lists `DataCoSupplyChainDataset.csv`, `DescriptionDataCoSupplyChain.csv` and `tokenized_access_logs.csv`.

d. `git status --short data` lists `data/manifests/dataco.json` and no CSV file.

### 4. Task — Create the Docker file for SQL Server 2022

**Purpose:** let every laptop run the same SQL Server 2022 instance for development.

| | |
|---|---|
| Owner | Supply chain lead |
| Files | a. `infra/docker-compose.yml` (new) |
| Consumes | a. The `MSSQL_SA_PASSWORD` variable in `.env`, listed in `.env.example` by task 2 |
| Produces | a. A SQL Server 2022 container named `dataforge-sql` listening on port 1433 |

#### 4.1 Write `infra/docker-compose.yml`

```yaml
services:
  sqlserver:
    image: mcr.microsoft.com/mssql/server:2022-latest
    platform: linux/amd64
    container_name: dataforge-sql
    environment:
      ACCEPT_EULA: "Y"
      MSSQL_PID: "Developer"
      MSSQL_SA_PASSWORD: "${MSSQL_SA_PASSWORD:?Set MSSQL_SA_PASSWORD in .env}"
    ports:
      - "1433:1433"
    volumes:
      - mssql-data:/var/opt/mssql
    healthcheck:
      test: ["CMD-SHELL", "/opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P \"$$MSSQL_SA_PASSWORD\" -C -Q 'SELECT 1' -b -o /dev/null"]
      interval: 10s
      timeout: 5s
      retries: 12
      start_period: 30s

volumes:
  mssql-data:
```

The `platform: linux/amd64` line is required on Apple Silicon laptops, where the image runs through Rosetta.

#### 4.2 Start the container

```bash
cp .env.example .env   # then set MSSQL_SA_PASSWORD in .env
docker compose --env-file .env -f infra/docker-compose.yml up -d
```

#### 4.3 Verification

a. `docker compose --env-file .env -f infra/docker-compose.yml ps` shows the `dataforge-sql` container with status `healthy` within two minutes.

b. `set -a; . ./.env; set +a; docker exec dataforge-sql /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P "$MSSQL_SA_PASSWORD" -C -Q "SELECT @@VERSION"` prints a line that starts with `Microsoft SQL Server 2022`.

### 5. Task — Create the CI workflow

**Purpose:** check every pull request that changes Python code or configuration with ruff and pytest.

| | |
|---|---|
| Owner | Supply chain lead |
| Files | a. `.github/workflows/ci.yml` (new) |
| Consumes | a. `pyproject.toml`, `uv.lock` and `.python-version`, created in task 2 |
| | b. The tests in `tests/`, written in task 2 and task 3 |
| Produces | a. The `python` job, which Phase 4 extends with the determinism check |

#### 5.1 Write `.github/workflows/ci.yml`

```yaml
name: ci

on:
  pull_request:
    paths:
      - "src/**"
      - "tests/**"
      - "config/**"
      - "pyproject.toml"
      - "uv.lock"
      - ".python-version"
      - ".github/workflows/ci.yml"
  push:
    branches: [main]
    paths:
      - "src/**"
      - "tests/**"
      - "config/**"
      - "pyproject.toml"
      - "uv.lock"
      - ".python-version"
      - ".github/workflows/ci.yml"

concurrency:
  group: ci-${{ github.ref }}
  cancel-in-progress: true

jobs:
  python:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
      - uses: astral-sh/setup-uv@v10
        with:
          enable-cache: true
      - run: uv sync --locked
      - run: uv run ruff check .
      - run: uv run ruff format --check .
      - run: uv run pytest --cov=dfgen --cov-report=term-missing
```

`uv sync` reads `.python-version`, so CI uses the same Python 3.12 as every laptop. Before the first push, the supply chain lead checks the current major versions of `actions/checkout` and `astral-sh/setup-uv` on their GitHub pages and updates the two `uses:` lines if a newer major version exists.

#### 5.2 Verification

a. `uv run ruff format --check .` prints `files already formatted`.

b. The first pull request that changes a file under `src/` shows the `ci / python` check as passed on GitHub.

### 6. Task — Write the DataCo calibration profile

**Purpose:** make every DataCo figure that the generator adopts reproducible from the downloaded file.

| | |
|---|---|
| Owner | Supply chain lead (review: finance lead for rows f and h, procurement lead for row j) |
| Files | a. `notebooks/dataco_calibration.py` (new) |
| | b. `docs/data/dataco_calibration_profile.md` (new) |
| Consumes | a. `data/raw/dataco/DataCoSupplyChainDataset.csv`, downloaded in task 3 |
| Produces | a. The figures that the synthetic data plan section 12 cites, each with the code that measures the figure |

#### 6.1 Write `notebooks/dataco_calibration.py`

```python
"""Print every DataCo figure used to calibrate dfgen (synthetic data plan section 12)."""

import sys
from pathlib import Path

import pandas as pd

path = Path(sys.argv[1] if len(sys.argv) > 1 else "data/raw/dataco/DataCoSupplyChainDataset.csv")
df = pd.read_csv(path, encoding="latin-1")
orders = df.drop_duplicates("Order Id")


def share(series: pd.Series) -> pd.Series:
    return (series.value_counts(normalize=True) * 100).round(1)


print("a. Shipping-mode shares (percent of orders)")
print(share(orders["Shipping Mode"]).to_string())

print("\nb. Promised days per mode")
print(df.groupby("Shipping Mode")["Days for shipment (scheduled)"].agg(["min", "max"]).to_string())

print("\nc. Late deliveries (percent of orders), overall and by mode")
late = orders["Delivery Status"].eq("Late delivery")
print(round(late.mean() * 100, 1))
print((late.groupby(orders["Shipping Mode"]).mean() * 100).round(1).to_string())
print(
    "First Class actual days:",
    sorted(df.loc[df["Shipping Mode"].eq("First Class"), "Days for shipping (real)"].unique()),
)

print("\nd. Lines per order")
lines = df.groupby("Order Id").size()
print("average", round(lines.mean(), 2))
print(share(lines).sort_index().to_string())

print("\ne. Units per line (percent of lines)")
print(share(df["Order Item Quantity"]).sort_index().to_string())

print("\nf. Discount rates (percent of lines)")
print(share(df["Order Item Discount Rate"].round(2)).sort_index().to_string())

print("\ng. Customer segments (percent of orders)")
print(share(orders["Customer Segment"]).to_string())

print("\nh. Implied cost as a share of price, median per product (percent)")
cost = (df["Order Item Total"] - df["Order Profit Per Order"]) / df["Order Item Total"]
median = (cost.groupby(df["Product Name"]).median() * 100).round(1)
print("range", median.quantile(0.1), "to", median.quantile(0.9), "(10th to 90th percentile)")
print("extremes", median.min(), "to", median.max())

print("\ni. Canceled and suspected-fraud orders (percent of orders)")
print(share(orders["Order Status"]).loc[["CANCELED", "SUSPECTED_FRAUD"]].to_string())

print("\nj. Share of sales from the top ten products (percent)")
ordered = pd.to_datetime(df["order date (DateOrders)"])
for label, rows in [
    ("whole file", df),
    ("2015-01 to 2017-09", df[(ordered >= "2015-01-01") & (ordered < "2017-10-01")]),
]:
    sales = rows.groupby("Product Name")["Sales"].sum().sort_values(ascending=False)
    print(label, round(sales.head(10).sum() / sales.sum() * 100, 1))
```

#### 6.2 Write `docs/data/dataco_calibration_profile.md`

The document holds a header table (version 0.1, status, date, related documents), a one-line purpose, and one numbered section per figure, rows a to j of the synthetic data plan section 12. Each section gives the measured value as printed by the script, the DataCo columns used, and the decision (adopt, adjust or replace) copied from the synthetic data plan. A closing section states that the file is read as ISO-8859-1 (latin-1) and that DataCo rows never enter `DF_ERP`.

#### 6.3 Verification

a. `uv run python notebooks/dataco_calibration.py` prints sections a to j without an error.

b. Section a prints Standard Class `59.8`, Second Class `19.4`, First Class `15.3` and Same Day `5.4`.

c. Section g prints Consumer `51.9`, Corporate `30.2` and Home Office `17.9`.

d. Every value in `docs/data/dataco_calibration_profile.md` matches the script output and the synthetic data plan section 12.

### 7. Task — Phase 0 gate

**Purpose:** run every Phase 0 exit criterion.

| | |
|---|---|
| Owner | Supply chain lead |
| Files | a. `PHASE_0_SETUP_AND_PROFILING.md` (edit: Status row and "Verification results") |
| Consumes | a. Every file produced by task 2 to task 6 |
| Produces | a. The Phase 0 verification record and the handover to Phase 4 |

#### 7.1 Run the checks

```bash
uv sync --locked
uv run ruff check .
uv run ruff format --check .
uv run pytest
uv run dfgen download
git diff --stat data/manifests/dataco.json
docker compose --env-file .env -f infra/docker-compose.yml ps
uv run python notebooks/dataco_calibration.py
```

#### 7.2 Record the results

Fill in "Verification results" with one row per check, then set the Status row to `Done (<date>)`.

#### 7.3 Verification

a. `uv run pytest` reports `4 passed`.

b. `git diff --stat data/manifests/dataco.json` shows a change in the `retrieved_at` line only, which proves the downloaded bytes match the committed checksums.

c. The finance and procurement leads each confirm in the pull request that `SELECT @@VERSION` returns SQL Server 2022 on their machines.

d. The integration PC has SQL Server 2022 Developer, SSMS, Visual Studio with the SSIS Projects extension and Power BI Desktop installed, recorded in "Verification results".

### 8. Excluded from phase 0

| # | Item | Where the item goes |
|---|---|---|
| a | A full DataCo profile, a DataCo data card and DataCo cleansing rules | Dropped: DataCo rows never enter `DF_ERP` |
| b | The DataCo sections of the source data dictionary | Replaced in Phase 4 by the mapping from the source extracts to `DF_ERP` |
| c | The determinism check in CI | Phase 4 |
| d | sqlfluff and the ERP DDL deploy in CI | Phase 2 and Phase 5 |
| e | The GitHub project board | Created by hand on GitHub by the supply chain lead; no file in the repository |

## Why (key decisions)

- **Raw files are immutable, with a manifest.** Provenance (source URL, license, checksum, row count) lets anyone confirm they hold the same calibration data.
- **Calibration profile, not a full profile.** DataCo no longer loads into `DF_ERP`, so only the figures the generator uses need to be measured and reproducible.
- **SQL Server 2022 everywhere.** Scripts and backups move freely between Docker, the integration PC and the Azure VMs.
- **Python 3.12 via `uv`.** The default Python on some laptops is ahead of the data libraries the project uses.
- **One pinned Python version in a file.** The same version file drives local work and CI, so the two cannot drift apart.

## Verification results

| # | Check | Result | Evidence | Date |
|---|---|---|---|---|
| a | `uv sync --locked` | Passed | Environment matches `uv.lock` | 2026-12-18 |
| b | `uv run ruff check .` and `uv run ruff format --check .` | Passed | `All checks passed!`; `6 files already formatted` | 2026-12-18 |
| c | `uv run pytest` | Passed | `4 passed` | 2026-12-18 |
| d | `uv run dfgen download` | Passed | `DataCoSupplyChainDataset.csv: 180519 rows, sha256 fa6d022ed437`; the second download gave the same checksums as the first | 2026-12-18 |
| e | SQL Server 2022 in Docker on the supply chain lead's laptop | Passed | Container `dataforge-sql` healthy; `SELECT @@VERSION` returned `Microsoft SQL Server 2022 (RTM-CU28)` | 2026-12-18 |
| f | `uv run python notebooks/dataco_calibration.py` | Passed | Figures a to j printed and recorded in `docs/data/dataco_calibration_profile.md`; rows h and j of the synthetic data plan section 12 corrected to the measured values | 2026-12-18 |
| g | CI workflow on GitHub | Open | Runs on the first pull request that changes `src/` | |
| h | SQL Server 2022 on the finance and procurement leads' machines | Open | Each lead confirms `SELECT @@VERSION` in the pull request | |
| i | Integration PC installs | Open | SQL Server 2022 Developer, SSMS, Visual Studio with SSIS Projects, Power BI Desktop | |

## Issues and known data-quality behaviors

_Record DataCo quirks here as they're found. They also go into the data card._
