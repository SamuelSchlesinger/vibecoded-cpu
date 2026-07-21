#!/usr/bin/env python3
"""Positive and mutation tests for the post-synthesis separation audit."""

from __future__ import annotations

import argparse
import sys
from pathlib import Path
from typing import Any

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPOSITORY_ROOT))

from formal.check_netlist_separation import (
    ECP5_TECHNOLOGY,
    GENERIC_TECHNOLOGY,
    ICE40_TECHNOLOGY,
    TECHNOLOGIES,
    audit_design,
    load_design,
)


def expect_failure(
    design: dict[str, Any], technology: str, expected: str
) -> None:
    result = audit_design(design, technology)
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


def forbidden_mixer(
    technology: str, share0_bit: int, share1_bit: int, output_bit: int
) -> dict[str, Any]:
    common = {
        "hide_name": 0,
        "attributes": {"src": "tests/netlist_separation.py"},
    }
    if technology == GENERIC_TECHNOLOGY:
        return common | {
            "type": "$_AND_",
            "parameters": {},
            "port_directions": {"A": "input", "B": "input", "Y": "output"},
            "connections": {
                "A": [share0_bit],
                "B": [share1_bit],
                "Y": [output_bit],
            },
        }
    if technology == ICE40_TECHNOLOGY:
        return common | {
            "type": "SB_LUT4",
            "parameters": {"LUT_INIT": "1000000000000000"},
            "port_directions": {
                "I0": "input",
                "I1": "input",
                "I2": "input",
                "I3": "input",
                "O": "output",
            },
            "connections": {
                "I0": [share0_bit],
                "I1": [share1_bit],
                "I2": ["0"],
                "I3": ["0"],
                "O": [output_bit],
            },
        }
    if technology == ECP5_TECHNOLOGY:
        return common | {
            "type": "LUT4",
            "parameters": {"INIT": "1000000000000000"},
            "port_directions": {
                "A": "input",
                "B": "input",
                "C": "input",
                "D": "input",
                "Z": "output",
            },
            "connections": {
                "A": [share0_bit],
                "B": [share1_bit],
                "C": ["0"],
                "D": ["0"],
                "Z": [output_bit],
            },
        }
    raise ValueError(f"unsupported mapping technology: {technology}")


def unclassified_cell_type(technology: str) -> str:
    if technology not in TECHNOLOGIES:
        raise ValueError(f"unsupported mapping technology: {technology}")
    return "$c256_unclassified"


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Mutation tests for the C256 share-separation audit"
    )
    parser.add_argument("netlist", type=Path)
    parser.add_argument(
        "--technology",
        choices=TECHNOLOGIES,
        default=GENERIC_TECHNOLOGY,
    )
    args = parser.parse_args()

    design = load_design(args.netlist)
    baseline = audit_design(design, args.technology)
    if not baseline.ok:
        raise AssertionError(f"baseline netlist failed: {baseline.errors!r}")

    top = design["modules"]["c256_masked_core"]
    cells = top["cells"]
    share0_bank = cells["register_file.share0_bank"]
    share1_bank = cells["register_file.share1_bank"]

    injected_name = "test_forbidden_share_mixer"
    cells[injected_name] = forbidden_mixer(
        args.technology,
        share0_bank["connections"]["lhs_data_o"][0],
        share1_bank["connections"]["lhs_data_o"][0],
        maximum_top_bit(top) + 1,
    )
    expect_failure(design, args.technology, "forbidden share mixing")
    del cells[injected_name]

    unmapped_name = "test_unclassified_mapped_cell"
    cells[unmapped_name] = {
        "hide_name": 0,
        "type": unclassified_cell_type(args.technology),
        "parameters": {},
        "attributes": {"src": "tests/netlist_separation.py"},
        "port_directions": {"A": "input", "Y": "output"},
        "connections": {
            "A": ["0"],
            "Y": [maximum_top_bit(top) + 1],
        },
    }
    expect_failure(design, args.technology, "top contains non-mapped cells")
    del cells[unmapped_name]

    gadget_implementation = design["modules"]["c256_masked_and"]["cells"]
    nested_name, nested_cell = next(
        (name, cell)
        for name, cell in gadget_implementation.items()
        if cell["type"] != "$scopeinfo"
    )
    original_nested_type = nested_cell["type"]
    nested_cell["type"] = unclassified_cell_type(args.technology)
    expect_failure(
        design, args.technology, "reachable hierarchy contains non-mapped cells"
    )
    gadget_implementation[nested_name]["type"] = original_nested_type

    original_write_bit = share0_bank["connections"]["write_data_i"][0]
    share0_bank["connections"]["write_data_i"][0] = share1_bank[
        "connections"
    ]["lhs_data_o"][0]
    expect_failure(design, args.technology, "share0_bank.write_data_i")
    share0_bank["connections"]["write_data_i"][0] = original_write_bit

    original_keep = share0_bank["attributes"].pop("keep_hierarchy")
    expect_failure(design, args.technology, "keep_hierarchy")
    share0_bank["attributes"]["keep_hierarchy"] = original_keep

    original_fault_bit = top["ports"]["fault_o"]["bits"][0]
    top["ports"]["fault_o"]["bits"][0] = share0_bank["connections"][
        "lhs_data_o"
    ][0]
    expect_failure(design, args.technology, "c256_masked_core.fault_o")
    top["ports"]["fault_o"]["bits"][0] = original_fault_bit

    final = audit_design(design, args.technology)
    if not final.ok:
        raise AssertionError(f"test mutations were not restored: {final.errors!r}")

    print(
        f"netlist separation tests ({args.technology}): positive design and "
        "6 fail-closed mutations passed"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
