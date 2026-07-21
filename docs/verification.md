# Verification strategy and current evidence

## Independent representations

C256 uses several intentionally different representations of the design:

- `src/lib.rs` is the Rust architectural model.
- `rtl/c256_exec.sv` is the synthesizable execution unit.
- `rtl/c256_decode.sv` is the canonical instruction decoder.
- `rtl/c256_control.sv` is the exhaustive public-state transition function.
- `rtl/c256_protected_register.sv` atomically stores one data/check pair.
- `rtl/c256_register_file.sv` composes 32 protected registers and checks both
  source operands.
- `rtl/c256_wipe_control.sv` emits the fixed address sequence for register
  scrubbing.
- `rtl/c256_core.sv` is the sequential register machine.
- `rtl/c256_program_memory.sv` is the protected, registered program store.
- `rtl/c256_data_memory.sv` is the protected, registered data store.
- `rtl/c256_machine.sv` composes the loader, memories, core, and wipe completion
  tree.
- `rtl/c256_masked_and_comb.sv` and `rtl/c256_masked_and.sv` implement the
  masked nonlinear gadget and its registered entropy handshake.
- `rtl/c256_masked_decode.sv` and `rtl/c256_masked_exec.sv` define the restricted
  masked instruction profile and sharewise linear datapath.
- `rtl/c256_masked_register_file.sv` composes two named protected share banks.
- `rtl/c256_masked_core_step.sv` defines the complete combinational masked-core
  transition, including entropy gating, writeback, and next-state selection.
- `rtl/c256_masked_core_state.sv` stores the pending, wipe-edge, retirement,
  terminal, PC, and instruction-count state.
- `rtl/c256_masked_core.sv` composes the transition and state modules with
  dual-bank state and the registered nonlinear gadget.
- `rtl/c256_byte_assembler.sv` assembles and explicitly erases one
  least-significant-first 256-bit byte stream.
- `rtl/c256_masked_fpga_shell_control.sv` and
  `rtl/c256_masked_fpga_shell_state.sv` separate narrow-interface arbitration
  from the captured provisioning state.
- `rtl/c256_masked_fpga_shell.sv` composes two share assemblers, one entropy
  assembler, and the masked core behind a 142-bit FPGA-facing boundary.
- `rtl/c256_board_transport_control.sv` and
  `rtl/c256_board_transport_state.sv` separate public byte-protocol policy from
  parser, response, and sticky-event storage.
- `rtl/c256_masked_board_transport.sv` composes the exact 50-bit production
  boundary around the masked FPGA shell.
- `tests/differential.py` uses Python integers as an independent ALU oracle.
- `tests/core_differential.py` independently models instruction sequencing and
  terminal faults.
- `tests/integrity_faults.py` injects corruptions through verification-only RTL
  ports and checks fail-closed behavior.
- `tests/wipe.py` checks explicit-abort and automatic terminal-fault scrubs.
- `tests/machine.py` checks fixed fetch/data timing, memory fault containment,
  and whole-machine wipe completion.
- `formal/*.sv` contains RTL assertions translated by Yosys and proved by Z3.
- `formal/prove_isa.py` proves encoding structure directly with Z3 bit-vectors.
- `formal/prove_masked_and_probing.py` checks the gadget's scoped one-bit stable
  single-probe distributions.
- `formal/check_netlist_separation.py` audits generic-gate, iCE40-primitive,
  and ECP5-primitive masked-core/shell/board artifacts for mapped-hierarchy
  closure and share/entropy-domain isolation.
- `tests/netlist_separation.py` injects seven structural violations into each
  mapping profile and requires the netlist audit to reject each one.
- `formal/check_ecp5_planning.py` applies conservative ECP5-85 LUT/register
  budgets, reports the raw-core interface overflow, enforces the shell's
  package-I/O planning bound, and pins the board top to exactly 50 port bits.
- `tests/ecp5_planning.py` checks the positive budget result and requires LUT
  and register overflow mutations to fail; the shell profile also requires an
  interface-overflow mutation to fail.
- `formal/check_c256_board.py` cross-checks the C256 Board v0 manifest against
  the exact RTL boundary, frozen ECP5 package facts, four domain banks,
  connector returns, clock and I/O policy, and deterministically rendered LPF.
