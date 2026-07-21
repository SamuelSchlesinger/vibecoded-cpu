#!/usr/bin/env python3
"""Fail-closed structural audit for a synthesized C256 masked netlist."""

from __future__ import annotations

import argparse
import json
import sys
from collections import Counter
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Iterable

CORE_TOP_MODULE = "c256_masked_core"
SHELL_TOP_MODULE = "c256_masked_fpga_shell"
BOARD_TOP_MODULE = "c256_masked_board_transport"
TOP_MODULE = CORE_TOP_MODULE
TOP_MODULES = (CORE_TOP_MODULE, SHELL_TOP_MODULE, BOARD_TOP_MODULE)
BANK_TYPE = "c256_register_file"
GADGET_TYPE = "c256_masked_and"
SHARE0 = "share0"
SHARE1 = "share1"
ENTROPY = "entropy"
SENSITIVE_DOMAINS = frozenset((SHARE0, SHARE1, ENTROPY))
GENERIC_TECHNOLOGY = "generic"
ICE40_TECHNOLOGY = "ice40"
ECP5_TECHNOLOGY = "ecp5"
TECHNOLOGIES = (GENERIC_TECHNOLOGY, ICE40_TECHNOLOGY, ECP5_TECHNOLOGY)
ICE40_MAPPED_CELL_TYPES = frozenset(
    (
        "SB_CARRY",
        "SB_DFFER",
        "SB_DFFR",
        "SB_LUT4",
    )
)
ECP5_MAPPED_CELL_TYPES = frozenset(("CCU2C", "LUT4", "TRELLIS_FF"))
EXPECTED_HIERARCHY_MODULES = frozenset(
    (
        "c256_masked_and",
        "c256_masked_core",
        "c256_protected_register",
        "c256_register_file",
        "c256_register_file_select_check",
        "c256_register_file_select_data",
        "c256_register_file_write_logic",
        "c256_wide_integrity_check",
        "c256_wipe_control",
    )
)
SHELL_EXPECTED_HIERARCHY_MODULES = (
    EXPECTED_HIERARCHY_MODULES - {CORE_TOP_MODULE}
) | {SHELL_TOP_MODULE}
BOARD_EXPECTED_HIERARCHY_MODULES = (
    EXPECTED_HIERARCHY_MODULES - {CORE_TOP_MODULE}
) | {BOARD_TOP_MODULE}

Bit = int | str
Cell = dict[str, Any]
Module = dict[str, Any]
PortPolicy = dict[str, tuple[str, int, str | None]]

TOP_PORT_POLICY: PortPolicy = {
    "clk_i": ("input", 1, None),
    "rst_ni": ("input", 1, None),
    "secure_wipe_i": ("input", 1, None),
    "instruction_valid_i": ("input", 1, None),
    "instruction_i": ("input", 32, None),
    "instruction_ready_o": ("output", 1, None),
    "retire_o": ("output", 1, None),
    "provision_valid_i": ("input", 1, None),
    "provision_ready_o": ("output", 1, None),
    "provision_addr_i": ("input", 5, None),
    "provision_share0_i": ("input", 256, SHARE0),
    "provision_share1_i": ("input", 256, SHARE1),
    "random_valid_i": ("input", 1, None),
    "random_ready_o": ("output", 1, None),
    "random_i": ("input", 256, ENTROPY),
    "halted_o": ("output", 1, None),
    "fault_o": ("output", 1, None),
    "wipe_busy_o": ("output", 1, None),
    "wipe_done_o": ("output", 1, None),
    "pc_o": ("output", 32, None),
    "instruction_count_o": ("output", 32, None),
}

SHELL_TOP_PORT_POLICY: PortPolicy = {
    "clk_i": ("input", 1, None),
    "rst_ni": ("input", 1, None),
    "secure_wipe_i": ("input", 1, None),
    "instruction_valid_i": ("input", 1, None),
    "instruction_i": ("input", 32, None),
    "instruction_ready_o": ("output", 1, None),
    "retire_o": ("output", 1, None),
    "provision_start_valid_i": ("input", 1, None),
    "provision_start_ready_o": ("output", 1, None),
    "provision_addr_i": ("input", 5, None),
    "provision_abort_i": ("input", 1, None),
    "provision_byte_valid_i": ("input", 1, None),
    "provision_byte_ready_o": ("output", 1, None),
    "provision_share0_byte_i": ("input", 8, SHARE0),
    "provision_share1_byte_i": ("input", 8, SHARE1),
    "random_byte_valid_i": ("input", 1, None),
    "random_byte_ready_o": ("output", 1, None),
    "random_byte_i": ("input", 8, ENTROPY),
    "halted_o": ("output", 1, None),
    "fault_o": ("output", 1, None),
    "wipe_busy_o": ("output", 1, None),
    "wipe_done_o": ("output", 1, None),
    "pc_o": ("output", 32, None),
    "instruction_count_o": ("output", 32, None),
}

