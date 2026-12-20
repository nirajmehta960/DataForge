"""Shared fixtures: the small profile, built once per session."""

from pathlib import Path

import pytest

ROOT = Path(__file__).parents[1]
CONFIG = ROOT / "config"


@pytest.fixture(scope="session")
def small_settings():
    from dfgen.config import load_settings

    return load_settings(CONFIG, "small", seed=1)


@pytest.fixture(scope="session")
def content():
    from dfgen.content import load_content

    return load_content(CONFIG)


@pytest.fixture(scope="session")
def price_book(small_settings, content):
    from dfgen.prices import build_price_book
    from dfgen.rng import Streams

    return build_price_book(small_settings, content, Streams(small_settings.seed))


@pytest.fixture(scope="session")
def master(small_settings, content, price_book):
    from dfgen.master import build_master

    return build_master(small_settings, content, price_book)


def _demand(settings, content, master, prices):
    from dfgen.demand import generate_demand
    from dfgen.rng import Streams

    return generate_demand(settings, content, master, prices, Streams(settings.seed))


@pytest.fixture(scope="session")
def demand(small_settings, content, master, price_book):
    return _demand(small_settings, content, master, price_book)


@pytest.fixture(scope="session")
def demand_again(small_settings, content, master, price_book):
    return _demand(small_settings, content, master, price_book)


def _simulate(settings, master, prices, demand):
    from dfgen.rng import Streams
    from dfgen.sim.engine import simulate

    return simulate(settings, master, prices, demand, Streams(settings.seed))


@pytest.fixture(scope="session")
def result(small_settings, master, price_book, demand):
    return _simulate(small_settings, master, price_book, demand)


@pytest.fixture(scope="session")
def result_again(small_settings, master, price_book, demand):
    return _simulate(small_settings, master, price_book, demand)
