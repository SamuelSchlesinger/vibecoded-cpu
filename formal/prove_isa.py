#!/usr/bin/env python3
from z3 import BitVec, BitVecVal, Concat, Extract, Or, Solver, ZeroExt, sat

OPCODES = {
    "nop": 0x00,
    "wxor": 0x01,
    "wand": 0x02,
    "wor": 0x03,
    "wnot": 0x04,
    "wli": 0x05,
    "wadd": 0x08,
    "waddc": 0x09,
    "wsub": 0x0A,
    "wsubb": 0x0B,
    "wrol": 0x10,
    "wror": 0x11,
    "wld": 0x12,
    "wst": 0x13,
    "halt": 0x3F,
}


def prove_unsat(name, condition):
    solver = Solver()
    solver.add(condition)
    if solver.check() == sat:
        raise AssertionError(f"{name}: counterexample {solver.model()}")


def main():
    if len(set(OPCODES.values())) != len(OPCODES):
        raise AssertionError("opcode assignments overlap")
    instruction = BitVec("instruction", 32)
    opcode = Extract(31, 26, instruction)
    for mnemonic, value in OPCODES.items():
        prove_unsat(
            f"{mnemonic} opcode extraction",
            (instruction == BitVecVal(value << 26, 32)) & (opcode != value),
        )
    op_a, op_b = BitVec("op_a", 6), BitVec("op_b", 6)
    rd_a, rd_b = BitVec("rd_a", 5), BitVec("rd_b", 5)
    rs1_a, rs1_b = BitVec("rs1_a", 5), BitVec("rs1_b", 5)
    rs2_a, rs2_b = BitVec("rs2_a", 5), BitVec("rs2_b", 5)
    imm_a, imm_b = BitVec("imm_a", 8), BitVec("imm_b", 8)
    encoded_a = Concat(op_a, rd_a, rs1_a, rs2_a, BitVecVal(0, 3), imm_a)
    encoded_b = Concat(op_b, rd_b, rs1_b, rs2_b, BitVecVal(0, 3), imm_b)
    prove_unsat(
        "canonical encoding injectivity",
        (encoded_a == encoded_b)
        & Or(op_a != op_b, rd_a != rd_b, rs1_a != rs1_b, rs2_a != rs2_b, imm_a != imm_b),
    )

    reserved_flip = BitVec("reserved_flip", 3)
    prove_unsat(
        "reserved bits cannot alias canonical encoding",
        (reserved_flip != 0) & (Concat(op_a, rd_a, rs1_a, rs2_a, reserved_flip, imm_a) == encoded_a),
    )

    lhs = BitVec("lhs", 256)
    rhs = BitVec("rhs", 256)
    carry = BitVec("carry", 1)
    wide_sum = ZeroExt(1, lhs) + ZeroExt(1, rhs) + ZeroExt(256, carry)
    prove_unsat("addition split", Extract(255, 0, wide_sum) != lhs + rhs + ZeroExt(255, carry))
    print(f"z3: {len(OPCODES)} opcodes, canonical injectivity, and arithmetic identities proved")


if __name__ == "__main__":
    main()
