#!/usr/bin/env python3
"""Fail-closed RTL-to-synthesis equivalence for security-critical logic."""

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
    compositional: bool = False
    proof_retained_cells: tuple[str, ...] = ()
    gate_mutation: str | None = None


INTEGRITY_TARGET = EquivalenceTarget(
    module="c256_integrity",
    sources=("rtl/c256_integrity.sv",),
)
INTEGRITY_CHECK_TARGET = EquivalenceTarget(
    module="c256_integrity_check",
    sources=(
        "rtl/c256_integrity.sv",
        "rtl/c256_integrity_check.sv",
    ),
)
WIDE_INTEGRITY_ENCODE_TARGET = EquivalenceTarget(
    module="c256_wide_integrity_encode",
    sources=(
        "rtl/c256_integrity.sv",
        "rtl/c256_wide_integrity_encode.sv",
    ),
)
WIDE_INTEGRITY_CHECK_TARGET = EquivalenceTarget(
    module="c256_wide_integrity_check",
    sources=(
        "rtl/c256_integrity.sv",
        "rtl/c256_wide_integrity_encode.sv",
        "rtl/c256_wide_integrity_check.sv",
    ),
)
REGISTER_FILE_SELECT_DATA_TARGET = EquivalenceTarget(
    module="c256_register_file_select_data",
    sources=("rtl/c256_register_file_select_data.sv",),
)
REGISTER_FILE_SELECT_CHECK_TARGET = EquivalenceTarget(
    module="c256_register_file_select_check",
    sources=("rtl/c256_register_file_select_check.sv",),
)
REGISTER_FILE_WRITE_TARGET = EquivalenceTarget(
    module="c256_register_file_write_logic",
    sources=(
        "rtl/c256_integrity.sv",
        "rtl/c256_wide_integrity_encode.sv",
        "rtl/c256_register_file_write_logic.sv",
    ),
)
PROTECTED_REGISTER_TARGET = EquivalenceTarget(
    module="c256_protected_register",
    sources=("rtl/c256_protected_register.sv",),
    sequential=True,
    gate_mutation="connect -set data_o[0] 1'0",
)
WIPE_CONTROL_TARGET = EquivalenceTarget(
    module="c256_wipe_control",
    sources=("rtl/c256_wipe_control.sv",),
    sequential=True,
)
REGISTER_FILE_TARGET = EquivalenceTarget(
    module="c256_register_file",
    sources=(
        "rtl/c256_integrity.sv",
        "rtl/c256_wide_integrity_encode.sv",
        "rtl/c256_wide_integrity_check.sv",
        "rtl/c256_wipe_control.sv",
        "rtl/c256_protected_register.sv",
        "rtl/c256_register_file_select_data.sv",
        "rtl/c256_register_file_select_check.sv",
        "rtl/c256_register_file_write_logic.sv",
        "rtl/c256_register_file.sv",
    ),
    compositional=True,
    gate_mutation="connect -set wipe_done_o 1'0",
)
MASKED_AND_COMB_TARGET = EquivalenceTarget(
    module="c256_masked_and_comb",
    sources=("rtl/c256_masked_and_comb.sv",),
    gate_mutation="connect -set result_share0_o[0] 1'0",
)
MASKED_AND_TARGET = EquivalenceTarget(
    module="c256_masked_and",
    sources=(
        "rtl/c256_masked_and_comb.sv",
        "rtl/c256_masked_and.sv",
    ),
    sequential=True,
    gate_mutation="connect -set response_valid_o 1'0",
)
MASKED_CORE_STEP_TARGET = EquivalenceTarget(
    module="c256_masked_core_step",
    sources=(
        "rtl/c256_decode.sv",
        "rtl/c256_control.sv",
        "rtl/c256_masked_decode.sv",
        "rtl/c256_masked_exec.sv",
        "rtl/c256_masked_core_step.sv",
    ),
)
MASKED_CORE_STATE_TARGET = EquivalenceTarget(
    module="c256_masked_core_state",
    sources=("rtl/c256_masked_core_state.sv",),
    sequential=True,
    gate_mutation="connect -set pc_q_o[0] 1'0",
)
BYTE_ASSEMBLER_TARGET = EquivalenceTarget(
    module="c256_byte_assembler",
    sources=("rtl/c256_byte_assembler.sv",),
    sequential=True,
    gate_mutation="connect -set word_o[0] 1'0",
)
MASKED_SHELL_CONTROL_TARGET = EquivalenceTarget(
    module="c256_masked_fpga_shell_control",
    sources=("rtl/c256_masked_fpga_shell_control.sv",),
    gate_mutation="connect -set provision_byte_ready_o 1'0",
)
MASKED_SHELL_STATE_TARGET = EquivalenceTarget(
    module="c256_masked_fpga_shell_state",
    sources=("rtl/c256_masked_fpga_shell_state.sv",),
    sequential=True,
    gate_mutation="connect -set provision_active_q_o 1'0",
)
BOARD_TRANSPORT_CONTROL_TARGET = EquivalenceTarget(
    module="c256_board_transport_control",
    sources=("rtl/c256_board_transport_control.sv",),
    gate_mutation="connect -set response_valid_o 1'0",
)
BOARD_TRANSPORT_STATE_TARGET = EquivalenceTarget(
    module="c256_board_transport_state",
    sources=("rtl/c256_board_transport_state.sv",),
    sequential=True,
    gate_mutation="connect -set transport_fault_q_o 1'0",
)
MASKED_CORE_SOURCES = (
    "rtl/c256_integrity.sv",
    "rtl/c256_integrity_check.sv",
    "rtl/c256_wide_integrity_encode.sv",
    "rtl/c256_wide_integrity_check.sv",
    "rtl/c256_wipe_control.sv",
    "rtl/c256_protected_register.sv",
    "rtl/c256_register_file_select_data.sv",
    "rtl/c256_register_file_select_check.sv",
    "rtl/c256_register_file_write_logic.sv",
    "rtl/c256_register_file.sv",
    "rtl/c256_masked_register_file.sv",
    "rtl/c256_decode.sv",
    "rtl/c256_control.sv",
    "rtl/c256_masked_decode.sv",
    "rtl/c256_masked_exec.sv",
    "rtl/c256_masked_and_comb.sv",
    "rtl/c256_masked_and.sv",
    "rtl/c256_masked_core_step.sv",
    "rtl/c256_masked_core_state.sv",
    "rtl/c256_masked_core.sv",
)
MASKED_SHELL_SOURCES = MASKED_CORE_SOURCES + (
    "rtl/c256_byte_assembler.sv",
    "rtl/c256_masked_fpga_shell_control.sv",
    "rtl/c256_masked_fpga_shell_state.sv",
    "rtl/c256_masked_fpga_shell.sv",
)
MASKED_CORE_TARGET = EquivalenceTarget(
    module="c256_masked_core",
    sources=MASKED_CORE_SOURCES,
    compositional=True,
    proof_retained_cells=(
        "c256_masked_core/c:step",
        "c256_masked_core/c:state",
    ),
    gate_mutation="connect -set fault_o 1'0",
)
MASKED_SHELL_TARGET = EquivalenceTarget(
    module="c256_masked_fpga_shell",
    sources=MASKED_SHELL_SOURCES,
    compositional=True,
    proof_retained_cells=(
        "c256_masked_fpga_shell/c:core",
        "c256_masked_fpga_shell/c:provision_share0_assembler",
        "c256_masked_fpga_shell/c:provision_share1_assembler",
        "c256_masked_fpga_shell/c:random_assembler",
        "c256_masked_fpga_shell/c:control",
        "c256_masked_fpga_shell/c:state",
    ),
    gate_mutation="connect -set provision_byte_ready_o 1'0",
)
BOARD_TRANSPORT_TARGET = EquivalenceTarget(
    module="c256_masked_board_transport",
    sources=MASKED_SHELL_SOURCES
    + (
        "rtl/c256_board_transport_control.sv",
        "rtl/c256_board_transport_state.sv",
        "rtl/c256_masked_board_transport.sv",
    ),
    compositional=True,
    proof_retained_cells=(
        "c256_masked_board_transport/c:shell",
        "c256_masked_board_transport/c:control",
        "c256_masked_board_transport/c:state",
    ),
    gate_mutation="connect -set response_valid_o 1'0",
)

