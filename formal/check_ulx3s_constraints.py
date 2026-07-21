#!/usr/bin/env python3
"""Fail-closed audit of the exact C256 ULX3S physical interface."""

from __future__ import annotations

import argparse
import re
import sys
from collections import Counter
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPOSITORY_ROOT))

from formal.check_netlist_separation import (  # noqa: E402
    BOARD_TOP_MODULE,
    BOARD_TOP_PORT_POLICY,
)

LOCATE_RE = re.compile(
    r'^\s*LOCATE\s+COMP\s+"([^"]+)"\s+SITE\s+"([^"]+)"\s*;'
)
IOBUF_RE = re.compile(r'^\s*IOBUF\s+PORT\s+"([^"]+)"\s+(.+?)\s*;')
ATTRIBUTE_RE = re.compile(r"([A-Z_]+)=([A-Za-z0-9.]+)")
FREQUENCY_RE = re.compile(
    r'^\s*FREQUENCY\s+PORT\s+"([^"]+)"\s+([0-9.]+)\s+MHZ\s*;'
)

PIN_GROUPS = {
    "request": (
        ("request_valid_i", "request_ready_o")
        + tuple(f"request_byte_i[{index}]" for index in range(8)),
        ("B11", "C11", "A10", "A11", "A9", "B10", "B9", "C10", "A7", "A8"),
    ),
    "response": (
        ("response_valid_o", "response_ready_i")
        + tuple(f"response_byte_o[{index}]" for index in range(8)),
        ("C8", "B8", "C6", "C7", "A6", "B6", "A4", "A5", "A2", "B1"),
    ),
    "entropy": (
        ("random_byte_valid_i", "random_byte_ready_o")
        + tuple(f"random_byte_i[{index}]" for index in range(8)),
        ("C4", "B4", "F4", "E3", "G3", "F3", "H4", "G5", "U18", "U17"),
    ),
    "share0": (
        tuple(f"provision_share0_byte_i[{index}]" for index in range(8)),
        ("N17", "P16", "N16", "M17", "L16", "L17", "H18", "H17"),
    ),
    "share1": (
        tuple(f"provision_share1_byte_i[{index}]" for index in range(8)),
        ("F17", "G18", "D18", "E17", "C18", "D17", "B15", "C15"),
    ),
    "provision_control": (
        ("provision_byte_valid_i", "provision_byte_ready_o"),
        ("B17", "C17"),
    ),
}

EXPECTED_LOCATIONS = {"clk_i": "G2", "rst_ni": "D6"}
for _, (signals, sites) in PIN_GROUPS.items():
    EXPECTED_LOCATIONS.update(zip(signals, sites, strict=True))


def expanded_ports() -> dict[str, str]:
    ports: dict[str, str] = {}
    for name, (direction, width, _) in BOARD_TOP_PORT_POLICY.items():
        if width == 1:
            ports[name] = direction
        else:
            for index in range(width):
                ports[f"{name}[{index}]"] = direction
    return ports


EXPECTED_PORTS = expanded_ports()


def expected_iobuf(signal: str) -> dict[str, str]:
    if signal == "clk_i":
        pullmode = "NONE"
    elif signal == "rst_ni":
        pullmode = "UP"
    elif EXPECTED_PORTS[signal] == "input":
        pullmode = "DOWN"
    else:
        pullmode = "NONE"
    attributes = {"PULLMODE": pullmode, "IO_TYPE": "LVCMOS33"}
    if EXPECTED_PORTS[signal] == "output":
        attributes["DRIVE"] = "4"
    return attributes


def audit_constraints(text: str) -> list[str]:
    errors: list[str] = []
    locations: list[tuple[str, str]] = []
    iobufs: list[tuple[str, dict[str, str]]] = []
    frequencies: list[tuple[str, float]] = []
    for line in text.splitlines():
        if match := LOCATE_RE.match(line):
            locations.append((match.group(1), match.group(2)))
        if match := IOBUF_RE.match(line):
            iobufs.append(
                (match.group(1), dict(ATTRIBUTE_RE.findall(match.group(2))))
            )
        if match := FREQUENCY_RE.match(line):
            frequencies.append((match.group(1), float(match.group(2))))

    location_counts = Counter(signal for signal, _ in locations)
    iobuf_counts = Counter(signal for signal, _ in iobufs)
    for signal in sorted(EXPECTED_PORTS):
        if location_counts[signal] != 1:
            errors.append(
                f"{signal}: expected exactly one location, found "
                f"{location_counts[signal]}"
            )
        if iobuf_counts[signal] != 1:
            errors.append(
                f"{signal}: expected exactly one IOBUF policy, found "
                f"{iobuf_counts[signal]}"
            )

    unexpected_locations = sorted(set(location_counts) - set(EXPECTED_PORTS))
    unexpected_iobufs = sorted(set(iobuf_counts) - set(EXPECTED_PORTS))
    if unexpected_locations:
        errors.append("unexpected located ports: " + ", ".join(unexpected_locations))
    if unexpected_iobufs:
        errors.append("unexpected IOBUF ports: " + ", ".join(unexpected_iobufs))

    location_map = dict(locations)
    for signal, expected_site in EXPECTED_LOCATIONS.items():
        actual_site = location_map.get(signal)
        if actual_site is not None and actual_site != expected_site:
            errors.append(
                f"{signal}: physical group changed: {actual_site} != {expected_site}"
            )
    site_counts = Counter(site for _, site in locations)
    duplicate_sites = sorted(site for site, count in site_counts.items() if count > 1)
    if duplicate_sites:
        errors.append("duplicate physical sites: " + ", ".join(duplicate_sites))

    iobuf_map = dict(iobufs)
    for signal in sorted(EXPECTED_PORTS):
        actual = iobuf_map.get(signal)
        expected = expected_iobuf(signal)
        if actual is not None and actual != expected:
            errors.append(f"{signal}: IOBUF policy {actual!r} != {expected!r}")

    if frequencies != [("clk_i", 25.0)]:
        errors.append(
            f"clock frequency constraints {frequencies!r} != [('clk_i', 25.0)]"
        )
    if len(locations) != 50:
        errors.append(f"physical port count changed: {len(locations)} != 50")
    return errors


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Audit exact C256 ULX3S pin, I/O, and clock constraints"
    )
    parser.add_argument("constraints", type=Path)
    args = parser.parse_args(argv)
    try:
        errors = audit_constraints(args.constraints.read_text(encoding="utf-8"))
    except OSError as error:
        print(f"ulx3s constraints: unable to read constraints: {error}", file=sys.stderr)
        return 2
    if errors:
        print("ulx3s constraints: FAILED", file=sys.stderr)
        for error in errors:
            print(f"  - {error}", file=sys.stderr)
        return 1
    print(
        "ulx3s constraints: exact 50-bit boundary, 25 MHz clock, "
        "inactive pulls, and separated header groups passed"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
