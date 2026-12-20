"""Load the reference content files under config/ into typed tables."""

from dataclasses import dataclass, fields
from pathlib import Path

import pandas as pd

MONTHS = [f"m{m:02d}" for m in range(1, 13)]
REGIONS = ["NORTHEAST", "MIDWEST", "SOUTH", "WEST"]
SEGMENTS = ["CONSUMER", "BUSINESS", "INSTITUTION"]

NUMERIC = {
    "catalogue": [
        "weight_kg",
        "list_price_2019",
        "cost_share_2019",
        "price_min_2019",
        "price_max_2019",
    ],
    "raw_materials": ["price_2019"],
    "bom": ["quantity_per_unit"],
    "suppliers": ["payment_terms_days", "lead_time_min", "lead_time_max", "on_time_rate"],
    "supplier_items": ["price_offset"],
    "state": ["population_2020", "latitude", "longitude"],
    "us_city": ["population"],
    "dc_location": ["latitude", "longitude"],
    "seasonality": MONTHS,
    "regional_preference": REGIONS,
    "segment_category_mix": SEGMENTS,
}
DATES = {
    "suppliers": ["active_from", "active_to"],
    "supplier_items": ["preferred_from", "preferred_to"],
}


@dataclass(frozen=True)
class Content:
    categories: pd.DataFrame
    catalogue: pd.DataFrame
    raw_materials: pd.DataFrame
    bom: pd.DataFrame
    suppliers: pd.DataFrame
    supplier_items: pd.DataFrame
    state: pd.DataFrame
    us_city: pd.DataFrame
    dc_location: pd.DataFrame
    seasonality: pd.DataFrame
    regional_preference: pd.DataFrame
    segment_category_mix: pd.DataFrame
    departments: pd.DataFrame
    reason_codes: pd.DataFrame


def _read(config_dir: Path, name: str) -> pd.DataFrame:
    frame = pd.read_csv(config_dir / f"{name}.csv", dtype=str, keep_default_na=False)
    for column in NUMERIC.get(name, []):
        frame[column] = frame[column].astype(float)
    for column in DATES.get(name, []):
        frame[column] = frame[column].replace("", None)
    return frame


def load_content(config_dir: Path) -> Content:
    """Read every content file; dates stay ISO text so string comparison orders them."""
    return Content(**{f.name: _read(Path(config_dir), f.name) for f in fields(Content)})