- `tests/c256_board.py` requires nine physical-definition mutations to fail;
  `formal/check_c256_board_route.py` and `tests/c256_board_route.py` separately
  pin the accepted pack/route report schema and exact resource inventory.
- `formal/c256_byte_assembler_formal.sv` proves buffer update, hold, consume,
  and erasure behavior by base checking and temporal induction.
- `formal/c256_masked_fpga_shell_formal.sv` proves framed provisioning and
  staging-clear invariants against an explicit nondeterministic core contract.
- `formal/c256_masked_board_transport_formal.sv` proves parsing, snapshots,
  response stability, fault behavior, and zeroization against an explicit
  nondeterministic inner-shell contract.
- `sim/c256_masked_fpga_shell_main.cpp` exercises the complete concrete shell,
  core, protected banks, and masked AND together.
- `sim/c256_masked_board_transport_main.cpp` exercises the complete concrete
  stack only through the 50-bit production interface.
- `tests/masked_register_formal_mutation.py` requires the dual-bank formal gate
  to reject secret-dependent premature wipe completion.
- `tests/synth_equivalence.py` compares selected security-critical
  combinational and sequential RTL with fully synthesized generic-gate forms
  and requires deliberate mutations to fail.

Sharing an encoding assignment does not make two executable models independent.
The Rust, Python, and SystemVerilog semantics are therefore handwritten and
cross-checked rather than generated from one implementation.

## Required local gate

`make test` performs:

1. Rust formatting, warning-free Clippy, and Python syntax compilation.
2. Rust architectural-model, assembler, and tool tests.
3. Verilator lint of the complete machine, masked gadget, masked register file,
   masked core, masked FPGA shell, and masked board-transport tops.
4. 6,600 edge and deterministic-random execution-unit vectors.
5. A 4,033-instruction randomized sequential program plus three illegal
   programs covering unknown opcode, reserved bits, and unused operands.
6. All 312 single-bit register/check corruptions and 128 deterministic samples
   each of double- and triple-bit corruption through the Verilated core.
7. Core tests that explicit and fault-triggered 32-cycle wipes clear every
   register, every register check field, and all flags.
8. Machine tests for valid fetch timing, invalid program lengths, out-of-range
   and uninitialized fetches, and all 39 single-bit corruptions of one fetched
   instruction word.
9. Machine tests for `wld`/`wst` timing and round trips, uninitialized loads, all
   312 single-bit corruptions of one exercised data word, and coordinated
   256-cycle wipe completion.
10. 4,096 masked-AND vectors covering exact shares, recombination, entropy
    backpressure, fixed latency, throughput, output holding, and wipe clearing;
    exhaustive 256-bit RTL recombination assertions; and exhaustive
    distribution checks for 13 stable one-bit probes.
11. All 624 single-bit corruptions across either protected share word and a
    synchronized 32-cycle dual-bank wipe.
12. Concrete masked-core execution for exact-share and recombined XOR, NOT,
    rotate, and AND results; entropy backpressure; deferred AND retirement;
    halt; and a used-share integrity fault followed by complete automatic wipe.
13. Concrete FPGA-shell execution covering start priority, core-idle frame
    admission, lockstep byte order, atomic provisioning, abort, instruction
    exclusion, entropy assembly and consumption, masked XOR/AND execution,
    explicit wipe, fault-triggered erasure, and the 32-cycle core scrub.
14. Concrete board-transport execution through the exact production interface,
    covering fragmented public frames, physical-reset erasure, paired
    provisioning, abort, status/counter snapshots, response backpressure,
    separate entropy, XOR/AND execution, explicit wipe, malformed input,
    terminal lockout, and transport/shell staging zeroization.
15. Exhaustive SMT proofs of all execution-unit opcode outputs and canonical
    decoding for every 32-bit instruction word.
16. Exhaustive masked-profile proofs of canonical subset decoding, source-use
    metadata, and recombined linear-operation semantics.
17. Exhaustive SMT proof of the control next-state relation, including deferred
    memory issue, terminal states, integrity faults, and counter overflow.
18. Exhaustive RTL and direct-Z3 proofs that every one-, two-, or three-bit
    corruption in a 39-bit integrity lane has nonzero syndrome.
