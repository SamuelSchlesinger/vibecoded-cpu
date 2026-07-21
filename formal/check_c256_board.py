#!/usr/bin/env python3
"""Validate and render the frozen C256 Board v0 physical boundary."""

from __future__ import annotations

import argparse
import csv
import hashlib
import io
import sys
import tomllib
from collections import Counter
from pathlib import Path
from typing import Any

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPOSITORY_ROOT))

from formal.check_netlist_separation import BOARD_TOP_PORT_POLICY  # noqa: E402

EXPECTED_BOARD = {
    "name": "C256 Board v0",
    "fpga": "LFE5U-85F-6BG381C",
    "device": "LFE5U-85F",
    "package": "CABGA381",
    "speed": 6,
    "clock_mhz": 25.0,
    "io_standard": "LVCMOS33",
}
EXPECTED_DOMAIN_BANKS = {
    "public_control": 0,
    "share0": 2,
    "share1": 6,
    "entropy": 7,
}
EXPECTED_GROUPS = (
    "onboard",
    "provision_control",
    "request",
    "response",
    "entropy",
    "share0",
    "share1",
)
GROUP_KEYS = {
    "name",
    "domain",
    "bank",
    "connector",
    "signals",
    "pins",
    "connector_pins",
    "ground_pins",
}
PIN_COLUMNS = ("pin", "bank", "row", "col", "pio", "function")
PIN_FACTS_SHA256 = "d19fae6d7c526105a2b5a50e3b0fa08631c6f288ec05a0536324c16c4777fec8"
SYSCONFIG = (
    "SYSCONFIG CONFIG_IOVOLTAGE=3.3 COMPRESS_CONFIG=ON "
    "MCCLK_FREQ=62 SLAVE_SPI_PORT=DISABLE MASTER_SPI_PORT=ENABLE "
    "SLAVE_PARALLEL_PORT=DISABLE;"
)


def expanded_ports() -> dict[str, tuple[str, str]]:
    ports: dict[str, tuple[str, str]] = {}
    for name, (direction, width, sensitive_domain) in BOARD_TOP_PORT_POLICY.items():
        if sensitive_domain is not None:
            domain = sensitive_domain
        elif name.startswith("random_byte"):
            domain = "entropy"
        else:
            domain = "public_control"
        if width == 1:
            ports[name] = (direction, domain)
        else:
            for index in range(width):
                ports[f"{name}[{index}]"] = (direction, domain)
    return ports


EXPECTED_PORTS = expanded_ports()


def parse_pin_facts(text: str) -> tuple[list[dict[str, Any]], list[str]]:
    errors: list[str] = []
    digest = hashlib.sha256(text.encode("utf-8")).hexdigest()
    if digest != PIN_FACTS_SHA256:
        errors.append(f"selected package-pin snapshot changed: {digest}")
    reader = csv.DictReader(io.StringIO(text))
    if tuple(reader.fieldnames or ()) != PIN_COLUMNS:
        errors.append(
            f"package-pin columns {reader.fieldnames!r} != {list(PIN_COLUMNS)!r}"
        )
        return [], errors
    rows: list[dict[str, Any]] = []
    for line_number, source_row in enumerate(reader, start=2):
        try:
            row = {
                "pin": source_row["pin"],
                "bank": int(source_row["bank"]),
                "row": int(source_row["row"]),
                "col": int(source_row["col"]),
                "pio": source_row["pio"],
                "function": source_row["function"],
            }
        except (KeyError, TypeError, ValueError) as error:
            errors.append(f"invalid package-pin row {line_number}: {error}")
            continue
        if not row["pin"] or row["pio"] not in {"A", "B", "C", "D"}:
            errors.append(f"invalid package-pin identity at row {line_number}")
        if row["bank"] not in range(8) or row["row"] < 0 or row["col"] < 0:
            errors.append(f"invalid package-pin coordinates at row {line_number}")
        rows.append(row)
    return rows, errors


