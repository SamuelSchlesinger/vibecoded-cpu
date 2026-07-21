# Verification strategy and current evidence

## Independent representations

C256 uses several intentionally different representations of the design:

- `src/lib.rs` is the Rust architectural model.
- `rtl/c256_exec.sv` is the synthesizable execution unit.
- `rtl/c256_decode.sv` is the canonical instruction decoder.
- `rtl/c256_core.sv` is the sequential register machine.
- `tests/differential.py` uses Python integers as an independent ALU oracle.
- `tests/core_differential.py` independently models instruction sequencing and
  terminal faults.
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
8. Exhaustive SMT proofs of all execution-unit opcode outputs.
9. Exhaustive SMT proof of the canonical decoder.
10. A satisfiable ten-global-step bounded proof of sequential retirement,
    terminal-state stability, and illegal-instruction containment.
11. Direct Z3 proofs of opcode uniqueness, encoding injectivity, reserved-bit
    non-aliasing, and wide-add decomposition.

## Proof boundary

The execution-unit and decoder properties are combinational and exhaustive over
their inputs. The sequential proof is bounded to ten global formal steps. An
experimental k-induction run did not converge within a 30-second Z3 limit, so no
unbounded sequential proof is claimed.

The formal register observation address is an arbitrary constant. Stability
properties therefore hold for every register, but one arbitrary register per
solver trace rather than a simultaneous concatenation of the entire register
file.

These checks concern digital functional behavior. They do not model gate
glitches, transitions, physical placement, power, EM emissions, analog faults,
or entropy quality.