19. A twelve-step base check and successful temporal-induction proof that a
    protected register resets coherently and updates or holds its data/check
    pair atomically.
20. Twelve-step base checks and successful temporal-induction proofs of the wipe
    controller at five- and eight-bit address widths.
21. Exhaustive wipe-priority and one-hot register-write assertions, plus
    12-step base checks and successful temporal-induction proofs that an
    arbitrary protected slot is zero by wipe completion and both masked-bank
    controllers remain synchronized with a reference transition model. A
    secret-dependent premature-completion mutation must fail.
22. A six-global-step, two-address compositional data-memory proof covering
    reset, registered response timing, uninitialized reads, and store/load
    coherence under a declared integrity contract.
23. A ten-global-step compositional ordinary-core proof of instruction
    retirement, terminal-state stability, illegal-instruction containment, and
    overflow containment.
24. A 12-global-step compositional masked-core proof of entropy gating, linear
    retirement, deferred AND retirement, illegal/counter faults, and terminal
    state stability.
25. A 12-global-step board-transport proof and successful temporal-induction
    step for parser invariants, exact framing and handshakes, response stability,
    snapshots, sticky events, terminal cancellation, malformed-input wipe, and
    zeroization. An ignored-command fault mutation must fail.
26. Direct Z3 proofs of opcode uniqueness, encoding injectivity, reserved-bit
    non-aliasing, and wide-add decomposition.
27. RTL-to-synthesis equivalence for lane and wide integrity logic, register-bank
    selectors and write logic, the protected register, wipe controller, the
    complete bank by proved-module composition, the masked-AND network and
    wrapper, the masked-core transition and state register, and the complete
    sequential masked core by proved-module composition. The byte assembler,
    shell control/state, transport control/state, and complete shell/board
    compositions use the same method. Thirteen semantic mutation tests must
    fail.
28. Generic-gate, iCE40-primitive, and ECP5-primitive synthesis followed by
    complete reachable-hierarchy classification and three-domain taint
    propagation over every mapped integration primitive, plus seven fail-closed
    mutations per audited top/profile.
29. Conservative ECP5-85 pre-route planning gates for LUT4 and register use on
    the raw core, shell, and board top. The raw 883-bit interface is reported as
    a laboratory-only overflow, the 142-bit shell must pass the package-I/O
    bound, and the board boundary must remain exactly 50 bits. Two raw-core and
    three shell/board planning mutations must fail.
30. C256 Board v0 manifest, package-fact, four-bank domain, connector-return,
    25 MHz clock, I/O policy, and generated-LPF checks with nine negative
    mutations, plus pack/route report-schema tests with eight negative
    mutations. The separate `make c256-board-pack` gate also runs nextpnr and
    requires the exact 50-I/O, one-clock, LUT, and register inventory.

## Proof boundary

The execution unit, decoder, integrity lane, and control transition properties
are combinational and exhaustive over their inputs. The protected-register
storage proof has both a bounded base case and a successful induction step, so
its atomic update/hold property is unbounded.

The wipe-controller transition relation likewise has bounded base evidence and
a successful induction step for both the five-bit register and eight-bit memory
address schedules. Exact 32-cycle core and 256-cycle machine completion, flag
clearing, data-memory clearing, and terminal lifecycle behavior are tested
through the concrete Verilated designs. The formal top-level harnesses hold
`secure_wipe_i` inactive, so they do not constitute a formal whole-core or
whole-machine wipe theorem.

The sequential data-memory proof instantiates the real parameterized controller
at a two-address depth and ranges over arbitrary requests, writes, addresses,
and data. It substitutes `formal/c256_wide_integrity_contract.sv` for the
concrete parity network; the actual eight-lane encoder/checker is proved
separately. This establishes the bounded controller trace properties, not
full-depth equivalence or an unbounded theorem. Concrete 256-word behavior and
single-bit fault handling are exercised by Verilator. Program-memory sequencing
currently has simulation and integrity-code evidence but no dedicated formal
trace harness.

