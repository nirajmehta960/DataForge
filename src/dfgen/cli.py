"""Command-line entry point for the dfgen generator."""

from importlib.metadata import version
from pathlib import Path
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


@app.command()
def generate(
    profile: Annotated[str, typer.Option(help="Profile in config/dfgen.yaml.")] = "full",
    seed: Annotated[int | None, typer.Option(help="Seed; defaults to the settings file.")] = None,
    out: Annotated[Path, typer.Option(help="Output root holding raw, processed, feature.")] = Path(
        "data"
    ),
    config_dir: Annotated[Path, typer.Option(help="Settings and content folder.")] = Path("config"),
) -> None:
    """Generate the synthetic data into raw/extracts and processed/truth."""
    from dfgen.pipeline import run

    manifest = run(config_dir, out, profile, seed)
    for record in manifest["files"]:
        if record["name"].startswith("processed/truth/") and "/history/" not in record["name"]:
            typer.echo(f"{record['name']}: {record['rows']} rows")


@app.command()
def validate(
    path: Annotated[Path, typer.Option(help="Data root folder to check.")] = Path("data"),
    profile: Annotated[str, typer.Option(help="Profile the run was generated with.")] = "full",
    config_dir: Annotated[Path, typer.Option(help="Settings and content folder.")] = Path("config"),
) -> None:
    """Check a written run; exit code 1 when a CRITICAL check fails."""
    from dfgen.config import load_settings
    from dfgen.validate import run_validation

    report = run_validation(path, load_settings(config_dir, profile, None), config_dir)
    for check in report["checks"]:
        if not check["passed"] and not check["skipped"]:
            typer.echo(f"{check['severity']} {check['name']}: {check['detail']}")
    typer.echo(report["result"])
    if report["result"] == "HALT":
        raise typer.Exit(code=1)


@app.command()
def compare(
    first: Annotated[Path, typer.Argument(help="First manifest.json.")],
    second: Annotated[Path, typer.Argument(help="Second manifest.json.")],
) -> None:
    """List files whose checksums differ between two manifests; exit code 1 when any do."""
    from dfgen.validate import compare_manifests

    differing = compare_manifests(first, second)
    for name in differing:
        typer.echo(name)
    if differing:
        raise typer.Exit(code=1)
    typer.echo("identical")
