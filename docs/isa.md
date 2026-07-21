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
| `0x12` | `wld` | `rd = data_memory[imm8]` |
| `0x13` | `wst` | `data_memory[imm8] = rs1` |
| `0x3f` | `halt` | terminate the current program |

`wadd`, `waddc`, `wsub`, and `wsubb` update the zero flag and their named
carry/borrow flag. Other value-producing instructions update zero and clear
carry and borrow. No revision-zero branch consumes arithmetic flags.

`wld` uses `rd` and `imm8`; its source fields and reserved bits must be zero.
`wst` uses `rs1` and `imm8`; `rd`, `rs2`, and reserved bits must be zero. The
memory address is therefore embedded in the public instruction and cannot be
selected by a secret register value.

The streamed core retires ordinary instructions when accepted and defers memory
instructions until their registered response. In the current machine wrapper,
ordinary instructions, including `halt`, take exactly two clocks (fetch and
retire); `wld` and `wst` take exactly three (fetch, issue, and response/retire).
Latency is independent of operands and stored data. This is a digital timing
contract, not a power-leakage claim.

## Experimental masked profile

`c256_masked_core` accepts the same canonical encodings for only `nop`, `wxor`,
`wand`, `wnot`, `wrol`, `wror`, and `halt`. All other revision-zero opcodes are
illegal at that RTL top. This is a profile restriction, not a second encoding.

Masked linear instructions retire on the acceptance edge. A `wand` is accepted
only together with one fresh 256-bit random word and retires with its registered
gadget response on the following rising edge. If entropy is unavailable, ready
is deasserted and architectural state holds. These schedules are independent of
operand values but expose public opcode and entropy availability. See
[`masking.md`](masking.md) for the representation and proof boundary.
