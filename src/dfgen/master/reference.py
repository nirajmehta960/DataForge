"""Build the ref.* tables except service area and freight rate."""

import pandas as pd

from dfgen.content import Content
from dfgen.prices import PriceBook

OPENING = pd.Timestamp("2009-12-31 00:00:00")


def with_standard(df: pd.DataFrame, system: str, record_ids, created=OPENING, modified=None):
    """Add the four standard columns; modified defaults to created."""
    out = df.copy()
    out["source_system"] = system
    out["source_record_id"] = list(record_ids)
    out["created_at"] = created
    out["modified_at"] = out["created_at"] if modified is None else modified
    return out


def build_reference(content: Content, prices: PriceBook, last_month: pd.Period) -> dict:
    tables = {}
    state = content.state[["state_code", "state_name", "region"]]
    tables["ref.state"] = with_standard(state, "REF", state["state_code"])

    loc = content.dc_location
    location = pd.DataFrame(
        {
            "location_id": range(1, len(loc) + 1),
            "location_code": loc["location_code"],
            "location_name": loc["location_name"],
            "location_type": loc["location_type"],
            "state_code": loc["state_code"],
        }
    )
    tables["ref.location"] = with_standard(location, "REF", location["location_code"])

    names = list(dict.fromkeys(content.categories["product_department_name"]))
    dept_id = {n: i for i, n in enumerate(names, start=1)}
    dept = pd.DataFrame(
        {"product_department_id": range(1, len(names) + 1), "product_department_name": names}
    )
    tables["ref.product_department"] = with_standard(dept, "PWS", names)

    cats = content.categories
    category = pd.DataFrame(
        {
            "category_id": range(1, len(cats) + 1),
            "category_name": cats["category_name"],
            "product_department_id": cats["product_department_name"].map(dept_id),
        }
    )
    tables["ref.item_category"] = with_standard(category, "PWS", cats["category_name"])
    cat_id = dict(zip(category["category_name"], category["category_id"], strict=True))

    cat_items = content.catalogue
    raw = content.raw_materials
    products = pd.DataFrame(
        {
            "item_code": cat_items["item_code"],
            "item_name": cat_items["item_name"],
            "category_id": cat_items["category_name"].map(cat_id),
            "item_type": cat_items["make_buy_flag"].map(
                {"MAKE": "FINISHED_GOOD", "BUY": "MERCHANDISE"}
            ),
            "make_buy_flag": cat_items["make_buy_flag"],
            "unit_of_measure": "EA",
            "list_price": prices.list_price.loc[cat_items["item_code"], last_month].to_numpy(),
        }
    )
    materials = pd.DataFrame(
        {
            "item_code": raw["item_code"],
            "item_name": raw["item_name"],
            "category_id": raw["category_name"].map(cat_id),
            "item_type": "RAW_MATERIAL",
            "make_buy_flag": "BUY",
            "unit_of_measure": raw["unit_of_measure"],
            "list_price": float("nan"),
        }
    )
    item = pd.concat([products, materials], ignore_index=True)
    item.insert(0, "item_id", range(1, len(item) + 1))
    item["is_active"] = True
    tables["ref.item"] = with_standard(item, "PWS", item["item_code"])

    dep = content.departments[["department_name"]].copy()
    dep.insert(0, "department_id", range(1, len(dep) + 1))
    tables["ref.department"] = with_standard(dep, "REF", dep["department_name"])
    reason = content.reason_codes[["reason_code", "description", "reason_category"]]
    tables["ref.reason_code"] = with_standard(reason, "REF", reason["reason_code"])
    return tables
