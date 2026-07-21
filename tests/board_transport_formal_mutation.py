#!/usr/bin/env python3
"""Require the transport proof to reject an ignored unknown command."""

from __future__ import annotations

import shutil
import subprocess
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
MUTATED_SMT2 = REPOSITORY_ROOT / "build/c256_masked_board_transport_mutated.smt2"
SOURCES = (
    "formal/c256_masked_fpga_shell_board_contract.sv",
    "rtl/c256_board_transport_control.sv",
    "rtl/c256_board_transport_state.sv",
    "rtl/c256_masked_board_transport.sv",
    "formal/c256_masked_board_transport_formal.sv",
)


def run(command: tuple[str, ...]) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        command,
        cwd=REPOSITORY_ROOT,
        capture_output=True,
        text=True,
        timeout=30,
        check=False,
    )


def main() -> int:
    yosys = shutil.which("yosys")
    smtbmc = shutil.which("yosys-smtbmc")
    if yosys is None or smtbmc is None:
        raise RuntimeError("yosys and yosys-smtbmc must be available")

    missing = [
        source
        for source in SOURCES
        if not (REPOSITORY_ROOT / source).is_file()
    ]
    if missing:
        raise RuntimeError(f"missing formal sources: {missing}")
    MUTATED_SMT2.parent.mkdir(parents=True, exist_ok=True)

    script = "; ".join(
        (
            "read_verilog -formal -DC256_TRANSPORT_FORMAL_MUTATION "
            f"-sv {' '.join(SOURCES)}",
            "prep -top c256_masked_board_transport_formal",
            "async2sync",
            "clk2fflogic",
            "opt_clean",
            f"write_smt2 -wires {MUTATED_SMT2.relative_to(REPOSITORY_ROOT)}",
        )
    )
    synthesis = run((yosys, "-q", "-p", script))
    if synthesis.returncode != 0:
        raise AssertionError(
            "mutated board transport failed before proof\n"
            f"{synthesis.stdout}{synthesis.stderr}"
        )

    proof = run(
        (
            smtbmc,
            "-s",
            "z3",
            "-t",
            "8",
            "--presat",
            str(MUTATED_SMT2.relative_to(REPOSITORY_ROOT)),
        )
    )
    output = proof.stdout + proof.stderr
    if proof.returncode == 0:
        raise AssertionError("ignored-command mutation unexpectedly passed")
    if (
        "Status: FAILED" not in output
        or "c256_masked_board_transport_formal" not in output
    ):
        raise AssertionError(f"mutation failed for the wrong reason\n{output}")

    print("board transport formal: ignored-command mutation rejected")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
