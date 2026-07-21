#!/usr/bin/env python3
"""Positive and fail-closed tests for the ECP5 planning budget."""

from __future__ import annotations

import sys
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPOSITORY_ROOT))

from formal.check_ecp5_planning import (
    LUT4_LIMIT,
    REGISTER_LIMIT,
    budget_errors,
)
from formal.check_netlist_separation import (
    ECP5_TECHNOLOGY,
    audit_design,
    load_design,
)


def main() -> int:
    if len(sys.argv) != 2:
        raise SystemExit(f"usage: {sys.argv[0]} NETLIST")

    design = load_design(Path(sys.argv[1]))
    audit = audit_design(design, ECP5_TECHNOLOGY)
    if not audit.ok:
        raise AssertionError(f"baseline ECP5 netlist failed: {audit.errors!r}")
    if errors := budget_errors(audit.hierarchy_cell_types):
        raise AssertionError(f"baseline ECP5 budget failed: {errors!r}")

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

    print("ecp5 planning tests: positive design and 2 budget mutations passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
