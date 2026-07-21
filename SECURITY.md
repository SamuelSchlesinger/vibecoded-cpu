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
  word. Temporal induction additionally proves both bank controllers agree with
  an independent wipe-state model on busy, done, write-enable, and write address.
  An arbitrary-slot induction proves every data/check slot is zero at completion,
  and an exhaustive combinational proof checks wipe priority and one-hot write
  decoding. A secret-dependent premature-completion mutation is rejected.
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
- A 142-bit masked FPGA shell with distinct eight-bit share inputs, a separate
  eight-bit entropy input, idle-gated address framing, 32 lockstep
  least-significant-first share-byte transfers, atomic paired commit, and
  instruction exclusion during a provisioning frame. Concrete tests cover
  start priority, core-idle admission, byte order, abort, XOR/AND execution,
  entropy consumption, explicit wipe, terminal fault, and staging erasure.
- Base checking and temporal induction for the reusable 32-byte assembler,
  including exact byte placement, completed-word holding, consumption, and
  reset/clear zeroization. A compositional shell proof checks paired share
  counts and valid bits, captured-address stability, atomic provisioning,
  instruction exclusion, and clearing under arbitrary core handshake/status
  behavior. A retained-staging-data mutation is rejected.
- An exact 50-bit board transport with byte-framed public requests/responses,
  distinct paired-share and entropy lanes, stable backpressured responses,
  sticky event snapshots, fail-closed malformed-command/address handling, and
  terminal-state read-only diagnostics. Concrete full-system tests cover
  fragmented frames, physical-reset erasure, provisioning, entropy, execution,
  abort, wipe, status/counters, malformed input, and lockout. A 12-step
  compositional proof plus temporal induction checks parser/state invariants,
  byte assembly, snapshots, stability, cancellation, zeroization, and sticky
  fault behavior; an ignored-command mutation is rejected.
- Exhaustive equivalence before and after full generic Yosys synthesis for the
  lane and wide integrity logic, register-bank selectors and write logic,
  protected-register storage, wipe controller, masked-AND source network and
  registered wrapper, the masked core's extracted combinational transition, and
  its complete public/pending state register. The complete 32-entry protected
  bank and complete sequential masked core are additionally proved by composing
  those independently proved boundaries. The byte assembler, shell control,
  shell state, board-transport control/state, and complete shell and board tops
  are covered by the same component and compositional method. Thirteen
  deliberate protected-state, bank-output, masked-data, response-valid,
  public-state, core-output, buffering, shell/transport-state, and complete-top
  mutations are rejected by the same gate.
- Generic-gate, iCE40-primitive, and ECP5-primitive Yosys synthesis audits that
  require exactly two retained protected share-bank instances, one retained
  masked-AND boundary, the reviewed reachable module graph, and only classified
  mapped leaf cells.
  Three-domain taint propagation checks every mapped integration primitive and
  rejects cross-share/entropy mixing outside the gadget, wrong-bank writes,
  sensitive-tainted public/control paths, or loss of hierarchy. Seven
  deliberate mutations per mapping profile include independent share and
  entropy public leaks.
- An ECP5-85 logic-planning gate that checks the raw core, narrow shell, and
  board transport against conservative 58,800-cell LUT4/register limits. The
  board top maps to 44,310 `LUT4`, 21,441 `TRELLIS_FF`, and 130 `CCU2C` cells.
  It has exactly 50 port bits, fitting the planned 48 exposed GPIO plus onboard
  clock/reset boundary; the raw 883-bit core remains intentionally ineligible
  as a device top. The board audit checks 14,247 mapped integration cells,
  65,881 hierarchy-expanded primitive cells, and 14,504 sensitive-domain bits
  with zero forbidden mixing.

## Not yet established

- A production-complete processor, secure key-sideload path, entropy source, or
  entropy-health path. The masked core's direct provisioning port and the FPGA
  shell/board separate byte lanes are laboratory interfaces: all accept
  externally supplied shares and none isolates long-lived keys from the host
  boundary.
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
- ASIC standard-cell mapping or any placed/routed FPGA or ASIC implementation.
  The iCE40 and ECP5 artifacts close every reachable module over reviewed FPGA
  primitives. C256 Board v0 has a checked custom `LFE5U-85F-6BG381C` package
  assignment, a 25 MHz clock constraint, four distinct I/O-domain banks, and a
  successful complete-design pack. No completed placement/routing, timing,
  bitstream, post-route share-separation result, schematic, or PCB exists. The
  package/pack result is not a physical-security claim.
- Power, EM, timing, or fault-injection resistance on an FPGA or ASIC.
- Physical data remanence guarantees. The current claim is a digital RTL
  overwrite schedule, not an analog erasure measurement.
- Secure boot, lifecycle management, debug locking, or tamper response.
- Independent review or certification.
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
