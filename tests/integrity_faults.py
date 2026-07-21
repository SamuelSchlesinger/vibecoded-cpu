#!/usr/bin/env python3
import random
import subprocess
import sys


def encode(opcode, rd=0, rs1=0, rs2=0, immediate=0):
    return (opcode << 26) | (rd << 21) | (rs1 << 16) | (rs2 << 11) | immediate


def inject(simulator, bits):
    commands = [f"{encode(0x05, rd=1, immediate=0xA5):08x}"]
    commands.extend(f"f 1 {bit}" for bit in bits)
    commands.append(f"{encode(0x01, rd=2, rs1=1, rs2=1):08x}")
    process = subprocess.run(
        [simulator], input="\n".join(commands) + "\n", text=True,
        capture_output=True, check=True,
    )
    header = dict(field.split("=") for field in process.stdout.splitlines()[0].split())
    actual = {
        "pc": int(header["pc"], 16),
        "count": int(header["count"], 16),
        "halted": int(header["halted"]),
        "fault": int(header["fault"]),
    }
    expected = {"pc": 4, "count": 1, "halted": 0, "fault": 1}
    if actual != expected:
        raise AssertionError(f"corruption {bits}: expected {expected}, got {actual}")


def main():
    simulator = sys.argv[1] if len(sys.argv) > 1 else "build/core_obj_dir/Vc256_core"
    cases = [(bit,) for bit in range(312)]
    generator = random.Random(0x1A7E_6A17)
    cases.extend(tuple(generator.sample(range(312), width)) for width in (2, 3) for _ in range(128))
    for bits in cases:
        inject(simulator, bits)
    print(f"integrity faults: {len(cases)} injected one-, two-, and three-bit corruptions detected")


if __name__ == "__main__":
    main()