def audit_manifest(board: object, pin_facts_text: str) -> list[str]:
    errors: list[str] = []
    if not isinstance(board, dict):
        return ["board manifest root is not a table"]
    if board.get("board") != EXPECTED_BOARD:
        errors.append(f"board identity changed: {board.get('board')!r}")
    if board.get("domain_banks") != EXPECTED_DOMAIN_BANKS:
        errors.append(f"domain-bank policy changed: {board.get('domain_banks')!r}")

    groups = board.get("groups")
    if not isinstance(groups, list):
        return errors + ["groups is not an array of tables"]

    seen_signals: list[str] = []
    seen_pins: list[str] = []
    seen_connectors: list[str] = []
    group_names: list[str] = []
    signal_banks: dict[str, int] = {}
    for index, group in enumerate(groups):
        prefix = f"group {index}"
        if not isinstance(group, dict):
            errors.append(f"{prefix} is not a table")
            continue
        name = group.get("name")
        prefix = f"group {name!r}"
        if set(group) != GROUP_KEYS:
            errors.append(f"{prefix} fields changed: {sorted(group)}")
        if not isinstance(name, str):
            errors.append(f"{prefix} has invalid name")
        else:
            group_names.append(name)
        domain = group.get("domain")
        bank = group.get("bank")
        connector = group.get("connector")
        signals = group.get("signals")
        pins = group.get("pins")
        connector_pins = group.get("connector_pins")
        ground_pins = group.get("ground_pins")
        if domain not in EXPECTED_DOMAIN_BANKS:
            errors.append(f"{prefix} has invalid domain {domain!r}")
        elif bank != EXPECTED_DOMAIN_BANKS[domain]:
            errors.append(
                f"{prefix} bank {bank!r} != {EXPECTED_DOMAIN_BANKS[domain]}"
            )
        if not isinstance(connector, str) or not connector:
            errors.append(f"{prefix} has invalid connector")
        elif connector != "onboard":
            seen_connectors.append(connector)
        if not isinstance(signals, list) or not all(
            isinstance(signal, str) for signal in signals
        ):
            errors.append(f"{prefix} has invalid signal list")
            continue
        if not isinstance(pins, list) or not all(
            isinstance(pin, str) for pin in pins
        ):
            errors.append(f"{prefix} has invalid package-pin list")
            continue
        if len(signals) != len(pins):
            errors.append(f"{prefix} signal and package-pin counts differ")
        if not isinstance(connector_pins, list) or not all(
            isinstance(pin, int) and not isinstance(pin, bool)
            for pin in connector_pins
        ):
            errors.append(f"{prefix} has invalid connector signal pins")
        if not isinstance(ground_pins, list) or not all(
            isinstance(pin, int) and not isinstance(pin, bool)
            for pin in ground_pins
        ):
            errors.append(f"{prefix} has invalid connector ground pins")
        if isinstance(connector_pins, list) and isinstance(ground_pins, list):
            if connector == "onboard":
                if connector_pins or ground_pins:
                    errors.append("onboard signals unexpectedly use a connector")
            else:
                expected_signal_pins = list(range(1, 2 * len(signals), 2))
                expected_ground_pins = list(range(2, 2 * len(signals) + 1, 2))
                if connector_pins != expected_signal_pins:
                    errors.append(f"{prefix} connector signals are not interleaved")
                if ground_pins != expected_ground_pins:
                    errors.append(f"{prefix} connector grounds are not interleaved")
        for signal in signals:
            policy = EXPECTED_PORTS.get(signal)
            if policy is not None and policy[1] != domain:
                errors.append(
                    f"{signal}: domain {domain!r} != required {policy[1]!r}"
                )
            if isinstance(bank, int):
                signal_banks[signal] = bank
        seen_signals.extend(signals)
        seen_pins.extend(pins)

    if tuple(group_names) != EXPECTED_GROUPS:
        errors.append(f"group order or membership changed: {group_names!r}")
    signal_counts = Counter(seen_signals)
    missing_signals = sorted(set(EXPECTED_PORTS) - set(signal_counts))
    extra_signals = sorted(set(signal_counts) - set(EXPECTED_PORTS))
    duplicate_signals = sorted(
        signal for signal, count in signal_counts.items() if count > 1
    )
    if missing_signals:
        errors.append("missing top-level signals: " + ", ".join(missing_signals))
    if extra_signals:
        errors.append("unexpected top-level signals: " + ", ".join(extra_signals))
    if duplicate_signals:
        errors.append("duplicate top-level signals: " + ", ".join(duplicate_signals))
    duplicate_pins = sorted(
        pin for pin, count in Counter(seen_pins).items() if count > 1
    )
    if duplicate_pins:
        errors.append("duplicate FPGA package pins: " + ", ".join(duplicate_pins))
    duplicate_connectors = sorted(
        name for name, count in Counter(seen_connectors).items() if count > 1
    )
    if duplicate_connectors:
        errors.append("duplicate external connectors: " + ", ".join(duplicate_connectors))
    if len(seen_signals) != 50 or len(seen_pins) != 50:
        errors.append(
            f"physical boundary changed: {len(seen_signals)} signals, "
            f"{len(seen_pins)} pins"
        )

    pin_rows, pin_errors = parse_pin_facts(pin_facts_text)
    errors.extend(pin_errors)
    pin_counts = Counter(row["pin"] for row in pin_rows)
    if set(pin_counts) != set(seen_pins):
        errors.append("selected package-pin snapshot does not match manifest pins")
    duplicates = sorted(pin for pin, count in pin_counts.items() if count > 1)
    if duplicates:
        errors.append("duplicate package-pin facts: " + ", ".join(duplicates))
    pin_map = {row["pin"]: row for row in pin_rows}
    for signal, pin in zip(seen_signals, seen_pins, strict=False):
        fact = pin_map.get(pin)
        if fact is not None and fact["bank"] != signal_banks.get(signal):
            errors.append(
                f"{signal}: {pin} belongs to bank {fact['bank']}, "
                f"not bank {signal_banks.get(signal)}"
            )
    clock_fact = pin_map.get("A10")
    if clock_fact is None or clock_fact["function"] != "PCLKT0_1":
        errors.append("clk_i pin is not the frozen PCLKT0_1 clock input")
    location = dict(zip(seen_signals, seen_pins, strict=False))
    if location.get("clk_i") != "A10":
        errors.append(f"clk_i location changed: {location.get('clk_i')!r} != 'A10'")
    return errors


