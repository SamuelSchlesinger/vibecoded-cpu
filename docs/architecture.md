# C256 architecture

## Purpose

C256 is a programmable cryptographic coprocessor. A conventional host processor
loads public programs and data, selects opaque keys, starts a job, and receives
explicitly released results. Secret-dependent computation remains inside C256.

The design optimizes for auditability and a crisp verification boundary before
throughput. It is not a 256-bit variant of the RISC-V ISA.

## Machine state and direction

- 32 ordinary 256-bit wide data registers, `w0` through `w31`.
- A small public control path and fixed-width 32-bit instructions.
- A 256-word protected program memory and 256 x 256-bit protected data memory,
  both with fixed access latency.
- Carry, borrow, and zero arithmetic flags. Secret flags cannot control public
  branches.
- A fixed-trip-count loop mechanism.
- Dedicated key-sideload and entropy inputs.
- Explicit secure-wipe and terminal-fault states.
- An experimental masked domain with two logically distinct protected share
  banks and an explicit nonlinear-gadget boundary.

There are no caches, predictors, speculative execution, interrupts, or
data-dependent early exits in the cryptographic execution domain.

## Ordinary execution profile

The ordinary RTL contains a combinational 256-bit execution unit, a sequential
core with a protected 32-entry register file, and a machine wrapper with a host
loader and local program/data memories. It implements logical operations,
add/subtract with explicit carry/borrow, 256-bit rotations, an eight-bit
load-immediate operation, and fixed-latency wide loads and stores. Noncanonical
or unknown instructions cause a terminal fault without retirement or register
modification.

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

Program memory holds 256 32-bit instructions, each protected by the same
`[39,32]` lane code and an initialized bit. The host may load it only while the
machine is idle. Start latches a public program length; out-of-range,
uninitialized, or corrupt fetches fail closed. Program reads are registered and
take one clock. Including fetch, an ordinary instruction retires in two machine
clocks.

Data memory holds 256 protected 256-bit words. Each word uses the same eight-lane
56-bit check construction as a register and has an initialized bit. `wld` and
`wst` use the public `imm8` field as their address, so secret registers cannot
select a memory address. A request receives a registered response on the next
clock; including instruction fetch and request issue, either operation retires
in three machine clocks. An uninitialized or corrupt load faults before
retirement. Stores atomically replace data, check bits, and initialization state.

The Rust model supplies the program-level ordinary register machine, assembler,
data-memory behavior, and trace surface. The synthesizable wrapper supplies the
minimal loader/start boundary; key sideload, entropy, fixed-trip loops, and
released-result buffers remain future work.

## Masked execution profile

The experimental `c256_masked_core` is a separate streamed-instruction RTL top.
It reuses canonical instruction encoding and common public lifecycle control,
but accepts only `nop`, `wxor`, `wand`, `wnot`, `wrol`, `wror`, and `halt`.
Unsupported or noncanonical instructions fail closed.

Each logical register is represented by two Boolean shares in named
`share0_bank` and `share1_bank` hierarchy instances. Both banks reuse the
ordinary protected-register implementation, so each 256-bit share carries its
own 56 integrity bits. Linear operations act independently on the banks;
`wnot` complements only share zero. `wand` is deferred to the registered
`c256_masked_and` gadget and consumes one fresh 256-bit random word per accepted
operation.

The masked core stalls an otherwise eligible `wand` until `random_valid_i` is
asserted. Linear instructions retire on their acceptance edge; an accepted
`wand` retires with the registered gadget response on the next rising edge.
These are opcode- and entropy-availability-dependent public schedules, not a
physical leakage claim.

`c256_masked_core_step` owns the complete combinational one-cycle transition:
decode, entropy admission, provisioning arbitration, fault/wipe decisions,
writeback selection, and every architectural next-state value, taking protected
boundary responses as inputs. `c256_masked_core_state` owns the pending,
wipe-edge, retirement, terminal, PC, and instruction-count flops. The
`c256_masked_core` top composes those two modules with the retained share-bank
and masked-AND boundaries. This split makes both transition policy and state
storage independently reviewable and comparable before and after generic
synthesis.