BOARD_TOP_PORT_POLICY: PortPolicy = {
    "clk_i": ("input", 1, None),
    "rst_ni": ("input", 1, None),
    "request_valid_i": ("input", 1, None),
    "request_ready_o": ("output", 1, None),
    "request_byte_i": ("input", 8, None),
    "response_valid_o": ("output", 1, None),
    "response_ready_i": ("input", 1, None),
    "response_byte_o": ("output", 8, None),
    "provision_byte_valid_i": ("input", 1, None),
    "provision_byte_ready_o": ("output", 1, None),
    "provision_share0_byte_i": ("input", 8, SHARE0),
    "provision_share1_byte_i": ("input", 8, SHARE1),
    "random_byte_valid_i": ("input", 1, None),
    "random_byte_ready_o": ("output", 1, None),
    "random_byte_i": ("input", 8, ENTROPY),
}

TOP_PORT_POLICIES = {
    CORE_TOP_MODULE: TOP_PORT_POLICY,
    SHELL_TOP_MODULE: SHELL_TOP_PORT_POLICY,
    BOARD_TOP_MODULE: BOARD_TOP_PORT_POLICY,
}
EXPECTED_HIERARCHIES = {
    CORE_TOP_MODULE: EXPECTED_HIERARCHY_MODULES,
    SHELL_TOP_MODULE: SHELL_EXPECTED_HIERARCHY_MODULES,
    BOARD_TOP_MODULE: BOARD_EXPECTED_HIERARCHY_MODULES,
}

BANK_PORT_POLICY: PortPolicy = {
    "clk_i": ("input", 1, None),
    "rst_ni": ("input", 1, None),
    "lhs_addr_i": ("input", 5, None),
    "rhs_addr_i": ("input", 5, None),
    "lhs_data_o": ("output", 256, None),
    "rhs_data_o": ("output", 256, None),
    "lhs_integrity_error_o": ("output", 1, None),
    "rhs_integrity_error_o": ("output", 1, None),
    "write_i": ("input", 1, None),
    "write_addr_i": ("input", 5, None),
    "write_data_i": ("input", 256, None),
    "wipe_start_i": ("input", 1, None),
    "wipe_busy_o": ("output", 1, None),
    "wipe_done_o": ("output", 1, None),
}

GADGET_PORT_POLICY: PortPolicy = {
    "clk_i": ("input", 1, None),
    "rst_ni": ("input", 1, None),
    "wipe_i": ("input", 1, None),
    "request_valid_i": ("input", 1, None),
    "request_ready_o": ("output", 1, None),
    "a_share0_i": ("input", 256, SHARE0),
    "a_share1_i": ("input", 256, SHARE1),
    "b_share0_i": ("input", 256, SHARE0),
    "b_share1_i": ("input", 256, SHARE1),
    "random_valid_i": ("input", 1, None),
    "random_ready_o": ("output", 1, None),
    "random_i": ("input", 256, ENTROPY),
    "response_valid_o": ("output", 1, None),
    "result_share0_o": ("output", 256, SHARE0),
    "result_share1_o": ("output", 256, SHARE1),
}


@dataclass
class AuditResult:
    errors: list[str] = field(default_factory=list)
    mapped_cells: int = 0
    hierarchy_mapped_cells: int = 0
    hierarchy_cell_types: dict[str, int] = field(default_factory=dict)
    mixed_cells: int = 0
    labeled_bits: int = 0

    @property
    def ok(self) -> bool:
        return not self.errors


def _attribute_is_true(value: Any) -> bool:
    if value is True or value == 1:
        return True
    if not isinstance(value, str):
        return False
    normalized = value.strip().lower()
    return normalized in {"1", "true", "yes"} or (
        normalized and set(normalized) <= {"0", "1"} and normalized.endswith("1")
    )


def _integer_bits(bits: Iterable[Bit]) -> list[int]:
    return [bit for bit in bits if isinstance(bit, int)]


