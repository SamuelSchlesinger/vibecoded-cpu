# C256

C256 is a security-oriented 256-bit register-machine coprocessor for
cryptographic workloads. It is intentionally small, deterministic, and designed
to support explicit verification and side-channel hardening.

The project is currently in its first vertical slice. The checked surface is:

- a canonical 32-bit instruction encoding;
- an executable Rust architectural model and assembler;
- independent SystemVerilog execution, decode, and sequential-core RTL;
- a protected 32 x 256-bit register file with fail-closed integrity checking;
- protected 256-word program and 256 x 256-bit data memories;
- fixed-latency program fetches and `wld`/`wst` data-memory operations;
- a coordinated 256-cycle register, flag, and data-memory wipe invoked
  explicitly or on terminal fault;
- a standalone first-order masked-AND building block with explicit fresh-random
  handshake and a scoped stable-probe proof;
- randomized differential tests through Verilator; and
- compositional formal RTL properties discharged by Yosys SMTBMC and Z3.

This is not yet a side-channel-resistant implementation. See
[`SECURITY.md`](SECURITY.md) for the precise boundary.

## Prerequisites

- Rust and Cargo
- Python 3 with the `z3` module
- Verilator
- Yosys, including `yosys-smtbmc`
- Z3
- Surfer (optional, for waveforms)

## Validate

```sh
make test
```

Individual gates are available as `make rust-test`, `make rtl-test`,
`make formal`, and `make z3`.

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