The direct `provision_*` port writes an already-shared pair only while the core
is idle. It supports simulation and bring-up; it is not a secure key-sideload
path because both shares are simultaneously visible at the boundary. The masked
top currently has no program/data memory or result-release wrapper.

## Masked FPGA shell

`c256_masked_fpga_shell` is a separate integration top around the raw masked
core. It replaces the two 256-bit provisioning inputs and 256-bit entropy input
with three distinct eight-bit lanes while retaining the public 32-bit
instruction port. Each 256-bit word is transferred as 32 least-significant-first
bytes.

Provisioning begins with an accepted five-bit address frame while the core is
idle. The shell then accepts both share bytes in lockstep, blocks instructions,
holds the captured address stable, and commits the complete pair through one
core provisioning handshake. Provision start has priority over a simultaneous
instruction. Abort, reset, explicit wipe, halt, fault, and wipe-in-progress
erase partial or completed provisioning frames; reset and all terminal/wipe
conditions also erase staged entropy. A completed entropy word is erased when
the core consumes it.

The combinational arbitration policy, the two provisioning state fields, and
the reusable byte assembler are separate modules. This makes each stateful
boundary and the final wiring composition independently synthesis-equivalent.
The exact transaction contract and its non-claims are documented in
[`fpga-shell.md`](fpga-shell.md).

## Masked board transport

`c256_masked_board_transport` is a separate 50-bit integration top around the
FPGA shell. Its public eight-bit request lane submits byte-framed instructions,
provision-start addresses, abort, secure-wipe, and status/counter-read commands;
an independent public response lane returns stable snapshotted bytes under
backpressure. Two eight-bit share lanes retain one atomic paired handshake, and
the eight-bit entropy lane retains an independent handshake.

`c256_board_transport_control` owns combinational parsing, arbitration,
snapshots, and fail-closed policy. `c256_board_transport_state` owns the parser,
payload, response, sticky-event, and transport-fault registers. Unknown
commands, noncanonical register addresses, and invalid parser states set a
sticky transport fault and request an inner wipe. Only public reads remain
available after a terminal event. Physical reset is the only out-of-band
recovery and is required to preempt an abandoned incomplete public frame. See
[`board-transport.md`](board-transport.md) for the exact byte contract.

## Wipe lifecycle

`secure_wipe_i` is an out-of-band abort request. Its rising edge suppresses
instruction acceptance, clears the flags, zeroes the public program/count state,
and makes the core terminal until reset. The register file overwrites one
256-bit data word and its 56 check bits per clock, in addresses 0 through 31.
The standalone core's `wipe_busy_o` covers this interval and `wipe_done_o`
pulses on the final register write, exactly 32 rising edges after the accepted
request.

An instruction-decode, counter-overflow, program-fetch, data-load, or
source-integrity fault starts the same register scrub on the faulting edge. In
that case the fault bit and the faulting `pc`/instruction count remain available
as public diagnostics, while registers and flags are cleared. Reset is required
before either an explicit wipe or a faulted context can execute again. `halt`
is terminal but does not implicitly erase state; the host must request a wipe or
reset according to its lifecycle policy.

The machine wrapper sends the same start pulse to an eight-bit wipe controller
that overwrites all 256 data-memory data/check words and clears their initialized
bits. Register and data scrubs run concurrently, and machine `wipe_done_o` pulses
only on the data-memory final write, exactly 256 rising edges after the accepted
request. Program memory is public and intentionally retained. Securely
sideloaded keys, internal mask/entropy state, and released-result buffers do not
yet exist; each must join the completion tree when introduced. This is a
digital overwrite schedule,
not a physical data-remanence claim.

The masked core starts both share-bank wipe controllers together. Either share's
selected-operand integrity error, illegal decode, or public counter overflow is
terminal and starts the same 32-cycle dual-bank scrub. Pending nonlinear state
and the masked gadget's registered outputs are cleared as part of the fault or
explicit-wipe path. Named hierarchy and synchronized overwrite schedules do not
establish physical separation or analog remanence.

