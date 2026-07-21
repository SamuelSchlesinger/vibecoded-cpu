#!/usr/bin/env python3
"""Positive and mutation tests for the C256 ULX3S constraint audit."""

from __future__ import annotations

import sys
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPOSITORY_ROOT))

from formal.check_ulx3s_constraints import audit_constraints  # noqa: E402

CONSTRAINTS = REPOSITORY_ROOT / "constraints" / "ulx3s_v20_c256.lpf"


def expect_failure(text: str, expected: str) -> None:
    errors = audit_constraints(text)
    if not errors:
        raise AssertionError(f"mutation unexpectedly passed: {expected}")
    if not any(expected in error for error in errors):
        raise AssertionError(
            f"mutation failed for wrong reason; expected {expected!r}, got {errors!r}"
        )


def replace_once(text: str, old: str, new: str) -> str:
    if text.count(old) != 1:
        raise AssertionError(f"expected one mutation target {old!r}")
    return text.replace(old, new)


def main() -> int:
    text = CONSTRAINTS.read_text(encoding="utf-8")
    baseline = audit_constraints(text)
    if baseline:
        raise AssertionError(f"baseline constraints failed: {baseline!r}")

    expect_failure(
        replace_once(text, 'LOCATE COMP "clk_i" SITE "G2";\n', ""),
        "clk_i: expected exactly one location",
    )
    expect_failure(
        replace_once(
            text,
            'LOCATE COMP "request_valid_i" SITE "B11";',
            'LOCATE COMP "request_valid_i" SITE "C11";',
        ),
        "duplicate physical sites",
    )
    expect_failure(
        replace_once(
            text,
            'LOCATE COMP "provision_share0_byte_i[0]" SITE "N17";',
            'LOCATE COMP "provision_share0_byte_i[0]" SITE "C16";',
        ),
        "physical group changed",
    )
    expect_failure(
        replace_once(
            text,
            'IOBUF PORT "request_valid_i" PULLMODE=DOWN IO_TYPE=LVCMOS33;',
            'IOBUF PORT "request_valid_i" PULLMODE=UP IO_TYPE=LVCMOS33;',
        ),
        "IOBUF policy",
    )
    expect_failure(
        replace_once(
            text,
            'FREQUENCY PORT "clk_i" 25 MHZ;',
            'FREQUENCY PORT "clk_i" 24 MHZ;',
        ),
        "clock frequency constraints",
    )

    print("ulx3s constraint tests: positive design and 5 mutations passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
