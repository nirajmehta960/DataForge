from datetime import date
from pathlib import Path

import pytest

from dfgen.config import load_settings

CONFIG = Path(__file__).parents[1] / "config"


def test_small_profile_loads_with_seed_override():
    settings = load_settings(CONFIG, "small", seed=5)
    assert settings.seed == 5
    assert settings.profile.start_date == date(2010, 1, 1)
    assert settings.profile.end_date == date(2011, 12, 31)


def test_segment_shares_sum_to_one():
    settings = load_settings(CONFIG, "full", seed=None)
    assert sum(s.share for s in settings.demand.segments.values()) == pytest.approx(1.0)


def test_unknown_profile_is_rejected():
    with pytest.raises(KeyError):
        load_settings(CONFIG, "huge", seed=None)


def test_pricing_drift_settings_are_positive():
    pricing = load_settings(CONFIG, "full", seed=None).pricing
    assert pricing.selling_annual_drift > 0
    assert pricing.cost_annual_drift > 0
