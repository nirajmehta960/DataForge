"""Named random streams: one seed, one independent generator per module name."""

import zlib

import numpy as np


class Streams:
    def __init__(self, seed: int) -> None:
        self.seed = seed

    def get(self, name: str) -> np.random.Generator:
        """Return a new generator for the name; call once per stage and reuse the generator."""
        key = (zlib.crc32(name.encode("utf-8")),)
        return np.random.default_rng(np.random.SeedSequence(self.seed, spawn_key=key))
