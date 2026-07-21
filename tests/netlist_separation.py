#!/usr/bin/env python3
"""Positive and mutation tests for the post-synthesis separation audit."""

from __future__ import annotations

import sys
from pathlib import Path
from typing import Any

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPOSITORY_ROOT))

from formal.check_netlist_separation import audit_design, load_design


def expect_failure(design: dict[str, Any], expected: str) -> None:
    result = audit_design(design)
    if result.ok:
        raise AssertionError(f"mutation unexpectedly passed: {expected}")
    if not any(expected in error for error in result.errors):
        raise AssertionError(
            f"mutation failed for the wrong reason; expected {expected!r}, "
            f"received {result.errors!r}"
        )


def maximum_top_bit(top: dict[str, Any]) -> int:
    bits: list[int] = []
    for details in top["ports"].values():
        bits.extend(bit for bit in details["bits"] if isinstance(bit, int))
    for cell in top["cells"].values():
        for connection in cell["connections"].values():
            bits.extend(bit for bit in connection if isinstance(bit, int))
    return max(bits)


def main() -> int:
    if len(sys.argv) != 2:
        print(f"usage: {sys.argv[0]} NETLIST.json", file=sys.stderr)
        return 2

    design = load_design(Path(sys.argv[1]))
    baseline = audit_design(design)
    if not baseline.ok:
        raise AssertionError(f"baseline netlist failed: {baseline.errors!r}")

    top = design["modules"]["c256_masked_core"]
    cells = top["cells"]
    share0_bank = cells["register_file.share0_bank"]
    share1_bank = cells["register_file.share1_bank"]

    injected_name = "test_forbidden_share_mixer"
    cells[injected_name] = {
        "hide_name": 0,
        "type": "$_AND_",
        "parameters": {},
        "attributes": {"src": "tests/netlist_separation.py"},
        "port_directions": {"A": "input", "B": "input", "Y": "output"},
        "connections": {
            "A": [share0_bank["connections"]["lhs_data_o"][0]],
            "B": [share1_bank["connections"]["lhs_data_o"][0]],
            "Y": [maximum_top_bit(top) + 1],
        },
    }
    expect_failure(design, "forbidden share mixing")
    del cells[injected_name]

    original_write_bit = share0_bank["connections"]["write_data_i"][0]
    share0_bank["connections"]["write_data_i"][0] = share1_bank[
        "connections"
    ]["lhs_data_o"][0]
    expect_failure(design, "share0_bank.write_data_i")
    share0_bank["connections"]["write_data_i"][0] = original_write_bit

    original_keep = share0_bank["attributes"].pop("keep_hierarchy")
    expect_failure(design, "keep_hierarchy")
    share0_bank["attributes"]["keep_hierarchy"] = original_keep

    original_fault_bit = top["ports"]["fault_o"]["bits"][0]
    top["ports"]["fault_o"]["bits"][0] = share0_bank["connections"][
        "lhs_data_o"
    ][0]
    expect_failure(design, "c256_masked_core.fault_o")
    top["ports"]["fault_o"]["bits"][0] = original_fault_bit

    final = audit_design(design)
    if not final.ok:
        raise AssertionError(f"test mutations were not restored: {final.errors!r}")

    print(
        "netlist separation tests: positive design and 4 fail-closed "
        "mutations passed"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