def _cell_inputs(cell: Cell) -> Iterable[tuple[str, list[Bit]]]:
    directions = cell.get("port_directions", {})
    for port, bits in cell.get("connections", {}).items():
        if directions.get(port) in {"input", "inout"}:
            yield port, bits


def _cell_outputs(cell: Cell) -> Iterable[tuple[str, list[Bit]]]:
    directions = cell.get("port_directions", {})
    for port, bits in cell.get("connections", {}).items():
        if directions.get(port) in {"output", "inout"}:
            yield port, bits


def _has_complete_direction_metadata(cell: Cell) -> bool:
    directions = cell.get("port_directions")
    connections = cell.get("connections")
    return (
        isinstance(directions, dict)
        and isinstance(connections, dict)
        and set(directions) == set(connections)
        and "input" in directions.values()
        and "output" in directions.values()
    )


def _is_mapped_cell_type(cell_type: Any, technology: str) -> bool:
    if not isinstance(cell_type, str):
        return False
    if technology == GENERIC_TECHNOLOGY:
        return cell_type.startswith("$_")
    if technology == ICE40_TECHNOLOGY:
        return cell_type in ICE40_MAPPED_CELL_TYPES
    if technology == ECP5_TECHNOLOGY:
        return cell_type in ECP5_MAPPED_CELL_TYPES
    raise ValueError(f"unsupported mapping technology: {technology}")


def _audit_mapped_hierarchy(
    modules: dict[str, Module],
    technology: str,
    top_module: str,
    expected_hierarchy: frozenset[str],
    result: AuditResult,
) -> None:
    """Require the complete reachable hierarchy to end in reviewed cells."""

    reachable = {top_module}
    invalid_interfaces: set[str] = set()
    unmapped: set[str] = set()
    recursive: set[str] = set()
    counts: dict[str, Counter[str]] = {}

    def count_module(
        module_name: str, stack: tuple[str, ...]
    ) -> Counter[str]:
        if module_name in counts:
            return counts[module_name].copy()
        if module_name in stack:
            recursive.add(" -> ".join(stack + (module_name,)))
            return Counter()

        module = modules.get(module_name, {})
        count: Counter[str] = Counter()
        for cell_name, cell in module.get("cells", {}).items():
            cell_type = cell.get("type")
            if cell_type == "$scopeinfo":
                continue
            if _is_mapped_cell_type(cell_type, technology):
                count[cell_type] += 1
                if not _has_complete_direction_metadata(cell):
                    invalid_interfaces.add(f"{module_name}.{cell_name}")
            elif isinstance(cell_type, str) and cell_type in modules:
                reachable.add(cell_type)
                count += count_module(cell_type, stack + (module_name,))
            else:
                unmapped.add(f"{module_name}.{cell_name}:{cell_type}")
        counts[module_name] = count.copy()
        return count

    hierarchy_counts = count_module(top_module, ())
    result.hierarchy_mapped_cells = sum(hierarchy_counts.values())
    result.hierarchy_cell_types = dict(sorted(hierarchy_counts.items()))
    if recursive:
        result.errors.append(
            "recursive user-module hierarchy: " + ", ".join(sorted(recursive))
        )
    if unmapped:
        result.errors.append(
            "reachable hierarchy contains non-mapped cells: "
            + ", ".join(sorted(unmapped)[:8])
        )
    if invalid_interfaces:
        result.errors.append(
            "reachable mapped cells have incomplete direction metadata: "
            + ", ".join(sorted(invalid_interfaces)[:8])
        )
    if reachable != expected_hierarchy:
        result.errors.append(
            "unreviewed reachable module hierarchy; "
            f"missing={sorted(expected_hierarchy - reachable)}, "
            f"extra={sorted(reachable - expected_hierarchy)}"
        )


def _find_boundary(
    cells: dict[str, Cell],
    *,
    cell_type: str,
    cell_name: str,
    hdlname: str,
    result: AuditResult,
) -> tuple[str, Cell] | None:
    matches = [
        (name, cell)
        for name, cell in cells.items()
        if cell.get("type") == cell_type
        and (
            name == cell_name
            or name.endswith(f".{cell_name}")
            or cell.get("attributes", {}).get("hdlname") == hdlname
            or str(cell.get("attributes", {}).get("hdlname", "")).endswith(
                f" {hdlname}"
            )
        )
    ]
    if len(matches) != 1:
        result.errors.append(
            f"expected one {cell_type} boundary at {cell_name!r}, "
            f"found {len(matches)}"
        )
        return None
    name, cell = matches[0]
    if not _attribute_is_true(cell.get("attributes", {}).get("keep_hierarchy")):
        result.errors.append(f"{name}: keep_hierarchy is missing or false")
    return name, cell


