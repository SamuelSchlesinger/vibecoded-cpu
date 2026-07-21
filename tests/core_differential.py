#!/usr/bin/env python3
import random
import subprocess
import sys

MASK = (1 << 256) - 1


def encode(opcode, rd=0, rs1=0, rs2=0, immediate=0, reserved=0):
    return (opcode << 26) | (rd << 21) | (rs1 << 16) | (rs2 << 11) | (reserved << 8) | immediate


def run_rtl(simulator, program):
    request = "".join(f"{instruction:08x}\n" for instruction in program)
    process = subprocess.run([simulator], input=request, text=True, capture_output=True, check=True)
    lines = process.stdout.splitlines()
    header = dict(field.split("=") for field in lines[0].split())
    registers = [int(line.split("=", 1)[1], 16) for line in lines[1:]]
    return {
        "pc": int(header["pc"], 16),
        "count": int(header["count"], 16),
        "halted": int(header["halted"]),
        "fault": int(header["fault"]),
        "carry": int(header["carry"]),
        "borrow": int(header["borrow"]),
        "zero": int(header["zero"]),
        "registers": registers,
    }


def run_model(program):
    state = {
        "pc": 0,
        "count": 0,
        "halted": 0,
        "fault": 0,
        "carry": 0,
        "borrow": 0,
        "zero": 0,
        "registers": [0] * 32,
    }
    for instruction in program:
        if state["halted"] or state["fault"]:
            break
        opcode = instruction >> 26
        rd = (instruction >> 21) & 31
        rs1 = (instruction >> 16) & 31
        rs2 = (instruction >> 11) & 31
        reserved = (instruction >> 8) & 7
        immediate = instruction & 255
        canonical = reserved == 0
        canonical &= {
            0x00: (instruction & ((1 << 26) - 1)) == 0,
            0x04: (instruction & 0xFFFF) == 0,
            0x05: (instruction & 0x1FFF00) == 0,
            0x10: (instruction & 0xFF00) == 0,
            0x11: (instruction & 0xFF00) == 0,
            0x3F: (instruction & ((1 << 26) - 1)) == 0,
        }.get(opcode, opcode in (0x01, 0x02, 0x03, 0x08, 0x09, 0x0A, 0x0B) and (instruction & 0x7FF) == 0)
        if not canonical or state["pc"] > 0xFFFFFFFB or state["count"] == 0xFFFFFFFF:
            state["fault"] = 1
            break
        lhs = state["registers"][rs1]
        rhs = state["registers"][rs2]
        write = True
        carry = 0
        borrow = 0
        if opcode == 0x00:
            write = False
            result = 0
        elif opcode == 0x01:
            result = lhs ^ rhs
        elif opcode == 0x02:
            result = lhs & rhs
        elif opcode == 0x03:
            result = lhs | rhs
        elif opcode == 0x04:
            result = (~lhs) & MASK
        elif opcode == 0x05:
            result = immediate
        elif opcode in (0x08, 0x09):
            total = lhs + rhs + (state["carry"] if opcode == 0x09 else 0)
            result = total & MASK
            carry = total >> 256
        elif opcode in (0x0A, 0x0B):
            subtrahend = rhs + (state["borrow"] if opcode == 0x0B else 0)
            result = (lhs - subtrahend) & MASK
            borrow = int(lhs < subtrahend)
        elif opcode == 0x10:
            result = ((lhs << immediate) | (lhs >> ((256 - immediate) % 256))) & MASK
        elif opcode == 0x11:
            result = ((lhs >> immediate) | (lhs << ((256 - immediate) % 256))) & MASK
        elif opcode == 0x3F:
            write = False
            result = 0
            state["halted"] = 1
        else:
            raise AssertionError("canonical model admitted an unknown opcode")
        if write:
            state["registers"][rd] = result
            state["carry"] = carry
            state["borrow"] = borrow
            state["zero"] = int(result == 0)
        state["pc"] += 4
        state["count"] += 1
    return state


def random_program():
    generator = random.Random(0xC256C0DE)
    program = [encode(0x05, rd=index, immediate=generator.randrange(256)) for index in range(32)]
    operations = [0x01, 0x02, 0x03, 0x04, 0x05, 0x08, 0x09, 0x0A, 0x0B, 0x10, 0x11]
    for _ in range(4000):
        opcode = generator.choice(operations)
        rd = generator.randrange(32)
        rs1 = generator.randrange(32)
        rs2 = generator.randrange(32)
        immediate = generator.randrange(256)
        if opcode == 0x04:
            program.append(encode(opcode, rd=rd, rs1=rs1))
        elif opcode == 0x05:
            program.append(encode(opcode, rd=rd, immediate=immediate))
        elif opcode in (0x10, 0x11):
            program.append(encode(opcode, rd=rd, rs1=rs1, immediate=immediate))
        else:
            program.append(encode(opcode, rd=rd, rs1=rs1, rs2=rs2))
    program.append(encode(0x3F))
    return program


def main():
    simulator = sys.argv[1] if len(sys.argv) > 1 else "build/core_obj_dir/Vc256_core"
    programs = [
        random_program(),
        [encode(0x05, rd=1, immediate=0xA5), encode(0x06)],
        [encode(0x05, rd=1, immediate=0xA5), encode(0x01, rd=2, rs1=1, rs2=1, reserved=1)],
        [encode(0x05, rd=1, immediate=0xA5), encode(0x00, immediate=1)],
    ]
    for index, program in enumerate(programs):
        actual = run_rtl(simulator, program)
        expected = run_model(program)
        if actual != expected:
            raise AssertionError(f"program {index}: expected {expected}, got {actual}")
    print(f"core differential: {len(programs)} programs and {len(programs[0])} random instructions passed")


if __name__ == "__main__":
    main()
