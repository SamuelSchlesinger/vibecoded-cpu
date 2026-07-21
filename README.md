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
- a narrow FPGA shell with separate eight-bit share lanes, atomic framed
  provisioning, byte-streamed entropy, and explicit staging-buffer erasure;
- an exact 50-bit board transport with byte-framed public commands and
  responses, distinct paired-share and entropy lanes, sticky public status,
  fail-closed malformed-input wipe, and parser-state zeroization;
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
  hierarchies, and trace share-zero, share-one, and entropy as distinct
  sensitive domains;
- a conservative ECP5-85 logic-planning gate with explicit LUT, register, and
  package-I/O budgets for the raw core, narrow shell, and exact 50-bit board
  top;
- randomized differential tests through Verilator; and
- compositional formal RTL properties discharged by Yosys SMTBMC and Z3.

The ordinary machine, raw masked core, masked FPGA shell, and masked board
transport are separate RTL tops. The masked design is not connected to program
or data memory. Neither the raw two-share port nor the shell/board byte lanes
constitute a secure key-sideload design. This is not yet a
side-channel-resistant implementation. See
[`SECURITY.md`](SECURITY.md) for the precise boundary.

## Prerequisites

- Rust and Cargo
- Python 3 with the `z3` module
- Verilator
- Yosys, including `yosys-smtbmc` and `synth_ecp5`
- Z3
- Surfer (optional, for waveforms)
- Project Trellis 1.4, `nextpnr-ecp5` 0.10, and `ecppack` 1.4 for the separate
  physical implementation flow

## Validate

```sh
make test
```

Individual gates are available as `make rust-test`, `make rtl-test`,
`make formal`, `make z3`, `make equivalence`, `make netlist`, `make ice40`,
`make ecp5`, `make ecp5-shell`, `make ecp5-board`,
`make c256-board-constraints`, and `make c256-board-pack`. The much slower
physical continuation is explicit: `make c256-board-route`,
`make c256-board-timing`, and `make c256-board-bitstream`.

## Try the simulator

```sh
cargo run --quiet --bin c256 -- run examples/smoke.c256
cargo run --quiet --bin c256 -- asm examples/smoke.c256
cargo run --quiet --bin c256 -- asm examples/smoke.c256 > /tmp/c256-smoke.hex
cargo run --quiet --bin c256 -- disasm /tmp/c256-smoke.hex
```

The [architecture](docs/architecture.md), [FPGA-shell protocol](docs/fpga-shell.md),
[board transport](docs/board-transport.md), [threat model](docs/threat-model.md),
[instruction set](docs/isa.md), [masking model](docs/masking.md), and
[verification boundary](docs/verification.md) are documented under `docs/`.
The [technology-mapping boundary](docs/technology.md) separates mapped-netlist
evidence from the physical implementation work that remains. The
[physical implementation roadmap](docs/physical-roadmap.md) defines the custom
board checkpoint and ordered post-synthesis gates. Its frozen electrical and
pin architecture is under [`boards/c256-v0`](boards/c256-v0/README.md).

## License and provenance

Original C256 material is licensed under the [Apache License 2.0](LICENSE).
Design lineage and primary literature are recorded in
[`REFERENCES.md`](REFERENCES.md); identified third-party data and historical
derived material are covered by [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).