def _connection(
    cell_name: str,
    cell: Cell,
    port: str,
    width: int,
    result: AuditResult,
) -> list[Bit]:
    bits = cell.get("connections", {}).get(port)
    if not isinstance(bits, list):
        result.errors.append(f"{cell_name}: missing connection for {port}")
        return []
    if len(bits) != width:
        result.errors.append(
            f"{cell_name}.{port}: expected width {width}, found {len(bits)}"
        )
    return bits


def _port(
    module: Module,
    top_module: str,
    port: str,
    direction: str,
    width: int,
    result: AuditResult,
) -> list[Bit]:
    details = module.get("ports", {}).get(port)
    if not isinstance(details, dict):
        result.errors.append(f"{top_module}: missing {port} port")
        return []
    if details.get("direction") != direction:
        result.errors.append(
            f"{top_module}.{port}: expected {direction}, "
            f"found {details.get('direction')}"
        )
    bits = details.get("bits", [])
    if len(bits) != width:
        result.errors.append(
            f"{top_module}.{port}: expected width {width}, found {len(bits)}"
        )
    return bits


def _check_top_interface(
    module: Module,
    top_module: str,
    policy: PortPolicy,
    result: AuditResult,
) -> dict[str, list[Bit]]:
    actual = set(module.get("ports", {}))
    expected = set(policy)
    if actual != expected:
        result.errors.append(
            f"{top_module}: unclassified port interface; "
            f"missing={sorted(expected - actual)}, extra={sorted(actual - expected)}"
        )
    return {
        name: _port(module, top_module, name, direction, width, result)
        for name, (direction, width, _) in policy.items()
    }


def _check_cell_interface(
    cell_name: str,
    cell: Cell,
    policy: PortPolicy,
    result: AuditResult,
) -> dict[str, list[Bit]]:
    connections = cell.get("connections", {})
    directions = cell.get("port_directions", {})
    actual = set(connections)
    expected = set(policy)
    if actual != expected:
        result.errors.append(
            f"{cell_name}: unclassified boundary interface; "
            f"missing={sorted(expected - actual)}, extra={sorted(actual - expected)}"
        )
    checked: dict[str, list[Bit]] = {}
    for port, (direction, width, _) in policy.items():
        if directions.get(port) != direction:
            result.errors.append(
                f"{cell_name}.{port}: expected {direction}, "
                f"found {directions.get(port)}"
            )
        checked[port] = _connection(cell_name, cell, port, width, result)
    return checked


def _add_labels(
    labels: dict[int, frozenset[str]], bits: Iterable[Bit], domain: str
) -> None:
    for bit in _integer_bits(bits):
        labels[bit] = labels.get(bit, frozenset()) | frozenset((domain,))


def _labels_for(
    labels: dict[int, frozenset[str]], bits: Iterable[Bit]
) -> frozenset[str]:
    domains: frozenset[str] = frozenset()
    for bit in _integer_bits(bits):
        domains |= labels.get(bit, frozenset())
    return domains


def _check_exact_domain(
    label: str,
    bits: Iterable[Bit],
    expected: str,
    labels: dict[int, frozenset[str]],
    result: AuditResult,
) -> None:
    mismatches = [
        index
        for index, bit in enumerate(bits)
        if not isinstance(bit, int)
        or labels.get(bit, frozenset()) != {expected}
    ]
    if mismatches:
        result.errors.append(
            f"{label}: {len(mismatches)} bits do not carry exactly {expected} "
            f"(first index {mismatches[0]})"
        )


def _check_untainted(
    label: str,
    bits: Iterable[Bit],
    labels: dict[int, frozenset[str]],
    result: AuditResult,
) -> None:
    domains = _labels_for(labels, bits)
    if domains:
        result.errors.append(
            f"{label}: sensitive data reaches public/control port "
            f"({','.join(sorted(domains))})"
        )


