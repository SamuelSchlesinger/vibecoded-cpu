# Security status

C256 is experimental cryptographic hardware. No current revision should be
treated as side-channel resistant or suitable for protecting production keys.

## Currently checked

- Canonical instruction encodings and operand validation in the Rust model.
- Arithmetic and logical unit behavior against independent randomized vectors.
- SystemVerilog instruction semantics with SMT-backed assertions.
- One-cycle, operand-independent latency for the current combinational
  execution-unit instructions.
- Canonical decoding for every 32-bit instruction word.
- Exhaustive next-state properties for retirement, overflow containment,
  terminal faults, and terminal-state stability in the control module.
- Sequential retirement and terminal illegal-instruction behavior in
  deterministic randomized tests and a ten-step compositional bounded model
  check.
- Atomic storage of each 256-bit register and its 56 check bits, with a base
  proof and a successful temporal-induction proof.
- Detection of every one-, two-, or three-bit corruption within a protected
  312-bit register word. The code theorem is proved per 39-bit lane, and the
  eight-lane construction preserves that guarantee for up to three corruptions
  across the complete word.
- Full-core fault simulations covering all 312 single-bit corruptions plus 128
  deterministic samples each of double- and triple-bit corruption.
- A 256-word protected program memory. Each instruction and its seven check bits
  are read with registered, fixed latency; bounds violations, uninitialized
  fetches, and integrity failures enter the terminal fault path. Concrete
  machine tests cover all 39 single-bit corruptions of a fetched program word.
- A 256 x 256-bit protected data memory with registered, fixed-latency loads and
  stores. Uninitialized or integrity-failing loads fault without retirement.
  Concrete machine tests cover all 312 single-bit corruptions of an exercised
  data word.
- Fixed instruction timing in the current machine wrapper: ordinary ALU and
  halt instructions take two machine clocks (fetch and retire), while `wld` and
  `wst` take three (fetch, issue, and response/retire). Data-memory addresses are
  immediate fields in public instructions, not secret register values.
- A fixed 32-cycle core scrub schedule that overwrites all 32 protected
  registers and clears arithmetic flags, coordinated with a 256-cycle scrub of
  all data-memory words. The machine reports completion only after both finish.
  An explicit wipe aborts the current context; decode, counter, instruction,
  register-integrity, and memory faults start the same scrub automatically.
- Base and temporal-induction proofs of the wipe-controller transition relation,
  at both five- and eight-bit address widths, plus simulations of explicit and
  automatic wipe completion.
- A standalone first-order Boolean-masked AND primitive with one registered
  cycle of latency, an explicit 256-fresh-bit valid/ready contract, wipe
  clearing, exhaustive RTL recombination assertions, 4,096 concrete vectors,
  and exhaustive one-bit distribution checks for 13 named stable wires.

## Not yet established

- A production-complete processor, key sideload path, or entropy path.
- Wiping of future key, mask, entropy, or released-result state. Program memory
  is treated as public and deliberately retained across a wipe; it is not a
  secret-remanence boundary.
- Integrity protection for the program counter, instruction counter, flags,
  terminal-state bits, instruction input, or control interconnect.
- Detection of register corruption before the affected register is read. A
  corrupted register that is overwritten before use need not raise a fault.
- Detection of four or more register-word corruptions, correction of any
  corruption, or resistance to faults that cancel before an integrity check.
- End-to-end masked ISA, register, memory, key, or entropy execution. The
  standalone AND gadget has a source-level stable single-probe argument only;
  transition, glitch, multi-probe, netlist, and physical leakage models remain
  unproved.
- Post-synthesis share separation or placement-and-routing constraints.
- Power, EM, timing, or fault-injection resistance on an FPGA or ASIC.
- Physical data remanence guarantees. The current claim is a digital RTL
  overwrite schedule, not an analog erasure measurement.
- Secure boot, lifecycle management, debug locking, or tamper response.
- Independent review or certification.
- An unbounded proof of the complete sequential core. Atomic protected-register
  storage is inductive and the control transition is exhaustive, but the
  top-level composition check remains bounded and uses explicit contracts for
  the already-proved datapath and fault-free register file.
- An unbounded or full-depth formal proof of either memory. The data-memory
  controller has a reduced-depth, six-step compositional trace proof under an
  explicit integrity contract; the concrete 256-word memories are covered by
  Verilator behavior and fault campaigns. The top-core formal harness currently
  excludes `wld` and `wst` and does not prove the machine wrapper end to end.

Passing the current tests establishes functional properties only. It does not
establish the absence of physical side channels.

Security-sensitive reports should include the commit or source archive, exact
tool versions, failing command, and smallest available reproducer.
