"""Master data: reference tables, suppliers, BOM, service areas and master-data history."""

from dataclasses import dataclass

import pandas as pd

from dfgen.config import Settings
from dfgen.content import Content
from dfgen.master.geography import build_geography
from dfgen.master.reference import OPENING, build_reference, with_standard
from dfgen.master.suppliers import build_suppliers
from dfgen.prices import PriceBook


@dataclass(frozen=True, eq=False)
class MasterData:
    tables: dict[str, pd.DataFrame]
    item_index: dict[str, int]
    location_index: dict[str, int]
    dc_for_state: dict[str, int]
    distance: dict[str, float]
    preferred: pd.DataFrame
    history: dict[str, pd.DataFrame]
    supplier_terms: pd.DataFrame
    items: pd.DataFrame
    bom_map: dict[int, list[tuple[int, float]]]
    conv_cost_2019: dict[int, float]
    raw_ids: list[int]


def _items(content: Content, item_index: dict[str, int]) -> pd.DataFrame:
    """Simulation attributes per product: weight, make or buy, category and event group."""
    cat = content.catalogue.merge(content.categories[["category_name", "event_group"]])
    return (
        pd.DataFrame(
            {
                "item_id": cat["item_code"].map(item_index),
                "item_code": cat["item_code"],
                "make_buy_flag": cat["make_buy_flag"],
                "category_name": cat["category_name"],
                "event_group": cat["event_group"],
                "weight_kg": cat["weight_kg"],
                "list_price_2019": cat["list_price_2019"],
            }
        )
        .sort_values("item_id")
        .reset_index(drop=True)
    )


def _bom(
    settings: Settings, content: Content, item_index: dict[str, int]
) -> tuple[pd.DataFrame, dict[int, list[tuple[int, float]]], dict[int, float]]:
    b = content.bom
    rm_price = dict(
        zip(content.raw_materials["item_code"], content.raw_materials["price_2019"], strict=True)
    )
    bom_df = pd.DataFrame(
        {
            "finished_item_id": b["finished_item_code"].map(item_index).astype(int),
            "component_item_id": b["component_item_code"].map(item_index).astype(int),
            "quantity_per_unit": b["quantity_per_unit"].astype(float),
        }
    )
    record_ids = [
        f"{f}-{c}" for f, c in zip(b["finished_item_code"], b["component_item_code"], strict=True)
    ]
    bom_table = with_standard(bom_df, "PWS", record_ids, OPENING)

    bom_map: dict[int, list[tuple[int, float]]] = {}
    rm_cost_by_code: dict[str, float] = {}
    for row in b.itertuples(index=False):
        fid = item_index[row.finished_item_code]
        cid = item_index[row.component_item_code]
        q = float(row.quantity_per_unit)
        bom_map.setdefault(fid, []).append((cid, q))
        rm_cost_by_code[row.finished_item_code] = (
            rm_cost_by_code.get(row.finished_item_code, 0.0) + q * rm_price[row.component_item_code]
        )

    target_share = settings.manufacturing.target_cost_share
    made = content.catalogue[content.catalogue["make_buy_flag"].eq("MAKE")]
    conv_cost_2019 = {
        item_index[r.item_code]: max(
            0.0, target_share * float(r.list_price_2019) - rm_cost_by_code[r.item_code]
        )
        for r in made.itertuples(index=False)
    }
    return bom_table, bom_map, conv_cost_2019


def run_months(settings: Settings) -> pd.PeriodIndex:
    return pd.period_range(settings.profile.start_date, settings.profile.end_date, freq="M")


def build_master(settings: Settings, content: Content, prices: PriceBook) -> MasterData:
    """Master data as of the last day of the run, plus monthly history for snapshots."""
    months = run_months(settings)
    tables = build_reference(content, prices, months[-1])
    item = tables["ref.item"]
    location = tables["ref.location"]
    item_index = dict(zip(item["item_code"], item["item_id"], strict=True))
    location_index = dict(zip(location["location_code"], location["location_id"], strict=True))
    geo, dc_for_state, distance = build_geography(settings, content, prices, location, months[-1])
    tables |= geo
    sup_tables, preferred, history, terms = build_suppliers(
        settings, content, prices, item_index, months
    )
    tables |= sup_tables
    bom_table, bom_map, conv_cost_2019 = _bom(settings, content, item_index)
    tables["mfg.bom"] = bom_table
    raw_ids = sorted(int(item_index[c]) for c in content.raw_materials["item_code"])
    return MasterData(
        tables,
        item_index,
        location_index,
        dc_for_state,
        distance,
        preferred,
        history,
        terms,
        _items(content, item_index),
        bom_map,
        conv_cost_2019,
        raw_ids,
    )
