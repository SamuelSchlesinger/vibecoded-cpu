# C256

C256 is a security-oriented 256-bit register-machine coprocessor for
cryptographic workloads. It is intentionally small, deterministic, and designed
to support explicit verification and side-channel hardening.

The project currently includes:

- a canonical 32-bit instruction encoding;
- an executable Rust architectural model and assembler;
- independent SystemVerilog execution, decode, and sequential-core RTL;
- a protected 32 x 256-bit register file with fail-closed integrity checking;
- protected 256-word program and 256 x 256-bit data memories;
- fixed-latency program fetches and `wld`/`wst` data-memory operations;
- a coordinated 256-cycle register, flag, and data-memory wipe invoked
  explicitly or on terminal fault;
- an experimental masked core with two protected share banks, a restricted
  linear/AND instruction profile, explicit fresh-random backpressure, and
  coordinated fault wiping;
- a first-order Boolean-masked AND building block with a scoped stable-probe
  proof;
- unbounded compositional proofs of dual-bank wipe synchronization, exhaustive
  wipe-priority decoding, and zeroization of all 32 protected slots;
- exhaustive RTL-to-generic-synthesis equivalence for integrity and protected
  state primitives, compositional equivalence for the complete protected
  register bank and complete sequential masked core, and equivalence for both
  masked-AND layers;
- fail-closed generic-gate, iCE40, and ECP5 netlist audits that preserve the two
  share banks and sole reviewed nonlinear boundary, require complete mapped
  hierarchies, and reject unintended share mixing;
- a conservative ECP5-85 logic-planning gate with explicit LUT and register
  budgets and an equally explicit warning that the raw laboratory interface
  requires a narrower FPGA shell;
- randomized differential tests through Verilator; and
- compositional formal RTL properties discharged by Yosys SMTBMC and Z3.

The ordinary machine and masked core are separate RTL tops. The masked core is
not connected to program or data memory, and its direct share-provisioning port
is a laboratory interface rather than a secure key-sideload design. This is not
yet a side-channel-resistant implementation. See [`SECURITY.md`](SECURITY.md)
for the precise boundary.

## Prerequisites

- Rust and Cargo
- Python 3 with the `z3` module
- Verilator
- Yosys, including `yosys-smtbmc` and `synth_ecp5`
- Z3
- Surfer (optional, for waveforms)

## Validate

```sh
make test
```

Individual gates are available as `make rust-test`, `make rtl-test`,
`make formal`, `make z3`, `make equivalence`, `make netlist`, `make ice40`,
and `make ecp5`.

## Try the simulator

```sh
cargo run --quiet --bin c256 -- run examples/smoke.c256
cargo run --quiet --bin c256 -- asm examples/smoke.c256
cargo run --quiet --bin c256 -- asm examples/smoke.c256 > /tmp/c256-smoke.hex
cargo run --quiet --bin c256 -- disasm /tmp/c256-smoke.hex
```

The [architecture](docs/architecture.md), [threat model](docs/threat-model.md),
[instruction set](docs/isa.md), [masking model](docs/masking.md), and
[verification boundary](docs/verification.md) are documented under `docs/`.
The [technology-mapping boundary](docs/technology.md) separates mapped-netlist
evidence from the physical implementation work that remains.
