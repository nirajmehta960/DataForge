"""Settings models and loaders for config/dfgen.yaml and config/dirty_data.yaml."""

from datetime import date
from pathlib import Path

import yaml
from pydantic import BaseModel, model_validator


class Profile(BaseModel):
    start_date: date
    end_date: date
    base_lines_per_month: int


class PricingSettings(BaseModel):
    selling_annual_drift: float
    cost_annual_drift: float
    freight_annual_drift: float
    wage_annual_drift: float
    expense_annual_drift: float
    cost_monthly_noise: float


class Segment(BaseModel):
    share: float
    lines_per_order: tuple[int, int]
    units_per_line: tuple[int, int]
    repeat_probability: float
    payment_days: int
    payment_type_shares: dict[str, float]


class DemandSettings(BaseModel):
    annual_growth: float
    noise: float
    item_price_exponent: float
    bulky_price_threshold: float
    canceled_share: float
    fraud_share: float
    consumer_discount_line_share: float
    consumer_discount_rate: tuple[float, float]
    volume_discount_rate: tuple[float, float]
    ship_mode_shares: dict[str, float]
    promised_days: dict[str, int]
    segments: dict[str, Segment]

    @model_validator(mode="after")
    def shares_sum_to_one(self) -> "DemandSettings":
        for name, shares in [
            ("segments", [s.share for s in self.segments.values()]),
            ("ship_mode_shares", list(self.ship_mode_shares.values())),
        ]:
            if abs(sum(shares) - 1.0) > 1e-9:
                raise ValueError(f"{name} must sum to 1")
        return self


class FulfilmentSettings(BaseModel):
    backorder_cancel_days: int
    clearance_days_of_supply: int
    clearance_rate: tuple[float, float]
    rop_history_days: int
    safety_stock_days: int
    reorder_quantity_days: int
    opening_stock_days: int
    transfer_weekday: int
    expedite_cost_rate: tuple[float, float]
    expedite_lead_time_factor: float
    handling_days: dict[str, int]
    transit_days: dict[str, list[int]]
    distance_bands_miles: list[float]
    normal_late_share: float
    late_extra_days: tuple[int, int]
    freight_weight_unit_kg: float
    plant_transfer_days: dict[str, int]


class ProcurementSettings(BaseModel):
    split_delivery_share: float
    split_first_share: tuple[float, float]
    split_gap_days: tuple[int, int]
    remainder_cancel_late_days: int
    rejection_line_share: float
    rejection_rate: tuple[float, float]
    late_delay_days: tuple[int, int]
    stand_in_supplier_code: str
    stand_in_cost_share: float


class ManufacturingSettings(BaseModel):
    production_days: int
    yield_rate: tuple[float, float]
    equipment_issue_share: float
    equipment_delay_days: tuple[int, int]
    target_cost_share: float
    raw_material_roq_days: int


class FinanceSettings(BaseModel):
    customer_late_share: float
    customer_late_days: tuple[int, int]
    supplier_invoice_delay_days: tuple[int, int]
    supplier_late_share: float
    supplier_late_days: tuple[int, int]
    invoice_qty_variance_share: float
    invoice_qty_variance_rate: tuple[float, float]
    invoice_price_variance_share: float
    invoice_price_variance_rate: tuple[float, float]
    duplicate_supplier_invoice_share: float
    budget_growth_rate: tuple[float, float]
    expense_noise: float
    dept_monthly_opex_2010: dict[str, dict[str, float]]


class DirtyIssue(BaseModel):
    enabled: bool
    rate: float


class Settings(BaseModel):
    seed: int
    profile_name: str
    profile: Profile
    pricing: PricingSettings
    demand: DemandSettings
    fulfilment: FulfilmentSettings
    procurement: ProcurementSettings
    manufacturing: ManufacturingSettings
    finance: FinanceSettings
    dirty: dict[str, DirtyIssue]


def _read(path: Path) -> dict:
    return yaml.safe_load(path.read_text(encoding="utf-8"))


def load_settings(config_dir: Path, profile: str, seed: int | None) -> Settings:
    """Load and validate the settings files; raises KeyError for an unknown profile."""
    main = _read(config_dir / "dfgen.yaml")
    return Settings(
        seed=main["seed"] if seed is None else seed,
        profile_name=profile,
        profile=main["profiles"][profile],
        pricing=main["pricing"],
        demand=main["demand"],
        fulfilment=main["fulfilment"],
        procurement=main["procurement"],
        manufacturing=main["manufacturing"],
        finance=main["finance"],
        dirty=_read(config_dir / "dirty_data.yaml"),
    )