def audit_design(
    design: dict[str, Any],
    technology: str = GENERIC_TECHNOLOGY,
    top_module: str = CORE_TOP_MODULE,
) -> AuditResult:
    """Audit one Yosys JSON design and return every structural violation."""

    if technology not in TECHNOLOGIES:
        raise ValueError(f"unsupported mapping technology: {technology}")
    if top_module not in TOP_MODULES:
        raise ValueError(f"unsupported top module: {top_module}")
    top_port_policy = TOP_PORT_POLICIES[top_module]
    expected_hierarchy = EXPECTED_HIERARCHIES[top_module]
    result = AuditResult()
    modules = design.get("modules")
    if not isinstance(modules, dict) or top_module not in modules:
        result.errors.append(f"missing top module {top_module}")
        return result
    module: Module = modules[top_module]
    cells: dict[str, Cell] = module.get("cells", {})
    top_ports = _check_top_interface(
        module, top_module, top_port_policy, result
    )
    for required_module in (BANK_TYPE, GADGET_TYPE):
        if required_module not in modules:
            result.errors.append(
                f"missing retained boundary module {required_module}"
            )

    share0_boundary = _find_boundary(
        cells,
        cell_type=BANK_TYPE,
        cell_name="register_file.share0_bank",
        hdlname="register_file share0_bank",
        result=result,
    )
    share1_boundary = _find_boundary(
        cells,
        cell_type=BANK_TYPE,
        cell_name="register_file.share1_bank",
        hdlname="register_file share1_bank",
        result=result,
    )
    gadget_boundary = _find_boundary(
        cells,
        cell_type=GADGET_TYPE,
        cell_name="masked_and",
        hdlname="masked_and",
        result=result,
    )
    if not share0_boundary or not share1_boundary or not gadget_boundary:
        return result
    share0_ports = _check_cell_interface(
        share0_boundary[0], share0_boundary[1], BANK_PORT_POLICY, result
    )
    share1_ports = _check_cell_interface(
        share1_boundary[0], share1_boundary[1], BANK_PORT_POLICY, result
    )
    gadget_ports = _check_cell_interface(
        gadget_boundary[0], gadget_boundary[1], GADGET_PORT_POLICY, result
    )

    expected_user_cells = {
        share0_boundary[0],
        share1_boundary[0],
        gadget_boundary[0],
    }
    unexpected_user_cells = [
        f"{name}:{cell.get('type')}"
        for name, cell in cells.items()
        if not str(cell.get("type", "")).startswith("$")
        and not _is_mapped_cell_type(cell.get("type"), technology)
        and name not in expected_user_cells
    ]
    if unexpected_user_cells:
        result.errors.append(
            "unexpected retained user-module cells: "
            + ", ".join(sorted(unexpected_user_cells))
        )

    labels: dict[int, frozenset[str]] = {}
    for port, (_, _, domain) in top_port_policy.items():
        if domain is not None:
            _add_labels(labels, top_ports[port], domain)

    bank_data_ports = ("lhs_data_o", "rhs_data_o")
    for ports, domain in (
        (share0_ports, SHARE0),
        (share1_ports, SHARE1),
    ):
        for port in bank_data_ports:
            _add_labels(labels, ports[port], domain)

    gadget_name, gadget = gadget_boundary
    for port, domain in (
        ("result_share0_o", SHARE0),
        ("result_share1_o", SHARE1),
    ):
        _add_labels(labels, gadget_ports[port], domain)

    ignored_cells = expected_user_cells | {
        name for name, cell in cells.items() if cell.get("type") == "$scopeinfo"
    }
    mapped_cells = {
        name: cell for name, cell in cells.items() if name not in ignored_cells
    }
    result.mapped_cells = len(mapped_cells)
    unmapped = [
        f"{name}:{cell.get('type')}"
        for name, cell in mapped_cells.items()
        if not _is_mapped_cell_type(cell.get("type"), technology)
    ]
    if unmapped:
        result.errors.append(
            "top contains non-mapped cells outside reviewed boundaries: "
            + ", ".join(sorted(unmapped)[:8])
        )
    invalid_interfaces = []
    for name, cell in mapped_cells.items():
        if not _has_complete_direction_metadata(cell):
            invalid_interfaces.append(name)
    if invalid_interfaces:
        result.errors.append(
            "mapped cells have incomplete direction metadata: "
            + ", ".join(sorted(invalid_interfaces)[:8])
        )

    _audit_mapped_hierarchy(
        modules, technology, top_module, expected_hierarchy, result
    )

    changed = True
    while changed:
        changed = False
        for cell in mapped_cells.values():
            incoming: frozenset[str] = frozenset()
            for _, bits in _cell_inputs(cell):
                incoming |= _labels_for(labels, bits)
            if not incoming:
                continue
            for _, bits in _cell_outputs(cell):
                for bit in _integer_bits(bits):
                    updated = labels.get(bit, frozenset()) | incoming
                    if updated != labels.get(bit, frozenset()):
                        labels[bit] = updated
                        changed = True

    mixed_cells: list[str] = []
    for name, cell in mapped_cells.items():
        incoming: frozenset[str] = frozenset()
        for _, bits in _cell_inputs(cell):
            incoming |= _labels_for(labels, bits)
        if len(incoming & SENSITIVE_DOMAINS) > 1:
            mixed_cells.append(f"{name}:{cell.get('type')}")
    result.mixed_cells = len(mixed_cells)
    if mixed_cells:
        result.errors.append(
            f"forbidden sensitive-domain mixing in {len(mixed_cells)} mapped cells "
            f"(first: {sorted(mixed_cells)[0]})"
        )

    for boundary, ports, own_domain in (
        (share0_boundary, share0_ports, SHARE0),
        (share1_boundary, share1_ports, SHARE1),
    ):
        name, cell = boundary
        write_data = ports["write_data_i"]
        _check_exact_domain(
            f"{name}.write_data_i",
            write_data,
            own_domain,
            labels,
            result,
        )
        for port, bits in _cell_inputs(cell):
            if port != "write_data_i":
                _check_untainted(f"{name}.{port}", bits, labels, result)

    for port, domain in (
        ("a_share0_i", SHARE0),
        ("b_share0_i", SHARE0),
        ("a_share1_i", SHARE1),
        ("b_share1_i", SHARE1),
        ("random_i", ENTROPY),
    ):
        bits = gadget_ports[port]
        _check_exact_domain(
            f"{gadget_name}.{port}", bits, domain, labels, result
        )
    share_input_ports = {
        "a_share0_i",
        "b_share0_i",
        "a_share1_i",
        "b_share1_i",
        "random_i",
    }
    for port, bits in _cell_inputs(gadget):
        if port not in share_input_ports:
            _check_untainted(f"{gadget_name}.{port}", bits, labels, result)

    for port, details in module.get("ports", {}).items():
        if details.get("direction") in {"output", "inout"}:
            _check_untainted(
                f"{top_module}.{port}", details.get("bits", []), labels, result
            )

    result.labeled_bits = len(labels)
    return result