The masked-AND combinational correctness proof is exhaustive over all 256-bit
share and random inputs. Its eight-step sequential proof checks request/random
pairing, exact one-cycle response behavior, holding, and wipe clearing. The
separate distribution checker enumerates every mask/random assignment for one
bit and every unmasked input pair. It proves only stable single-wire
source-network independence under ideal fresh independent randomness; it is not
a glitch, transition, netlist, multi-probe, or physical leakage theorem.

The masked register file has concrete dual-bank composition and fault/wipe
evidence. Its two banks instantiate the same protected register file. The
bank's selectors, write arbitration and integrity generation, integrity checks,
atomic storage element, and wipe controller are each proved through synthesis;
the wiring-only 32-entry wrapper is then proved compositionally across those
retained boundaries.

The source-level wipe theorem is also compositional and unbounded. A wipe-only
bank contract contains the concrete controller but abstracts unrelated operand
data. Two instances inside the actual masked-register wrapper are proved by
temporal induction to match an independent reference state on busy, done,
write-enable, and write address. A separate harness combines the concrete wipe
controller and protected storage element with the exhaustively checked write
arbitration contract. It selects an arbitrary slot and inductively proves its
data and check fields are zero when the sweep passes it and at completion. The
arbitrary five-bit selection covers all 32 slots. This proves a digital
overwrite schedule, not that the two named hierarchy instances occupy separated
cells or routing resources and not analog remanence.

The 12-step masked-core proof is also assume-guarantee.
`formal/c256_masked_register_file_contract.sv` supplies arbitrary fault-free
operand shares, reports no integrity faults or wipe activity, and does not model
write/read coherence. `formal/c256_masked_and_contract.sv` preserves the proven
acceptance, one-cycle registered response, output holding, and wipe transitions,
but leaves result shares symbolic. Consequently the top proof establishes
bounded controller sequencing, entropy gating, legal linear retirement,
deferred AND retirement, illegal/counter fault containment, and terminal-state
stability. It does not establish masked architectural-state equivalence or
whole-core integrity/wipe behavior. Those integration paths currently have
concrete Verilator evidence; the data equations and integrity blocks have their
separate proofs.

The byte assembler has a 12-step base check and successful temporal-induction
step. It proves readiness, exact placement of every accepted byte, stability of
every non-selected byte, completed-word holding, consumption erasure, and
clear/reset erasure. An arbitrary watched-byte index lifts the local stability
assertion across all 32 byte positions. A retained-data source mutation must
produce a counterexample.

The 12-step FPGA-shell proof is compositional. Its core contract permits
arbitrary ready and public-status behavior while preserving reset and explicit
wipe gating. Under that adversarial boundary, the proof checks that both share
assemblers remain synchronized, provisioning reaches the core only as a
complete pair, instructions and provisioning never overlap, the captured
address remains stable, and abort/wipe/terminal clears erase all staging state.
It is a protocol and zeroization proof, not a theorem about the concrete core's
architectural data or a physical leakage model.

The 12-step board-transport proof is likewise compositional. Its inner-shell
contract permits arbitrary request readiness, public status, events, PC, and
instruction count while maintaining reset behavior. The proof checks all parser
states and buffers, least-significant-first instruction assembly, exact
ready/valid equations, held responses, counter/status snapshots, sticky-event
capture and clear, fault monotonicity, malformed-command/address wipe,
read-only terminal diagnostics, and cancellation/zeroization. Temporal
induction establishes those invariants beyond the bounded trace. This is a
public protocol/state proof, not a theorem about share values or physical
leakage.

`make equivalence` preprocesses every selected target and runs the complete
generic Yosys `synth` flow. Structural reduction and direct SAT prove the lane
and wide integrity logic, bank selectors and write logic, masked-AND source
network, all logic inside `c256_masked_core_step`, and all logic inside
`c256_masked_fpga_shell_control`, and all logic inside
`c256_board_transport_control` for every input; current core state is represented
as unconstrained inputs. After asynchronous-reset normalization, temporal
induction proves the protected-register storage element, wipe controller,
registered `c256_masked_and` wrapper, byte assembler,
`c256_masked_core_state`, `c256_masked_fpga_shell_state`, and
`c256_board_transport_state`.

