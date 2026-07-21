#!/usr/bin/env python3
from collections import Counter

from z3 import And, Bool, Solver, Xor, sat


def prove_recombination():
    a0, a1, b0, b1, random = (
        Bool(name) for name in ("a0", "a1", "b0", "b1", "random")
    )
    p00 = And(a0, b0)
    p01 = And(a0, b1)
    p10 = And(a1, b0)
    p11 = And(a1, b1)
    u0 = Xor(random, p01)
    u1 = Xor(u0, p10)
    z0 = Xor(p00, random)
    z1 = Xor(u1, p11)
    expected = And(Xor(a0, a1), Xor(b0, b1))

    solver = Solver()
    solver.add(Xor(z0, z1) != expected)
    if solver.check() == sat:
        raise AssertionError(f"masked AND recombination failed: {solver.model()}")


def evaluate(secret_a, secret_b, mask_a, mask_b, random):
    a0 = mask_a
    a1 = secret_a ^ mask_a
    b0 = mask_b
    b1 = secret_b ^ mask_b
    p00 = a0 & b0
    p01 = a0 & b1
    p10 = a1 & b0
    p11 = a1 & b1
    u0 = random ^ p01
    u1 = u0 ^ p10
    z0 = p00 ^ random
    z1 = u1 ^ p11
    return {
        "a_share0": a0,
        "a_share1": a1,
        "b_share0": b0,
        "b_share1": b1,
        "random": random,
        "p00": p00,
        "p01": p01,
        "p10": p10,
        "p11": p11,
        "u0": u0,
        "u1": u1,
        "result_share0": z0,
        "result_share1": z1,
    }


def prove_single_stable_probe_independence():
    distributions = {}
    for secret_a in (0, 1):
        for secret_b in (0, 1):
            per_probe = {}
            for mask_a in (0, 1):
                for mask_b in (0, 1):
                    for random in (0, 1):
                        values = evaluate(
                            secret_a, secret_b, mask_a, mask_b, random
                        )
                        if values["result_share0"] ^ values["result_share1"] != (
                            secret_a & secret_b
                        ):
                            raise AssertionError("truth-table recombination failed")
                        for probe, value in values.items():
                            per_probe.setdefault(probe, Counter())[value] += 1
            distributions[(secret_a, secret_b)] = per_probe

    baseline = distributions[(0, 0)]
    for secrets, per_probe in distributions.items():
        for probe, distribution in per_probe.items():
            if distribution != baseline[probe]:
                raise AssertionError(
                    f"stable probe {probe} depends on secrets {secrets}: "
                    f"{distribution} != {baseline[probe]}"
                )
    return len(baseline)


if __name__ == "__main__":
    prove_recombination()
    probe_count = prove_single_stable_probe_independence()
    print(
        f"z3/probing: masked AND recombination and {probe_count} "
        "single-wire distributions proved"
    )
