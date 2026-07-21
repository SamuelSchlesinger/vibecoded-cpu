#!/usr/bin/env python3
from z3 import BitVec, BitVecVal, Extract, If, Solver, Sum, sat

DATA_COLUMNS = [
    0x07, 0x0B, 0x0D, 0x0E, 0x13, 0x15, 0x16, 0x19,
    0x1A, 0x1C, 0x1F, 0x23, 0x25, 0x26, 0x29, 0x2A,
    0x2C, 0x2F, 0x31, 0x32, 0x34, 0x37, 0x38, 0x3B,
    0x3D, 0x3E, 0x43, 0x45, 0x46, 0x49, 0x4A, 0x4C,
]
PARITY_COLUMNS = [1 << index for index in range(7)]


def main():
    columns = DATA_COLUMNS + PARITY_COLUMNS
    if len(columns) != 39 or len(set(columns)) != 39:
        raise AssertionError("integrity columns must be 39 distinct values")
    if any(column.bit_count() % 2 != 1 for column in columns):
        raise AssertionError("every integrity column must have odd Hamming weight")

    corruption = BitVec("corruption", 39)
    weight = Sum([If(Extract(index, index, corruption) == 1, 1, 0) for index in range(39)])
    syndrome = BitVecVal(0, 7)
    for index, column in enumerate(columns):
        syndrome = syndrome ^ If(
            Extract(index, index, corruption) == 1,
            BitVecVal(column, 7),
            BitVecVal(0, 7),
        )

    solver = Solver()
    solver.add(weight >= 1, weight <= 3, syndrome == 0)
    if solver.check() == sat:
        raise AssertionError(f"undetected corruption: {solver.model()}")
    print("z3 integrity: every corruption of one, two, or three bits is detected")


if __name__ == "__main__":
    main()