TARGETS = (
    INTEGRITY_TARGET,
    INTEGRITY_CHECK_TARGET,
    WIDE_INTEGRITY_ENCODE_TARGET,
    WIDE_INTEGRITY_CHECK_TARGET,
    REGISTER_FILE_SELECT_DATA_TARGET,
    REGISTER_FILE_SELECT_CHECK_TARGET,
    REGISTER_FILE_WRITE_TARGET,
    PROTECTED_REGISTER_TARGET,
    WIPE_CONTROL_TARGET,
    REGISTER_FILE_TARGET,
    MASKED_AND_COMB_TARGET,
    MASKED_AND_TARGET,
    MASKED_CORE_STEP_TARGET,
    MASKED_CORE_STATE_TARGET,
    BYTE_ASSEMBLER_TARGET,
    MASKED_SHELL_CONTROL_TARGET,
    MASKED_SHELL_STATE_TARGET,
    BOARD_TRANSPORT_CONTROL_TARGET,
    BOARD_TRANSPORT_STATE_TARGET,
    MASKED_CORE_TARGET,
    MASKED_SHELL_TARGET,
    BOARD_TRANSPORT_TARGET,
)


def yosys_script(
    target: EquivalenceTarget, *, gate_mutation: str | None = None
) -> str:
    if target.proof_retained_cells and not target.compositional:
        raise ValueError(
            f"{target.module}: proof-retained cells require compositional mode"
        )
    sources = " ".join(target.sources)
    commands = [
        f"read_verilog -sv {sources}",
        f"hierarchy -top {target.module}",
        "proc",
    ]
    if target.proof_retained_cells:
        for cell in target.proof_retained_cells:
            commands.append(f"select -assert-count 1 {cell}")
        cells = " ".join(target.proof_retained_cells)
        commands.append(f"setattr -set keep_hierarchy 1 {cells}")
    if not target.compositional:
        commands.append("flatten")
    commands.extend(
        (
            "opt_clean",
            # Stop equiv_opt immediately before proof so the same explicit flow
            # can be mutation-tested. Combinational targets use direct SAT;
            # sequential targets normalize reset and use temporal induction.
            "equiv_opt -run :prove synth",
        )
    )
    if gate_mutation is not None:
        commands.extend(("cd gate", gate_mutation, "cd .."))
    if target.compositional:
        commands.extend(
            (
                "equiv_make gold gate equiv",
                "hierarchy -top equiv",
                # Match only independently proved user-module boundaries. In
                # particular, do not use -icells: symmetric generic cells can
                # produce speculative and false internal correspondences.
                "equiv_struct -fwd",
            )
        )
    elif target.sequential:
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

    # Each deliberate gate-level semantic change must fail specifically at the
    # equivalence assertion, rather than during parsing or synthesis.
    for target in TARGETS:
        if target.gate_mutation is None:
            continue
        negative = run_yosys(
            yosys,
            yosys_script(target, gate_mutation=target.gate_mutation),
        )
        negative_output = output_for(negative)
        if negative.returncode == 0:
            raise AssertionError(f"{target.module}: mutation unexpectedly passed")
        if "unproven $equiv" not in negative_output:
            raise AssertionError(
                f"{target.module}: mutation failed for the wrong reason\n"
                f"{negative_output}"
            )
        print(f"synthesis equivalence: {target.module} mutation rejected")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
