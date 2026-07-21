#!/usr/bin/env python3
"""Positive and mutation tests for the C256 Board v0 definition."""

from __future__ import annotations

import copy
import sys
import tomllib
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPOSITORY_ROOT))

from formal.check_c256_board import audit_board, audit_manifest  # noqa: E402

MANIFEST = REPOSITORY_ROOT / "boards" / "c256-v0" / "board.toml"
PIN_FACTS = REPOSITORY_ROOT / "boards" / "c256-v0" / "selected-package-pins.csv"
CONSTRAINTS = REPOSITORY_ROOT / "constraints" / "c256_v0.lpf"


def expect_manifest_failure(
    board: dict[str, object], pin_facts: str, expected: str
) -> None:
    errors = audit_manifest(board, pin_facts)
    if not errors:
        raise AssertionError(f"mutation unexpectedly passed: {expected}")
    if not any(expected in error for error in errors):
        raise AssertionError(
            f"mutation failed for wrong reason; expected {expected!r}, got {errors!r}"
        )


def main() -> int:
    board = tomllib.loads(MANIFEST.read_text(encoding="utf-8"))
    pin_facts = PIN_FACTS.read_text(encoding="utf-8")
    constraints = CONSTRAINTS.read_text(encoding="utf-8")
    baseline = audit_board(board, pin_facts, constraints)
    if baseline:
        raise AssertionError(f"baseline board definition failed: {baseline!r}")

    missing_signal = copy.deepcopy(board)
    missing_signal["groups"][-1]["signals"].pop()  # type: ignore[index]
    missing_signal["groups"][-1]["pins"].pop()  # type: ignore[index]
    expect_manifest_failure(missing_signal, pin_facts, "missing top-level signals")

    duplicate_pin = copy.deepcopy(board)
    duplicate_pin["groups"][-1]["pins"][-1] = "M5"  # type: ignore[index]
    expect_manifest_failure(duplicate_pin, pin_facts, "duplicate FPGA package pins")

    collapsed_bank = copy.deepcopy(board)
    collapsed_bank["groups"][-2]["bank"] = 0  # type: ignore[index]
    expect_manifest_failure(collapsed_bank, pin_facts, "bank 0 != 2")

    wrong_domain = copy.deepcopy(board)
    wrong_domain["groups"][-2]["domain"] = "share1"  # type: ignore[index]
    wrong_domain["groups"][-2]["bank"] = 6  # type: ignore[index]
    expect_manifest_failure(wrong_domain, pin_facts, "domain 'share1' != required 'share0'")

    wrong_clock = copy.deepcopy(board)
    wrong_clock["groups"][0]["pins"][0] = "A7"  # type: ignore[index]
    expect_manifest_failure(wrong_clock, pin_facts, "clk_i location changed")

    missing_return = copy.deepcopy(board)
    missing_return["groups"][2]["ground_pins"].pop()  # type: ignore[index]
    expect_manifest_failure(missing_return, pin_facts, "connector grounds are not interleaved")

    changed_frequency = copy.deepcopy(board)
    changed_frequency["board"]["clock_mhz"] = 24.0  # type: ignore[index]
    expect_manifest_failure(changed_frequency, pin_facts, "board identity changed")

    mutated_pin_facts = pin_facts.replace("A10,0,0,63,A", "A10,1,0,63,A", 1)
    expect_manifest_failure(board, mutated_pin_facts, "package-pin snapshot changed")

    drifted_constraints = constraints.replace(
        'LOCATE COMP "clk_i" SITE "A10";',
        'LOCATE COMP "clk_i" SITE "A11";',
        1,
    )
    errors = audit_board(board, pin_facts, drifted_constraints)
    if "generated LPF differs from the checked-in constraints" not in errors:
        raise AssertionError(f"LPF drift failed for wrong reason: {errors!r}")

    print("c256 board tests: positive definition and 9 mutations passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