def pullmode(signal: str) -> str:
    direction, _ = EXPECTED_PORTS[signal]
    if signal == "clk_i":
        return "NONE"
    if signal == "rst_ni":
        return "UP"
    return "DOWN" if direction == "input" else "NONE"


def render_constraints(board: dict[str, Any]) -> str:
    lines = [
        "BLOCK RESETPATHS;",
        "BLOCK ASYNCPATHS;",
        "",
        "# Generated from boards/c256-v0/board.toml by",
        "# formal/check_c256_board.py. Package facts are frozen in",
        "# boards/c256-v0/selected-package-pins.csv (Project Trellis CC0-1.0).",
    ]
    for group in board["groups"]:
        lines.extend(
            (
                "",
                f"# {group['name']}: {group['domain']} on bank {group['bank']} "
                f"via {group['connector']}.",
            )
        )
        for signal, pin in zip(group["signals"], group["pins"], strict=True):
            direction, _ = EXPECTED_PORTS[signal]
            attributes = (
                f"PULLMODE={pullmode(signal)} "
                f"IO_TYPE={EXPECTED_BOARD['io_standard']}"
            )
            if direction == "output":
                attributes += " DRIVE=4"
            lines.append(f'LOCATE COMP "{signal}" SITE "{pin}";')
            lines.append(f'IOBUF PORT "{signal}" {attributes};')
            if signal == "clk_i":
                lines.append(
                    f'FREQUENCY PORT "clk_i" {EXPECTED_BOARD["clock_mhz"]:g} MHZ;'
                )
    lines.extend(("", SYSCONFIG, ""))
    return "\n".join(lines)


def audit_board(board: object, pin_facts_text: str, constraints_text: str) -> list[str]:
    errors = audit_manifest(board, pin_facts_text)
    if errors or not isinstance(board, dict):
        return errors
    expected = render_constraints(board)
    if constraints_text != expected:
        errors.append("generated LPF differs from the checked-in constraints")
    return errors


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Check or generate the frozen C256 Board v0 constraints"
    )
    parser.add_argument("manifest", type=Path)
    parser.add_argument("pin_facts", type=Path)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--check", type=Path, metavar="LPF")
    mode.add_argument("--emit", type=Path, metavar="LPF")
    args = parser.parse_args(argv)
    try:
        board = tomllib.loads(args.manifest.read_text(encoding="utf-8"))
        pin_facts_text = args.pin_facts.read_text(encoding="utf-8")
    except (OSError, tomllib.TOMLDecodeError) as error:
        print(f"c256 board: unable to read inputs: {error}", file=sys.stderr)
        return 2

    if args.check is not None:
        try:
            constraints_text = args.check.read_text(encoding="utf-8")
        except OSError as error:
            print(f"c256 board: unable to read constraints: {error}", file=sys.stderr)
            return 2
        errors = audit_board(board, pin_facts_text, constraints_text)
    else:
        errors = audit_manifest(board, pin_facts_text)
    if errors:
        print("c256 board: FAILED", file=sys.stderr)
        for error in dict.fromkeys(errors):
            print(f"  - {error}", file=sys.stderr)
        return 1
    if args.emit is not None:
        try:
            args.emit.write_text(render_constraints(board), encoding="utf-8")
        except OSError as error:
            print(f"c256 board: unable to write constraints: {error}", file=sys.stderr)
            return 2
    print(
        "c256 board: exact 50-bit boundary, four separated I/O banks, "
        "dedicated 25 MHz clock, interleaved returns, and LPF passed"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
