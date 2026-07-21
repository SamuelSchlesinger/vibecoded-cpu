#!/usr/bin/env python3
import subprocess
import sys


def encode(opcode, rd=0, immediate=0):
    return (opcode << 26) | (rd << 21) | immediate


def run(simulator, commands):
    process = subprocess.run(
        [simulator], input="\n".join(commands) + "\n", text=True,
        capture_output=True, check=True,
    )
    lines = process.stdout.splitlines()
    header = dict(field.split("=") for field in lines[0].split())
    registers = [int(line.split("=", 1)[1], 16) for line in lines[1:33]]
    return {key: int(value, 16 if key in ("pc", "count") else 10)
            for key, value in header.items()}, registers


def main():
    simulator = sys.argv[1] if len(sys.argv) > 1 else "build/core_obj_dir/Vc256_core"

    preload = [f"{encode(0x05, rd=index, immediate=index + 1):08x}" for index in range(32)]
    external, registers = run(simulator, preload + ["w"])
    expected = {
        "pc": 0, "count": 0, "halted": 1, "fault": 0,
        "wipe_busy": 0, "wipe_done": 1, "wipe_cycles": 32,
        "checks_zero": 1, "carry": 0, "borrow": 0, "zero": 0,
    }
    if external != expected or any(registers):
        raise AssertionError(f"external wipe failed: {external}, registers={registers}")

    auto, registers = run(simulator, preload[:4] + [f"{encode(0x06):08x}", "d"])
    expected = {
        "pc": 16, "count": 4, "halted": 0, "fault": 1,
        "wipe_busy": 0, "wipe_done": 1, "wipe_cycles": 31,
        "checks_zero": 1, "carry": 0, "borrow": 0, "zero": 0,
    }
    if auto != expected or any(registers):
        raise AssertionError(f"automatic fault wipe failed: {auto}, registers={registers}")

    print("wipe: fixed 32-cycle external and automatic terminal-fault scrubs passed")


if __name__ == "__main__":
    main()
