#!/usr/bin/env python3
"""Conservative logic budget for the mapped C256 ECP5 core."""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPOSITORY_ROOT))

from formal.check_netlist_separation import (
    BOARD_TOP_MODULE,
    CORE_TOP_MODULE,
    ECP5_TECHNOLOGY,
    TOP_MODULES,
    audit_design,
    load_design,
)

# The LFE5U-85 family guide specifies 84k LUTs. Each LUT4 in a PFU slice has a
# paired register. Stay below 70% of both rounded capacities so this pre-route
# gate reserves material routing and share-floorplanning headroom.
ECP5_85_LUT4_CAPACITY = 84_000
ECP5_85_REGISTER_CAPACITY = 84_000
ECP5_85_MAX_IO = 365
BOARD_TRANSPORT_PORT_BITS = 50
PLANNING_PERCENT = 70
LUT4_LIMIT = ECP5_85_LUT4_CAPACITY * PLANNING_PERCENT // 100
REGISTER_LIMIT = ECP5_85_REGISTER_CAPACITY * PLANNING_PERCENT // 100


def budget_errors(cell_types: dict[str, int]) -> list[str]:
    errors: list[str] = []
    for cell_type, limit in (
        ("LUT4", LUT4_LIMIT),
        ("TRELLIS_FF", REGISTER_LIMIT),
    ):
        count = cell_types.get(cell_type)
        if not isinstance(count, int) or count < 0:
            errors.append(f"missing or invalid {cell_type} count")
        elif count > limit:
            errors.append(
                f"{cell_type} planning budget exceeded: {count} > {limit}"
            )
    return errors


def interface_errors(port_bits: int, top_module: str) -> list[str]:
    if top_module == BOARD_TOP_MODULE and port_bits != BOARD_TRANSPORT_PORT_BITS:
        return [
            f"{top_module} physical boundary changed: "
            f"{port_bits} != {BOARD_TRANSPORT_PORT_BITS} port bits"
        ]
    if top_module != CORE_TOP_MODULE and port_bits > ECP5_85_MAX_IO:
        return [
            f"{top_module} package I/O budget exceeded: "
            f"{port_bits} > {ECP5_85_MAX_IO}"
        ]
    return []


def top_port_bits(
    design: dict[str, object], top_module: str = CORE_TOP_MODULE
) -> int:
    modules = design.get("modules")
    if not isinstance(modules, dict):
        raise ValueError("missing modules")
    top = modules.get(top_module)
    if not isinstance(top, dict):
        raise ValueError(f"missing top module {top_module}")
    ports = top.get("ports")
    if not isinstance(ports, dict):
        raise ValueError(f"{top_module}: missing ports")
    return sum(
        len(details.get("bits", []))
        for details in ports.values()
        if isinstance(details, dict)
    )


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Check the conservative ECP5-85 logic planning budget"
    )
    parser.add_argument("netlist", type=Path)
    parser.add_argument(
        "--top",
        choices=TOP_MODULES,
        default=CORE_TOP_MODULE,
    )
    args = parser.parse_args(argv)

    try:
        design = load_design(args.netlist)
        audit = audit_design(design, ECP5_TECHNOLOGY, args.top)
        port_bits = top_port_bits(design, args.top)
    except (OSError, ValueError) as error:
        print(f"ecp5 planning: unable to inspect netlist: {error}", file=sys.stderr)
        return 2

    if not audit.ok:
        print("ecp5 planning: structural audit failed", file=sys.stderr)
        for error in audit.errors:
            print(f"  - {error}", file=sys.stderr)
        return 1

    errors = budget_errors(audit.hierarchy_cell_types)
    errors += interface_errors(port_bits, args.top)
    if errors:
        print("ecp5 planning: FAILED", file=sys.stderr)
        for error in errors:
            print(f"  - {error}", file=sys.stderr)
        return 1

    lut4s = audit.hierarchy_cell_types["LUT4"]
    registers = audit.hierarchy_cell_types["TRELLIS_FF"]
    print(
        "ecp5 planning: "
        f"LUT4={lut4s}/{LUT4_LIMIT}, "
        f"TRELLIS_FF={registers}/{REGISTER_LIMIT} "
        f"({PLANNING_PERCENT}% of ECP5-85 rounded capacities)"
    )
    if args.top == CORE_TOP_MODULE and port_bits > ECP5_85_MAX_IO:
        print(
            "ecp5 interface: "
            f"{port_bits} raw port bits exceed {ECP5_85_MAX_IO} package I/O; "
            "a narrow FPGA shell is required"
        )
    elif args.top == BOARD_TOP_MODULE:
        print(
            f"ecp5 interface ({args.top}): "
            f"exact {port_bits}-bit physical boundary; "
            "48 exposed GPIO plus onboard clock/reset"
        )
    else:
        print(
            f"ecp5 interface ({args.top}): "
            f"{port_bits}/{ECP5_85_MAX_IO} package I/O "
            "before board pin reservations"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
