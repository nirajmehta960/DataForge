from dfgen.rng import Streams


def test_same_seed_and_name_give_same_numbers():
    a = Streams(7).get("demand.orders").integers(0, 1_000_000, 5)
    b = Streams(7).get("demand.orders").integers(0, 1_000_000, 5)
    assert a.tolist() == b.tolist()


def test_different_names_give_different_numbers():
    a = Streams(7).get("demand.orders").integers(0, 1_000_000, 5)
    b = Streams(7).get("sim.engine").integers(0, 1_000_000, 5)
    assert a.tolist() != b.tolist()
