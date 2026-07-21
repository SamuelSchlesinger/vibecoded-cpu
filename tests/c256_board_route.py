#!/usr/bin/env python3
"""Positive and mutation tests for the C256 Board v0 route-report audit."""

from __future__ import annotations

import copy
import sys
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPOSITORY_ROOT))

from formal.check_c256_board_route import (  # noqa: E402
    EXPECTED_UTILIZATION,
    TARGET_FREQUENCY_MHZ,
    audit_pack_report,
    audit_report,
)


def endpoint(cell: str, port: str, x: int, y: int) -> dict[str, object]:
    return {"cell": cell, "port": port, "loc": [x, y]}


def baseline_report() -> dict[str, object]:
    utilization = {
        name: {"used": used, "available": available}
        for name, (used, available) in EXPECTED_UTILIZATION.items()
    }
    return {
        "utilization": utilization,
        "fmax": {
            "clk_i$TRELLIS_IO_IN": {
                "achieved": 25.5,
                "constraint": TARGET_FREQUENCY_MHZ,
            }
        },
        "critical_paths": [
            {
                "from": "posedge clk_i$TRELLIS_IO_IN",
                "to": "posedge clk_i$TRELLIS_IO_IN",
                "path": [
                    {
                        "type": "clk-to-q",
                        "delay": 0.5,
                        "from": endpoint("source", "Q", 1, 2),
                        "to": endpoint("source", "Q", 1, 2),
                    },
                    {
                        "type": "routing",
                        "delay": 3.0,
                        "from": endpoint("source", "Q", 1, 2),
                        "to": endpoint("sink", "A", 3, 4),
                        "net": "critical_net",
                        "sources": ["rtl/example.sv:1.1-1.2"],
                    },
                    {
                        "type": "setup",
                        "delay": 0.2,
                        "from": endpoint("sink", "A", 3, 4),
                        "to": endpoint("sink", "A", 3, 4),
                    },
                ],
            }
        ],
    }


def baseline_pack_report() -> dict[str, object]:
    return {
        "utilization": {
            name: {"used": used, "available": available}
            for name, (used, available) in EXPECTED_UTILIZATION.items()
        },
        "fmax": {},
        "critical_paths": [],
    }


def expect_failure(
    report: dict[str, object], expected: str, *, require_fmax: bool = False
) -> None:
    errors, _, _ = audit_report(report, require_fmax=require_fmax)
    if not errors:
        raise AssertionError(f"mutation unexpectedly passed: {expected}")
    if not any(expected in error for error in errors):
        raise AssertionError(
            f"mutation failed for wrong reason; expected {expected!r}, "
            f"got {errors!r}"
        )


def main() -> int:
    baseline = baseline_report()
    errors, achieved, clock = audit_report(baseline, require_fmax=True)
    if errors:
        raise AssertionError(f"baseline report failed: {errors!r}")
    if achieved != 25.5 or clock != "clk_i$TRELLIS_IO_IN":
        raise AssertionError("baseline route summary changed")
    pack_baseline = baseline_pack_report()
    if errors := audit_pack_report(pack_baseline):
        raise AssertionError(f"baseline pack report failed: {errors!r}")

    missing_resource = copy.deepcopy(baseline)
    del missing_resource["utilization"]["TRELLIS_IO"]  # type: ignore[index]
    expect_failure(missing_resource, "missing utilization entry TRELLIS_IO")

    changed_inventory = copy.deepcopy(baseline)
    changed_inventory["utilization"]["TRELLIS_COMB"]["used"] += 1  # type: ignore[index]
    expect_failure(changed_inventory, "TRELLIS_COMB use changed")

    extra_clock = copy.deepcopy(baseline)
    extra_clock["fmax"]["unexpected"] = {  # type: ignore[index]
        "achieved": 30.0,
        "constraint": TARGET_FREQUENCY_MHZ,
    }
    expect_failure(extra_clock, "exactly one routed clock")

    wrong_constraint = copy.deepcopy(baseline)
    wrong_clock = wrong_constraint["fmax"]["clk_i$TRELLIS_IO_IN"]  # type: ignore[index]
    wrong_clock["constraint"] = 24.0  # type: ignore[index]
    expect_failure(wrong_constraint, "clock constraint changed")

    no_paths = copy.deepcopy(baseline)
    no_paths["critical_paths"] = []
    expect_failure(no_paths, "missing routed critical paths")

    bad_routing_segment = copy.deepcopy(baseline)
    bad_path = bad_routing_segment["critical_paths"][0]["path"]  # type: ignore[index]
    del bad_path[1]["net"]  # type: ignore[index]
    expect_failure(bad_routing_segment, "invalid routing net")

    timing_failure = copy.deepcopy(baseline)
    timing_clock = timing_failure["fmax"]["clk_i$TRELLIS_IO_IN"]  # type: ignore[index]
    timing_clock["achieved"] = 24.99  # type: ignore[index]
    errors, _, _ = audit_report(timing_failure)
    if errors:
        raise AssertionError(f"non-strict route audit rejected timing miss: {errors!r}")
    expect_failure(timing_failure, "timing closure failed", require_fmax=True)

    routed_pack = copy.deepcopy(pack_baseline)
    routed_pack["fmax"] = baseline["fmax"]
    errors = audit_pack_report(routed_pack)
    if not any("unexpectedly contains routed clocks" in error for error in errors):
        raise AssertionError(f"routed pack mutation failed for wrong reason: {errors!r}")

    print("c256 board route tests: pack/route reports and 8 mutations passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
