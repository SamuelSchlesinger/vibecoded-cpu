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
    BOARD_TOP_MODULE,
    CORE_TOP_MODULE,
    ENTROPY,
    ECP5_TECHNOLOGY,
    GENERIC_TECHNOLOGY,
    ICE40_TECHNOLOGY,
    TECHNOLOGIES,
    TOP_MODULES,
    TOP_PORT_POLICIES,
    audit_design,
    load_design,
)


def expect_failure(
    design: dict[str, Any], technology: str, top_module: str, expected: str
) -> None:
    result = audit_design(design, technology, top_module)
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


def boundary_cell(
    cells: dict[str, dict[str, Any]], hdlname: str
) -> dict[str, Any]:
    matches = [
        cell
        for cell in cells.values()
        if str(cell.get("attributes", {}).get("hdlname", "")).endswith(
            hdlname
        )
    ]
    if len(matches) != 1:
        raise AssertionError(
            f"expected one boundary ending in {hdlname!r}, found {len(matches)}"
        )
    return matches[0]


def share_seed_bit(
    top: dict[str, Any], top_module: str, domain: str
) -> int:
    policy = TOP_PORT_POLICIES[top_module]
    port = next(name for name, (_, _, label) in policy.items() if label == domain)
    bit = top["ports"][port]["bits"][0]
    if not isinstance(bit, int):
        raise AssertionError(f"{top_module}.{port}: non-integer share seed")
    return bit


def public_output_port(top_module: str) -> str:
    if top_module == BOARD_TOP_MODULE:
        return "response_byte_o"
    return "fault_o"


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
    parser.add_argument(
        "--top",
        choices=TOP_MODULES,
        default=CORE_TOP_MODULE,
    )
    args = parser.parse_args()

    design = load_design(args.netlist)
    baseline = audit_design(design, args.technology, args.top)
    if not baseline.ok:
        raise AssertionError(f"baseline netlist failed: {baseline.errors!r}")

    top = design["modules"][args.top]
    cells = top["cells"]
    share0_bank = boundary_cell(cells, "register_file share0_bank")
    share1_bank = boundary_cell(cells, "register_file share1_bank")

    injected_name = "test_forbidden_share_mixer"
    cells[injected_name] = forbidden_mixer(
        args.technology,
        share_seed_bit(top, args.top, "share0"),
        share_seed_bit(top, args.top, "share1"),
        maximum_top_bit(top) + 1,
    )
    expect_failure(
        design, args.technology, args.top, "forbidden sensitive-domain mixing"
    )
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
    expect_failure(
        design, args.technology, args.top, "top contains non-mapped cells"
    )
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
        design,
        args.technology,
        args.top,
        "reachable hierarchy contains non-mapped cells",
    )
    gadget_implementation[nested_name]["type"] = original_nested_type

    original_write_bit = share0_bank["connections"]["write_data_i"][0]
    share0_bank["connections"]["write_data_i"][0] = share1_bank[
        "connections"
    ]["lhs_data_o"][0]
    expect_failure(
        design, args.technology, args.top, "share0_bank.write_data_i"
    )
    share0_bank["connections"]["write_data_i"][0] = original_write_bit

    original_keep = share0_bank["attributes"].pop("keep_hierarchy")
    expect_failure(design, args.technology, args.top, "keep_hierarchy")
    share0_bank["attributes"]["keep_hierarchy"] = original_keep

    public_port = public_output_port(args.top)
    original_public_bit = top["ports"][public_port]["bits"][0]
    top["ports"][public_port]["bits"][0] = share0_bank["connections"][
        "lhs_data_o"
    ][0]
    expect_failure(
        design, args.technology, args.top, f"{args.top}.{public_port}"
    )
    top["ports"][public_port]["bits"][0] = original_public_bit

    top["ports"][public_port]["bits"][0] = share_seed_bit(
        top, args.top, ENTROPY
    )
    expect_failure(
        design, args.technology, args.top, f"{args.top}.{public_port}"
    )
    top["ports"][public_port]["bits"][0] = original_public_bit

    final = audit_design(design, args.technology, args.top)
    if not final.ok:
        raise AssertionError(f"test mutations were not restored: {final.errors!r}")

    print(
        f"netlist separation tests ({args.technology}, {args.top}): "
        "positive design and "
        "7 fail-closed mutations passed"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