def load_design(path: Path) -> dict[str, Any]:
    with path.open(encoding="utf-8") as netlist_file:
        design = json.load(netlist_file)
    if not isinstance(design, dict):
        raise ValueError("top-level JSON value is not an object")
    return design


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description=(
            "Audit a fully mapped Yosys JSON netlist for C256 sensitive-domain separation"
        )
    )
    parser.add_argument("netlist", type=Path)
    parser.add_argument(
        "--technology",
        choices=TECHNOLOGIES,
        default=GENERIC_TECHNOLOGY,
        help="mapped-cell profile to require (default: generic)",
    )
    parser.add_argument(
        "--top",
        choices=TOP_MODULES,
        default=CORE_TOP_MODULE,
        help=f"audited top module (default: {CORE_TOP_MODULE})",
    )
    args = parser.parse_args(argv)

    try:
        result = audit_design(
            load_design(args.netlist), args.technology, args.top
        )
    except (OSError, ValueError, json.JSONDecodeError) as error:
        print(f"netlist separation: unable to read netlist: {error}", file=sys.stderr)
        return 2

    if not result.ok:
        print("netlist separation: FAILED", file=sys.stderr)
        for error in result.errors:
            print(f"  - {error}", file=sys.stderr)
        return 1

    print(
        f"netlist separation ({args.technology}, {args.top}): "
        "2 protected share banks and "
        "1 reviewed masked-AND "
        f"boundary preserved; {result.mapped_cells} mapped cells and "
        f"{result.hierarchy_mapped_cells} hierarchy-expanded mapped cells; "
        f"{result.labeled_bits} sensitive-domain bits checked; "
        f"{result.mixed_cells} forbidden mixed cells"
    )
    if args.technology in {ICE40_TECHNOLOGY, ECP5_TECHNOLOGY}:
        inventory = ", ".join(
            f"{cell_type}={count}"
            for cell_type, count in result.hierarchy_cell_types.items()
        )
        print(f"{args.technology} hierarchy inventory: {inventory}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
