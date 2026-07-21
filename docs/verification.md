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
- `rtl/c256_core.sv` is the sequential register machine.
- `tests/differential.py` uses Python integers as an independent ALU oracle.
- `tests/core_differential.py` independently models instruction sequencing and
  terminal faults.
- `tests/integrity_faults.py` injects corruptions through verification-only RTL
  ports and checks fail-closed behavior.
- `formal/*.sv` contains RTL assertions translated by Yosys and proved by Z3.
- `formal/prove_isa.py` proves encoding structure directly with Z3 bit-vectors.

Sharing an encoding assignment does not make two executable models independent.
The Rust, Python, and SystemVerilog semantics are therefore handwritten and
cross-checked rather than generated from one implementation.

## Required local gate

`make test` performs:

1. Rust formatting and warning-free Clippy.
2. Python syntax compilation.
3. Rust unit and tool tests.
4. Verilator lint.
5. 6,600 edge and deterministic-random execution-unit vectors.
6. A 4,033-instruction randomized sequential program.
7. Three illegal-instruction programs covering unknown opcode, reserved bits,
   and noncanonical unused operands.
8. All 312 single-bit register/check corruptions and 128 deterministic samples
   each of double- and triple-bit corruption through the full Verilated core.
9. Exhaustive SMT proofs of all execution-unit opcode outputs.
10. Exhaustive SMT proof of the canonical decoder.
11. Exhaustive SMT proof of the control next-state relation, including terminal
    states, integrity faults, and counter-overflow containment.
12. Exhaustive RTL and direct-Z3 proofs that every one-, two-, or three-bit
    corruption in a 39-bit integrity lane has nonzero syndrome.
13. A twelve-step base check and successful temporal-induction proof that a
    protected register resets coherently and updates or holds its data/check
    pair atomically.
14. A ten-global-step compositional proof of sequential retirement,
    terminal-state stability, illegal-instruction containment, and overflow
    containment.
15. Direct Z3 proofs of opcode uniqueness, encoding injectivity, reserved-bit
    non-aliasing, and wide-add decomposition.

## Proof boundary

The execution unit, decoder, integrity lane, and control transition properties
are combinational and exhaustive over their inputs. The protected-register
storage proof has both a bounded base case and a successful induction step, so
its atomic update/hold property is unbounded.

The complete top-level core is not proved unbounded. Its ten-step proof is
assume-guarantee: `formal/c256_exec_contract.sv` keeps 256-bit results symbolic
while preserving the control behavior exhaustively established for the concrete
ALU, and `formal/c256_register_file_contract.sv` models arbitrary fault-free
operands. The latter assumption is supported by the real encoder/checker theorem
and the inductive protected-register storage theorem. Address-selection wiring
and full-module composition are additionally exercised through the Verilated
core, but this is not claimed as a formal equivalence proof.

An earlier attempt to flatten the complete ALU, 32-register array, integrity
network, and control logic into one ten-step SMT query timed out in Z3 at step
five. The compositional split is therefore part of the proof boundary, not an
implementation detail to conceal.

These checks concern digital functional behavior. They do not model gate
glitches, transitions, physical placement, power, EM emissions, analog faults,
or entropy quality.
