#!/usr/bin/env python3
"""Fail-closed audit of a completed C256 Board v0 nextpnr report."""

from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

TARGET_FREQUENCY_MHZ = 25.0
EXPECTED_UTILIZATION = {
    "DCCA": (1, 56),
    "TRELLIS_COMB": (44_620, 83_640),
    "TRELLIS_FF": (21_441, 83_640),
    "TRELLIS_IO": (50, 365),
}
PATH_SEGMENT_TYPES = {"clk-to-q", "source", "logic", "routing", "setup"}


def finite_number(value: object) -> bool:
    return (
        isinstance(value, (int, float))
        and not isinstance(value, bool)
        and math.isfinite(value)
    )


def audit_utilization(report: dict[str, object]) -> list[str]:
    errors: list[str] = []
    utilization = report.get("utilization")
    if not isinstance(utilization, dict):
        errors.append("missing or invalid utilization object")
    else:
        for resource, (expected_used, expected_available) in (
            EXPECTED_UTILIZATION.items()
        ):
            entry = utilization.get(resource)
            if not isinstance(entry, dict):
                errors.append(f"missing utilization entry {resource}")
                continue
            used = entry.get("used")
            available = entry.get("available")
            if used != expected_used:
                errors.append(
                    f"{resource} use changed: {used!r} != {expected_used}"
                )
            if available != expected_available:
                errors.append(
                    f"{resource} capacity changed: "
                    f"{available!r} != {expected_available}"
                )
    return errors


def audit_pack_report(report: object) -> list[str]:
    if not isinstance(report, dict):
        return ["report root is not an object"]
    errors = audit_utilization(report)
    if report.get("fmax") != {}:
        errors.append("pack-only report unexpectedly contains routed clocks")
    if report.get("critical_paths") != []:
        errors.append("pack-only report unexpectedly contains critical paths")
    return errors


def audit_report(
    report: object, *, require_fmax: bool = False
) -> tuple[list[str], float | None, str | None]:
    errors: list[str] = []
    achieved_frequency: float | None = None
    clock_name: str | None = None
    if not isinstance(report, dict):
        return ["report root is not an object"], None, None

    errors.extend(audit_utilization(report))

    fmax = report.get("fmax")
    if not isinstance(fmax, dict) or len(fmax) != 1:
        errors.append("expected exactly one routed clock in fmax")
    else:
        clock_name, clock_result = next(iter(fmax.items()))
        if not isinstance(clock_name, str) or not clock_name:
            errors.append("routed clock has an invalid name")
        if not isinstance(clock_result, dict):
            errors.append("routed clock result is not an object")
        else:
            constraint = clock_result.get("constraint")
            achieved = clock_result.get("achieved")
            if not finite_number(constraint) or not math.isclose(
                float(constraint), TARGET_FREQUENCY_MHZ, abs_tol=1e-6
            ):
                errors.append(
                    f"clock constraint changed: {constraint!r} != "
                    f"{TARGET_FREQUENCY_MHZ} MHz"
                )
            if not finite_number(achieved) or float(achieved) <= 0:
                errors.append(f"invalid achieved clock frequency: {achieved!r}")
            else:
                achieved_frequency = float(achieved)
                if require_fmax and achieved_frequency < TARGET_FREQUENCY_MHZ:
                    errors.append(
                        "timing closure failed: "
                        f"{achieved_frequency:.2f} < "
                        f"{TARGET_FREQUENCY_MHZ:.2f} MHz"
                    )

    critical_paths = report.get("critical_paths")
    if not isinstance(critical_paths, list) or not critical_paths:
        errors.append("missing routed critical paths")
    else:
        for path_index, critical_path in enumerate(critical_paths):
            prefix = f"critical path {path_index}"
            if not isinstance(critical_path, dict):
                errors.append(f"{prefix} is not an object")
                continue
            for endpoint in ("from", "to"):
                value = critical_path.get(endpoint)
                if not isinstance(value, str) or not value:
                    errors.append(f"{prefix} has invalid {endpoint} event")
            segments = critical_path.get("path")
            if not isinstance(segments, list) or not segments:
                errors.append(f"{prefix} has no timing segments")
                continue
            for segment_index, segment in enumerate(segments):
                segment_prefix = f"{prefix} segment {segment_index}"
                if not isinstance(segment, dict):
                    errors.append(f"{segment_prefix} is not an object")
                    continue
                segment_type = segment.get("type")
                if segment_type not in PATH_SEGMENT_TYPES:
                    errors.append(
                        f"{segment_prefix} has invalid type {segment_type!r}"
                    )
                delay = segment.get("delay")
                if not finite_number(delay) or float(delay) < 0:
                    errors.append(f"{segment_prefix} has invalid delay {delay!r}")
                for endpoint in ("from", "to"):
                    details = segment.get(endpoint)
                    if not isinstance(details, dict):
                        errors.append(
                            f"{segment_prefix} has invalid {endpoint} endpoint"
                        )
                        continue
                    cell = details.get("cell")
                    port = details.get("port")
                    location = details.get("loc")
                    if not isinstance(cell, str) or not cell:
                        errors.append(
                            f"{segment_prefix} has invalid {endpoint} cell"
                        )
                    if not isinstance(port, str) or not port:
                        errors.append(
                            f"{segment_prefix} has invalid {endpoint} port"
                        )
                    if (
                        not isinstance(location, list)
                        or len(location) != 2
                        or any(
                            not isinstance(coordinate, int)
                            or isinstance(coordinate, bool)
                            or coordinate < 0
                            for coordinate in location
                        )
                    ):
                        errors.append(
                            f"{segment_prefix} has invalid {endpoint} location"
                        )
                if segment_type == "routing":
                    net = segment.get("net")
                    sources = segment.get("sources")
                    if not isinstance(net, str) or not net:
                        errors.append(f"{segment_prefix} has invalid routing net")
                    if not isinstance(sources, list):
                        errors.append(
                            f"{segment_prefix} has invalid routing sources"
                        )

    return errors, achieved_frequency, clock_name


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Audit a completed C256 Board v0 route and timing report"
    )
    parser.add_argument("report", type=Path)
    parser.add_argument(
        "--require-fmax",
        action="store_true",
        help="fail unless the routed clock closes the fixed 25 MHz target",
    )
    parser.add_argument(
        "--pack-only",
        action="store_true",
        help="audit exact packed resources without requiring routed timing",
    )
    args = parser.parse_args(argv)

    try:
        report = json.loads(args.report.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        print(f"c256 board route: unable to read report: {error}", file=sys.stderr)
        return 2

    if args.pack_only and args.require_fmax:
        parser.error("--pack-only and --require-fmax are mutually exclusive")
    if args.pack_only:
        errors = audit_pack_report(report)
        achieved_frequency = None
        clock_name = None
    else:
        errors, achieved_frequency, clock_name = audit_report(
            report, require_fmax=args.require_fmax
        )
    if errors:
        print("c256 board route: FAILED", file=sys.stderr)
        for error in errors:
            print(f"  - {error}", file=sys.stderr)
        return 1

    if args.pack_only:
        print(
            "c256 board pack: exact resource inventory and sole global clock passed"
        )
        return 0

    assert achieved_frequency is not None
    assert clock_name is not None
    timing_status = (
        "closed"
        if achieved_frequency >= TARGET_FREQUENCY_MHZ
        else "not closed"
    )
    print(
        "c256 board route: complete routed report, exact resource inventory, "
        f"{clock_name}={achieved_frequency:.2f} MHz ({timing_status} at "
        f"{TARGET_FREQUENCY_MHZ:.2f} MHz)"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