The complete 32-entry bank uses a separate compositional flow. Its wrapper
retains only the independently proved user-module boundaries and otherwise
contains wiring. Forward structural equivalence proves that wiring unchanged
through full synthesis. The proof deliberately does not use Yosys `-icells` or
ignore unknown cells: speculative correspondences between symmetric internal
generic cells could be unsound. Negative tests force synthesized protected
state, a bank output, a masked result bit, response validity, public core state,
byte/parser-buffer state, shell/transport control and state, and complete
core/shell/board outputs and are accepted only when `equiv_status` reports an
unproven cell.

The complete sequential masked core uses the same sound compositional rule.
Its proof flow retains the already proved transition and state modules alongside
the source-retained protected banks and registered masked-AND boundary, while
the dual-bank glue and top-level wiring remain visible. Forward structural
equivalence proves the complete input/output composition unchanged through full
synthesis, and a forced synthesized `fault_o` mutation is rejected. These two
proof-only retained boundaries are not trust boundaries in `make netlist`: the
security netlist flattens and taint-checks the transition and state logic gate by
gate. Only the protected banks and masked AND remain retained there.

The complete FPGA shell is also proved compositionally. Its flow retains the
already proved core, all three byte assemblers, shell control, and shell state;
the remaining wrapper wiring stays visible. Forward structural equivalence
proves that composition unchanged through full synthesis, and a forced
provisioning-ready mutation is rejected. The ECP5 security artifact does not
retain the shell control, state, or assemblers: those are flattened and audited
as mapped integration logic.

The complete board top uses the same flow. It retains the independently proved
shell, transport control, and transport state; the remaining 50-bit wrapper
wiring stays visible. Forward structural equivalence proves that composition
unchanged through full synthesis, and a forced response-valid mutation is
rejected. The ECP5 security artifact flattens and audits the transport logic as
mapped integration cells.

The netlist audit is a fail-closed structural analysis of generic-gate,
iCE40-primitive, and ECP5-primitive JSON emitted by the locally installed
Yosys. It requires exactly two retained `c256_register_file` cells and one
retained `c256_masked_and` cell, then taint-checks the mapped integration logic
around them. It also recursively expands every retained instance, requires the
exact reviewed user-module graph, and rejects any leaf cell outside the selected
mapping profile. Gadget outputs are explicitly relabeled as reviewed remasked
shares; this is the sole allowed cross-domain boundary.

The current generic artifact has 14,711 mapped integration cells and 125,063
instance-expanded mapped cells. The iCE40 artifact has 10,522 mapped integration
primitives and 62,556 instance-expanded primitives. The ECP5 artifact has
11,441 mapped integration primitives and 63,075 instance-expanded primitives.
The narrow ECP5 shell artifact has 14,887 mapped integration primitives and
66,521 instance-expanded primitives; it labels 15,361 sensitive-domain bits and
finds zero forbidden mixing. The board artifact has 14,247 mapped integration
primitives and 65,881 instance-expanded primitives; it labels 14,504
sensitive-domain bits, finds zero forbidden mixing, and has exactly 50 port
bits. The FPGA profiles are genuine primitive mappings, but no placed/routed
fit, timing result, or bitstream is established. Each audited top/profile is
sensitive to generated structure and has seven fail-closed mutations; none is
an equivalence proof or a physical leakage theorem. See
[`technology.md`](technology.md).

The complete ordinary top-level core is not proved unbounded. Its ten-step proof
is assume-guarantee: `formal/c256_exec_contract.sv` keeps 256-bit results symbolic
while preserving the control behavior exhaustively established for the concrete
ALU, and `formal/c256_register_file_contract.sv` models arbitrary fault-free
operands. The latter assumption is supported by the real encoder/checker theorem
and the inductive protected-register storage theorem. The real bank's address
selection, write distribution, and full wrapper composition additionally have
the synthesis-equivalence proof described above. The top-core harness
explicitly excludes `wld` and `wst`; their defer/retire paths are covered by the
exhaustive combinational control proof and concrete machine tests, not by the
ten-step sequential theorem.

An earlier attempt to flatten the complete ALU, 32-register array, integrity
network, and control logic into one ten-step SMT query timed out in Z3 at step
five. The compositional split is therefore part of the proof boundary, not an
implementation detail to conceal.

These checks concern digital functional behavior. They do not model gate
glitches, transitions, physical placement, power, EM emissions, analog faults,
or entropy quality.
