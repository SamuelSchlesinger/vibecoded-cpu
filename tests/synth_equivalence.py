#!/usr/bin/env python3
"""Fail-closed RTL-to-synthesis equivalence checks for masked logic."""

from __future__ import annotations

import shutil
import subprocess
from dataclasses import dataclass
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
TIMEOUT_SECONDS = 180


@dataclass(frozen=True)
class EquivalenceTarget:
    module: str
    sources: tuple[str, ...]
    sequential: bool = False


TARGETS = (
    EquivalenceTarget(
        module="c256_masked_and_comb",
        sources=("rtl/c256_masked_and_comb.sv",),
    ),
    EquivalenceTarget(
        module="c256_masked_and",
        sources=(
            "rtl/c256_masked_and_comb.sv",
            "rtl/c256_masked_and.sv",
        ),
        sequential=True,
    ),
    EquivalenceTarget(
        module="c256_masked_core_step",
        sources=(
            "rtl/c256_decode.sv",
            "rtl/c256_control.sv",
            "rtl/c256_masked_decode.sv",
            "rtl/c256_masked_exec.sv",
            "rtl/c256_masked_core_step.sv",
        ),
    ),
)


def yosys_script(
    target: EquivalenceTarget, *, gate_mutation: str | None = None
) -> str:
    sources = " ".join(target.sources)
    commands = [
        f"read_verilog -sv {sources}",
        f"hierarchy -top {target.module}",
        "proc",
        "flatten",
        "opt_clean",
        # Stop equiv_opt immediately before proof so the same explicit flow can
        # be mutation-tested. Combinational targets use direct SAT; sequential
        # targets normalize asynchronous reset and use temporal induction.
        "equiv_opt -run :prove synth",
    ]
    if gate_mutation is not None:
        commands.extend(("cd gate", gate_mutation, "cd .."))
    if target.sequential:
        commands.extend(
            (
                "async2sync gold gate",
                "equiv_make gold gate equiv",
                "equiv_induct equiv",
            )
        )
    else:
        commands.extend(
            (
                "equiv_make gold gate equiv",
                "hierarchy -top equiv",
                "equiv_struct",
                "equiv_simple",
            )
        )
    commands.append("equiv_status -assert")
    return "; ".join(commands)


def run_yosys(yosys: str, script: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        (yosys, "-q", "-p", script),
        cwd=REPOSITORY_ROOT,
        capture_output=True,
        text=True,
        timeout=TIMEOUT_SECONDS,
        check=False,
    )


def output_for(result: subprocess.CompletedProcess[str]) -> str:
    return result.stdout + result.stderr


def main() -> int:
    yosys = shutil.which("yosys")
    if yosys is None:
        raise RuntimeError("yosys was not found in PATH")

    for target in TARGETS:
        missing = [
            source
            for source in target.sources
            if not (REPOSITORY_ROOT / source).is_file()
        ]
        if missing:
            raise RuntimeError(f"{target.module}: missing sources: {missing}")
        result = run_yosys(yosys, yosys_script(target))
        if result.returncode != 0:
            raise AssertionError(
                f"{target.module}: synthesis equivalence failed\n"
                f"{output_for(result)}"
            )
        print(f"synthesis equivalence: {target.module} passed")

    # Force one synthesized combinational result bit low. A failure specifically
    # at equiv_status demonstrates that the proof gate rejects a semantic
    # change, rather than merely checking that synthesis completed.
    comb_negative = run_yosys(
        yosys,
        yosys_script(
            TARGETS[0],
            gate_mutation="connect -set result_share0_o[0] 1'0",
        ),
    )
    comb_negative_output = output_for(comb_negative)
    if comb_negative.returncode == 0:
        raise AssertionError("combinational gate mutation unexpectedly passed")
    if "unproven $equiv" not in comb_negative_output:
        raise AssertionError(
            "combinational gate mutation failed for the wrong reason\n"
            f"{comb_negative_output}"
        )
    print("synthesis equivalence: combinational gate mutation rejected")

    sequential_negative = run_yosys(
        yosys,
        yosys_script(
            TARGETS[1],
            gate_mutation="connect -set response_valid_o 1'0",
        ),
    )
    sequential_negative_output = output_for(sequential_negative)
    if sequential_negative.returncode == 0:
        raise AssertionError("sequential gate mutation unexpectedly passed")
    if "unproven $equiv" not in sequential_negative_output:
        raise AssertionError(
            "sequential gate mutation failed for the wrong reason\n"
            f"{sequential_negative_output}"
        )
    print("synthesis equivalence: sequential gate mutation rejected")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
