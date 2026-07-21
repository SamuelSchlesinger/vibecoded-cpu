#!/usr/bin/env python3
import subprocess
import sys

MASK = (1 << 256) - 1


def encode(opcode, rd=0, rs1=0, rs2=0, immediate=0):
    return (opcode << 26) | (rd << 21) | (rs1 << 16) | (rs2 << 11) | immediate


def run(simulator, length, writes, faults=(), data_faults=()):
    commands = [f"length {length}"]
    commands.extend(f"{address} {instruction:08x}" for address, instruction in writes)
    commands.extend(f"fault {address} {bit}" for address, bit in faults)
    commands.extend(f"dfault {address} {bit} {after_count}"
                    for address, bit, after_count in data_faults)
    process = subprocess.run(
        [simulator], input="\n".join(commands) + "\n", text=True,
        capture_output=True, check=True,
    )
    lines = process.stdout.splitlines()
    header = dict(field.split("=") for field in lines[0].split())
    registers = [int(line.split("=", 1)[1], 16) for line in lines[1:33]]
    parsed = {key: int(value, 16 if key in ("pc", "count") else 10)
              for key, value in header.items()}
    data_fields = lines[33].split()
    data = int(data_fields[0].split("=", 1)[1], 16)
    initialized = int(data_fields[1].split("=", 1)[1])
    check = int(data_fields[2].split("=", 1)[1], 16)
    return parsed, registers, (data, initialized, check)


def expect_fault(result, registers, data, *, pc, count, cycles):
    expected = {
        "pc": pc, "count": count, "running": 0, "halted": 0, "fault": 1,
        "wipe_busy": 0, "wipe_done": 1, "cycles": cycles,
        "wipe_cycles": 255, "checks_zero": 1,
        "carry": 0, "borrow": 0, "zero": 0,
    }
    if result != expected or any(registers) or data != (0, 0, 0):
        raise AssertionError(f"expected terminal memory fault {expected}, got {result}")


def main():
    simulator = sys.argv[1] if len(sys.argv) > 1 else "build/machine_obj_dir/Vc256_machine"

    program = [
        encode(0x05, rd=1, immediate=0xA5),
        encode(0x04, rd=2, rs1=1),
        encode(0x3F),
    ]
    result, registers, _ = run(simulator, len(program), list(enumerate(program)))
    expected = {
        "pc": 12, "count": 3, "running": 0, "halted": 1, "fault": 0,
        "wipe_busy": 0, "wipe_done": 0, "cycles": 6,
        "wipe_cycles": 0, "checks_zero": 0,
        "carry": 0, "borrow": 0, "zero": 0,
    }
    if result != expected or registers[1] != 0xA5 or registers[2] != (MASK ^ 0xA5):
        raise AssertionError(f"machine execution failed: {result}, registers={registers}")

    for invalid_length in (0, 257):
        result, registers, data = run(simulator, invalid_length, [])
        expect_fault(result, registers, data, pc=0, count=0, cycles=0)

    result, registers, data = run(simulator, 1, [(0, encode(0x00))])
    expect_fault(result, registers, data, pc=4, count=1, cycles=3)

    result, registers, data = run(simulator, 2, [(0, encode(0x00))])
    expect_fault(result, registers, data, pc=4, count=1, cycles=4)

    halt = encode(0x3F)
    for bit in range(39):
        result, registers, data = run(simulator, 1, [(0, halt)], [(0, bit)])
        expect_fault(result, registers, data, pc=0, count=0, cycles=2)

    memory_program = [
        encode(0x05, rd=1, immediate=0xA5),
        encode(0x13, rs1=1, immediate=7),
        encode(0x05, rd=1, immediate=0),
        encode(0x12, rd=2, immediate=7),
        encode(0x3F),
    ]
    result, registers, data = run(
        simulator, len(memory_program), list(enumerate(memory_program)))
    expected = {
        "pc": 20, "count": 5, "running": 0, "halted": 1, "fault": 0,
        "wipe_busy": 0, "wipe_done": 0, "cycles": 12,
        "wipe_cycles": 0, "checks_zero": 0,
        "carry": 0, "borrow": 0, "zero": 0,
    }
    if result != expected or registers[1] != 0 or registers[2] != 0xA5:
        raise AssertionError(f"data-memory round trip failed: {result}, {registers}")
    if data[0] != 0xA5 or data[1] != 1 or data[2] == 0:
        raise AssertionError(f"stored data word is not protected: {data}")

    uninitialized = [encode(0x12, rd=1, immediate=8)]
    result, registers, data = run(simulator, 1, [(0, uninitialized[0])])
    expect_fault(result, registers, data, pc=0, count=0, cycles=3)

    fault_program = [
        encode(0x05, rd=1, immediate=0xA5),
        encode(0x13, rs1=1, immediate=7),
        encode(0x12, rd=2, immediate=7),
        encode(0x3F),
    ]
    for bit in range(312):
        result, registers, data = run(
            simulator, len(fault_program), list(enumerate(fault_program)),
            data_faults=[(7, bit, 2)],
        )
        expect_fault(result, registers, data, pc=8, count=2, cycles=8)

    print("machine: fixed-latency fetch/data memory, 39 program faults, and 312 data faults passed")


if __name__ == "__main__":
    main()
