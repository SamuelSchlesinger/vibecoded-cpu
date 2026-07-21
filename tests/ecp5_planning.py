#!/usr/bin/env python3
"""Positive and fail-closed tests for the ECP5 planning budget."""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPOSITORY_ROOT))

from formal.check_ecp5_planning import (
    BOARD_TRANSPORT_PORT_BITS,
    ECP5_85_MAX_IO,
    LUT4_LIMIT,
    REGISTER_LIMIT,
    budget_errors,
    interface_errors,
    top_port_bits,
)
from formal.check_netlist_separation import (
    BOARD_TOP_MODULE,
    CORE_TOP_MODULE,
    ECP5_TECHNOLOGY,
    TOP_MODULES,
    audit_design,
    load_design,
)


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Positive and fail-closed ECP5 planning tests"
    )
    parser.add_argument("netlist", type=Path)
    parser.add_argument(
        "--top", choices=TOP_MODULES, default=CORE_TOP_MODULE
    )
    args = parser.parse_args()

    design = load_design(args.netlist)
    audit = audit_design(design, ECP5_TECHNOLOGY, args.top)
    if not audit.ok:
        raise AssertionError(f"baseline ECP5 netlist failed: {audit.errors!r}")
    if errors := budget_errors(audit.hierarchy_cell_types):
        raise AssertionError(f"baseline ECP5 budget failed: {errors!r}")
    port_bits = top_port_bits(design, args.top)
    if errors := interface_errors(port_bits, args.top):
        raise AssertionError(f"baseline ECP5 interface failed: {errors!r}")

    excess_luts = audit.hierarchy_cell_types | {"LUT4": LUT4_LIMIT + 1}
    if not any(
        "LUT4 planning budget exceeded" in error
        for error in budget_errors(excess_luts)
    ):
        raise AssertionError("excess-LUT mutation unexpectedly passed")

    excess_registers = audit.hierarchy_cell_types | {
        "TRELLIS_FF": REGISTER_LIMIT + 1
    }
    if not any(
        "TRELLIS_FF planning budget exceeded" in error
        for error in budget_errors(excess_registers)
    ):
        raise AssertionError("excess-register mutation unexpectedly passed")

    mutation_count = 2
    if args.top == BOARD_TOP_MODULE:
        io_errors = interface_errors(BOARD_TRANSPORT_PORT_BITS + 1, args.top)
        if not any("physical boundary changed" in error for error in io_errors):
            raise AssertionError("changed-board-boundary mutation unexpectedly passed")
        mutation_count += 1
    elif args.top != CORE_TOP_MODULE:
        io_errors = interface_errors(ECP5_85_MAX_IO + 1, args.top)
        if not any("package I/O budget exceeded" in error for error in io_errors):
            raise AssertionError("excess-I/O mutation unexpectedly passed")
        mutation_count += 1

    print(
        f"ecp5 planning tests ({args.top}): positive design and "
        f"{mutation_count} budget mutations passed"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
