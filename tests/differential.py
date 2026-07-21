#!/usr/bin/env python3
import random
import subprocess
import sys

MASK = (1 << 256) - 1
def model(opcode, lhs, rhs, immediate, carry, borrow):
    result = 0
    carry_out = 0
    borrow_out = 0
    legal = 1
    write = 1
    halt = 0
    if opcode == 0x00:
        write = 0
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
        total = lhs + rhs + (carry if opcode == 0x09 else 0)
        result = total & MASK
        carry_out = total >> 256
    elif opcode in (0x0A, 0x0B):
        subtrahend = rhs + (borrow if opcode == 0x0B else 0)
        result = (lhs - subtrahend) & MASK
        borrow_out = int(lhs < subtrahend)
    elif opcode == 0x10:
        result = ((lhs << immediate) | (lhs >> ((256 - immediate) % 256))) & MASK
    elif opcode == 0x11:
        result = ((lhs >> immediate) | (lhs << ((256 - immediate) % 256))) & MASK
    elif opcode in (0x12, 0x13):
        write = 0
    elif opcode == 0x3F:
        write = 0
        halt = 1
    else:
        legal = 0
        write = 0
    return result, carry_out, borrow_out, int(result == 0), legal, write, halt


def vectors():
    edge = [0, 1, MASK, 1 << 255, (1 << 128) - 1]
    for opcode in range(64):
        for lhs in edge:
            for rhs in edge:
                yield opcode, lhs, rhs, 0, 0, 0
    generator = random.Random(0xC256)
    for _ in range(5000):
        yield (
            generator.randrange(64),
            generator.getrandbits(256),
            generator.getrandbits(256),
            generator.randrange(256),
            generator.randrange(2),
            generator.randrange(2),
        )


def main():
    simulator = sys.argv[1] if len(sys.argv) > 1 else "build/obj_dir/Vc256_exec"
    cases = list(vectors())
    request = "".join(
        f"{opcode:x} {lhs:064x} {rhs:064x} {immediate:x} {carry:x} {borrow:x}\n"
        for opcode, lhs, rhs, immediate, carry, borrow in cases
    )
    process = subprocess.run([simulator], input=request, text=True, capture_output=True, check=True)
    responses = process.stdout.splitlines()
    if len(responses) != len(cases):
        raise AssertionError(f"expected {len(cases)} RTL responses, received {len(responses)}")
    for index, (case, response) in enumerate(zip(cases, responses, strict=True)):
        fields = response.split()
        actual = (int(fields[0], 16), *(int(field) for field in fields[1:]))
        expected = model(*case)
        if actual != expected:
            raise AssertionError(f"case {index} {case}: expected {expected}, got {actual}")
    print(f"differential: {len(cases)} vectors passed")


if __name__ == "__main__":
    main()
