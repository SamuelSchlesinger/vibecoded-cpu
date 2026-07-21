# C256 architecture

## Purpose

C256 is a programmable cryptographic coprocessor. A conventional host processor
loads public programs and data, selects opaque keys, starts a job, and receives
explicitly released results. Secret-dependent computation remains inside C256.

The design optimizes for auditability and a crisp verification boundary before
throughput. It is not a 256-bit variant of the RISC-V ISA.

## Planned machine state

- 32 ordinary 256-bit wide data registers, `w0` through `w31`.
- A small public control path and fixed-width 32-bit instructions.
- Local 256-bit data memory with fixed access latency.
- Carry, borrow, and zero arithmetic flags. Secret flags cannot control public
  branches.
- A fixed-trip-count loop mechanism.
- Dedicated key-sideload and entropy inputs.
- Explicit secure-wipe and terminal-fault states.
- A later masked domain with physically distinct share banks.

There are no caches, predictors, speculative execution, interrupts, or
data-dependent early exits in the cryptographic execution domain.

## Current vertical slice

The current RTL contains a combinational 256-bit execution unit and a sequential
streamed-instruction core with a protected 32-entry register file. Each accepted
operation has one-cycle architectural latency. It implements logical operations,
add/subtract with explicit carry/borrow, 256-bit rotations, and an eight-bit
load-immediate operation. Noncanonical or unknown instructions cause a terminal
fault without retirement or register modification.

Each 256-bit register is stored with 56 check bits. The word is divided into
eight 32-bit lanes, each protected by a systematic linear `[39,32]` code with
seven check bits and minimum distance four. Consequently every one-, two-, or
three-bit corruption across the 312 stored bits is detected when the register
is checked. The design is fail-closed and does not attempt correction.

Both source operands are checked before an instruction can retire. Results and
their check bits are written atomically. A dormant corrupted register is not
scrubbed continuously: it faults when selected as an operand, while overwriting
it with a fresh result restores a valid codeword without first reporting the
old corruption. The program counter, flags, terminal-state bits, and instruction
path do not yet have redundant encodings.

The Rust model supplies the program-level register machine, assembler, and trace
surface. Local instruction/data memory, a loader, and secure wipe are the next
architectural boundary; instructions are currently streamed into the RTL.

## Verification architecture

The project deliberately uses independent representations:

1. Rust defines the executable architectural behavior.
2. SystemVerilog defines the synthesizable implementation.
3. Python/Z3 checks encoding structure and mathematical properties.
4. Yosys SMTBMC translates the RTL itself and asks Z3 to prove assertions.
5. A differential test sends randomized vectors through Verilator and compares
   the results with an independent Python model.

The temporal proof is compositional. The concrete ALU and integrity code are
proved exhaustively in separate harnesses. The top-level sequential harness then
uses explicit contracts that leave data values symbolic while retaining the
proved control guarantees. Protected-register storage is proved separately by
base checking and temporal induction. This keeps assumptions visible and avoids
expanding the same 256-bit parity and ALU networks at every bounded time step.

Instruction encodings may be shared as data, but executable semantics are not
generated into both Rust and RTL from a single implementation. This reduces
common-mode validation failures.

## Hardening direction

The masked domain will expose logical masked registers whose shares reside in
separate physical banks. Linear operations act independently on each bank;
nonlinear operations must be explicit, individually verified gadgets with
declared entropy consumption. Ordinary instructions will have no route between
the banks.

Functional correctness, digital noninterference, masking-model proofs, and
physical leakage testing are distinct gates. None substitutes for another.
