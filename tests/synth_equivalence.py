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


TARGETS = (
    EquivalenceTarget(
        module="c256_masked_and_comb",
        sources=("rtl/c256_masked_and_comb.sv",),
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
        # Stop equiv_opt immediately before its induction-based proof. The
        # target is combinational, so direct structural reduction followed by
        # SAT is complete and substantially faster for the wide rotators.
        "equiv_opt -run :prove synth",
    ]
    if gate_mutation is not None:
        commands.extend(("cd gate", gate_mutation, "cd .."))
    commands.extend(
        (
            "equiv_make gold gate equiv",
            "hierarchy -top equiv",
            "equiv_struct",
            "equiv_simple",
            "equiv_status -assert",
        )
    )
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

    # Force one synthesized gadget result bit low. A failure specifically at
    # equiv_status demonstrates that the proof gate rejects a semantic change,
    # rather than merely checking that synthesis completed.
    mutation = "connect -set result_share0_o[0] 1'0"
    negative = run_yosys(
        yosys,
        yosys_script(TARGETS[0], gate_mutation=mutation),
    )
    negative_output = output_for(negative)
    if negative.returncode == 0:
        raise AssertionError("synthesized gate mutation unexpectedly passed")
    if "unproven $equiv" not in negative_output:
        raise AssertionError(
            "synthesized gate mutation failed for the wrong reason\n"
            f"{negative_output}"
        )
    print("synthesis equivalence: deliberate gate mutation rejected")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
