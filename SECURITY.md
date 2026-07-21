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
- Two named protected share-register banks with atomic paired writes, combined
  fail-closed integrity reporting, synchronized 32-cycle wipe, and a concrete
  campaign covering all 624 single-bit corruptions across either selected share
  word.
- A restricted masked execution profile for `nop`, `wxor`, `wand`, `wnot`,
  `wrol`, `wror`, and `halt`. Tests cover exact share writeback, recombination,
  entropy stalls, retirement timing, terminal faults, and automatic dual-bank
  wipe.
- A first-order Boolean-masked AND primitive with one registered response cycle,
  an explicit 256-fresh-bit valid/ready contract, wipe clearing, exhaustive RTL
  recombination assertions, 4,096 concrete vectors, and exhaustive one-bit
  distribution checks for 13 named stable wires.
- Exhaustive masked-profile decode and linear-recombination assertions plus a
  12-global-step compositional control proof for entropy acceptance, deferred
  AND retirement, illegal/counter faults, and terminal-state stability.
- Exhaustive equivalence before and after full generic Yosys synthesis for the
  lane and wide integrity logic, register-bank selectors and write logic,
  protected-register storage, wipe controller, masked-AND source network and
  registered wrapper, and the masked core's extracted combinational transition.
  The complete 32-entry protected bank is additionally proved by composing
  those independently proved boundaries through a wiring-only wrapper.
  Deliberate protected-state, bank-output, masked-data, and response-valid
  mutations are rejected by the same gate.
- A generic-gate Yosys synthesis audit that requires exactly two retained
  protected share-bank instances and one retained masked-AND boundary. Taint
  propagation checks every mapped top-level primitive and rejects cross-share
  mixing outside that boundary, wrong-bank writes, secret-tainted public/control
  paths, or loss of hierarchy. Four deliberate netlist mutations confirm those
  failures are detected.

## Not yet established

- A production-complete processor, secure key-sideload path, entropy source, or
  entropy-health path. The masked core's direct two-share provisioning port is a
  laboratory interface and exposes both shares at its boundary.
- Wiping of future key slots, entropy-generator state, masked memory, or
  released-result state. Current masked register and gadget-output state is
  included in the digital wipe path. Program memory is treated as public and
  deliberately retained across a wipe; it is not a secret-remanence boundary.
- Integrity protection for the program counter, instruction counter, flags,
  terminal-state bits, instruction input, or control interconnect.
- Detection of register corruption before the affected register is read. A
  corrupted register that is overwritten before use need not raise a fault.
- Detection of four or more register-word corruptions, correction of any
  corruption, or resistance to faults that cancel before an integrity check.
- A complete masked ISA, masked memory, secure key flow, internal entropy flow,
  or controlled result release. The restricted register execution profile is
  functional, but its AND gadget has a source-level stable single-probe argument
  only; transition, glitch, multi-probe, technology-mapped, and physical leakage
  models remain unproved.
- Technology-library mapping, separate floorplanning regions, placement/routing
  constraints, clock-tree analysis, or post-route share-separation evidence.
- Power, EM, timing, or fault-injection resistance on an FPGA or ASIC.
- Physical data remanence guarantees. The current claim is a digital RTL
  overwrite schedule, not an analog erasure measurement.
- Secure boot, lifecycle management, debug locking, or tamper response.
- Independent review or certification.
- End-to-end RTL-to-netlist equivalence of the sequential masked core. The
  standalone combinational equivalence gate covers the extracted transition and
  the retained masked-AND module has its own sequential equivalence proof, but
  the top-level state flops remain uncovered. Each complete 32-entry protected
  bank is covered compositionally through independently proved selectors, write
  logic, integrity logic, storage, and wipe control; this is not a monolithic
  flattened proof of the complete masked core.
- An unbounded proof of either complete sequential core. Atomic
  protected-register storage is inductive and the common control transition is
  exhaustive, but both top-level composition checks remain bounded and use
  explicit contracts. The masked-core contract leaves register operands and
  registered AND result shares symbolic, so its 12-step proof concerns control
  and timing rather than full architectural-state equivalence.
- An unbounded or full-depth formal proof of either memory. The data-memory
  controller has a reduced-depth, six-step compositional trace proof under an
  explicit integrity contract; the concrete 256-word memories are covered by
  Verilator behavior and fault campaigns. The top-core formal harness currently
  excludes `wld` and `wst` and does not prove the machine wrapper end to end.

Passing the current tests establishes scoped digital functional and structural
properties only. It does not establish the absence of physical side channels.

Security-sensitive reports should include the commit or source archive, exact
tool versions, failing command, and smallest available reproducer.