## Verification architecture

The project deliberately uses independent representations:

1. Rust defines the executable architectural behavior.
2. SystemVerilog defines the synthesizable implementation.
3. Python/Z3 checks encoding structure and mathematical properties.
4. Yosys SMTBMC translates the RTL itself and asks Z3 to prove assertions.
5. Yosys direct equivalence compares integrity and protected-state primitives,
   the complete protected register bank by proved-module composition, the
   extracted masked transition and state register, both masked-AND modules, the
   complete sequential masked core, the FPGA-shell buffering/control/state, and
   the board-transport parser/state and complete compositions across generic
   synthesis.
6. A differential test sends randomized vectors through Verilator and compares
   the results with an independent Python model.

The temporal proof is compositional. The concrete ALU and integrity code are
proved exhaustively in separate harnesses. The top-level sequential harness then
uses explicit contracts that leave data values symbolic while retaining the
proved control guarantees. Protected-register storage and both five- and
eight-bit wipe-controller instances are proved separately by base checking and
temporal induction. The masked register composition also has an inductive
dual-controller synchronization proof, while an arbitrary-slot induction and
exhaustive write-arbitration proof establish digital zeroization for every one
of the 32 data/check slots. A reduced-depth sequential data-memory proof uses a
declared integrity contract; the concrete integrity logic is proved
independently. This keeps assumptions visible and avoids expanding the same
256-bit parity and ALU networks at every bounded time step.

Instruction encodings may be shared as data, but executable semantics are not
generated into both Rust and RTL from a single implementation. This reduces
common-mode validation failures.

## Hardening direction

The masked RTL now connects protected logical share banks to sharewise linear
operations and a registered Boolean-masked AND with declared entropy
consumption. Its logical boundaries are reviewable and functionally checked,
but physical share separation, glitch resistance, entropy generation, secure
provisioning, masked memory, and a result-release policy remain open. See
[`masking.md`](masking.md) for the precise proof assumptions and non-claims.

Generic-gate, iCE40-primitive, and ECP5-primitive Yosys synthesis gates preserve
the two named share banks and registered masked-AND boundary. A fail-closed
taint analysis
checks the flattened integration around those retained cells, requires the
complete reachable hierarchy to terminate in reviewed mapped cells, requires
same-domain writeback, rejects sensitive-tainted public/control paths, and
allows share-zero and share-one to meet only at the reviewed gadget. Entropy is
a third sensitive domain and must reach only the gadget randomness input.
Mutation tests cover loss of hierarchy, wrong-bank wiring, an extra mixed cell,
unclassified cells at the top and inside a retained boundary, and independent
share/entropy public leaks.

A separate equivalence gate proves the integrity encoders/checkers, protected
register, wipe controller, register-bank selectors and write logic,
combinational and registered masked-AND modules, and the extracted one-cycle
masked-core transition and sequential state register unchanged by full generic
synthesis. The 32-entry bank and complete masked-core wrappers are proved
compositionally across those independently proved user-module boundaries.
Negative tests alter protected state, a bank output, masked result data,
sequential response validity, public core state, byte/parser buffers,
shell/transport control and state, and complete core/shell/board outputs and
require every mutation to fail.

The next security gate is physical. C256 Board v0 freezes the part, package,
clock, connector architecture, 50-bit logical boundary, and four-bank custom
LPF; Project Trellis/nextpnr successfully packs the complete top. There is no
completed place-and-route result. The design must close timing at 25 MHz before
non-overlapping share regions, controlled routing, clock/reset coupling, and an
explicit post-route leakage model can be evaluated. Expanding the masked
instruction set before that gate would enlarge an unvalidated physical
surface. See
[`technology.md`](technology.md) and
[`physical-roadmap.md`](physical-roadmap.md).

Functional correctness, digital noninterference, masking-model proofs, and
physical leakage testing are distinct gates. None substitutes for another.
