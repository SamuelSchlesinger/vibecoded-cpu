# C256 instruction set, revision 0

## Encoding

All instructions are 32 bits and use this common format:

| Bits | Field |
|---|---|
| 31:26 | six-bit opcode |
| 25:21 | destination wide register `rd` |
| 20:16 | first source wide register `rs1` |
| 15:11 | second source wide register `rs2` |
| 10:8 | reserved; must be zero |
| 7:0 | immediate |

An instruction is canonical only if all fields unused by that opcode are zero.
Noncanonical encodings are illegal rather than aliases. This avoids hidden
instruction bits and simplifies fault and decode analysis.

## Revision-zero instructions

| Opcode | Mnemonic | Semantics |
|---:|---|---|
| `0x00` | `nop` | no state change |
| `0x01` | `wxor` | `rd = rs1 XOR rs2` |
| `0x02` | `wand` | `rd = rs1 AND rs2` |
| `0x03` | `wor` | `rd = rs1 OR rs2` |
| `0x04` | `wnot` | `rd = NOT rs1` |
| `0x05` | `wli` | `rd = zero_extend(imm8)` |
| `0x08` | `wadd` | `rd = rs1 + rs2`, set carry |
| `0x09` | `waddc` | `rd = rs1 + rs2 + carry`, set carry |
| `0x0a` | `wsub` | `rd = rs1 - rs2`, set borrow |
| `0x0b` | `wsubb` | `rd = rs1 - rs2 - borrow`, set borrow |
| `0x10` | `wrol` | rotate `rs1` left by `imm8` bits |
| `0x11` | `wror` | rotate `rs1` right by `imm8` bits |
| `0x3f` | `halt` | terminate the current program |

`wadd`, `waddc`, `wsub`, and `wsubb` update the zero flag and their named
carry/borrow flag. Other value-producing instructions update zero and clear
carry and borrow. No revision-zero branch consumes arithmetic flags.

Every listed operation has one-cycle architectural latency independent of its
operands. This is a digital timing contract, not a power-leakage claim.
