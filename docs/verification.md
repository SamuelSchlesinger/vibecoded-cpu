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
  standalone masked nonlinear gadget and its registered entropy handshake.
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

Sharing an encoding assignment does not make two executable models independent.
The Rust, Python, and SystemVerilog semantics are therefore handwritten and
cross-checked rather than generated from one implementation.

## Required local gate

`make test` performs:

1. Rust formatting, warning-free Clippy, and Python syntax compilation.
2. Rust architectural-model, assembler, and tool tests.
3. Verilator lint of the complete machine wrapper.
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
11. Exhaustive SMT proofs of all execution-unit opcode outputs and canonical
    decoding for every 32-bit instruction word.
12. Exhaustive SMT proof of the control next-state relation, including deferred
    memory issue, terminal states, integrity faults, and counter overflow.
13. Exhaustive RTL and direct-Z3 proofs that every one-, two-, or three-bit
    corruption in a 39-bit integrity lane has nonzero syndrome.
14. A twelve-step base check and successful temporal-induction proof that a
    protected register resets coherently and updates or holds its data/check
    pair atomically.
15. Twelve-step base checks and successful temporal-induction proofs of the wipe
    controller at five- and eight-bit address widths.
16. A six-global-step, two-address compositional data-memory proof covering
    reset, registered response timing, uninitialized reads, and store/load
    coherence under a declared integrity contract.
17. A ten-global-step compositional core proof of ordinary-instruction
    retirement, terminal-state stability, illegal-instruction containment, and
    overflow containment.
18. Direct Z3 proofs of opcode uniqueness, encoding injectivity, reserved-bit
    non-aliasing, and wide-add decomposition.

## Proof boundary

The execution unit, decoder, integrity lane, and control transition properties
are combinational and exhaustive over their inputs. The protected-register
storage proof has both a bounded base case and a successful induction step, so
its atomic update/hold property is unbounded.

The wipe-controller transition relation likewise has bounded base evidence and
a successful induction step for both the five-bit register and eight-bit memory
address schedules. Exact 32-cycle core and 256-cycle machine completion, flag
clearing, data-memory clearing, and terminal lifecycle behavior are tested
through the concrete Verilated designs. The current formal top-level harness
holds `secure_wipe_i` inactive, so it does not constitute a formal whole-core or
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

The complete top-level core is not proved unbounded. Its ten-step proof is
assume-guarantee: `formal/c256_exec_contract.sv` keeps 256-bit results symbolic
while preserving the control behavior exhaustively established for the concrete
ALU, and `formal/c256_register_file_contract.sv` models arbitrary fault-free
operands. The latter assumption is supported by the real encoder/checker theorem
and the inductive protected-register storage theorem. Address-selection wiring
and full-module composition are additionally exercised through the Verilated
core, but this is not claimed as a formal equivalence proof. The top-core harness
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
