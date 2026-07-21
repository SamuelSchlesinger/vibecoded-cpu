# Design references and provenance

C256 is a project-specific architecture and implementation. It does not embed a
third-party CPU core and is not a 256-bit implementation of the RISC-V ISA.
The Rust model, instruction encoding, RTL composition, transports, lifecycle
policy, formal harnesses, mutation tests, and synthesis audits are implemented
in this repository.

The design intentionally builds on established constructions. Citing a design
reference does not broaden the proof or security claims documented in
[`SECURITY.md`](SECURITY.md).

## Masked Boolean multiplication

The two-share masked AND in `rtl/c256_masked_and_comb.sv` is an ISW-style
first-order Boolean multiplication. The C256 implementation chooses an explicit
stable-intermediate XOR ordering, registers the gadget boundary, couples each
accepted operation to a fresh 256-bit entropy handshake, and proves only the
scoped stable one-probe model described in `docs/masking.md`.

- Yuval Ishai, Amit Sahai, and David Wagner. "Private Circuits: Securing
  Hardware against Probing Attacks." CRYPTO 2003, pages 463-481.
  <https://doi.org/10.1007/978-3-540-45146-4_27>

This reference does not establish glitch resistance, power/EM security, or a
physical side-channel claim for the C256 implementation.

## Protected-state integrity code

Each 32-bit lane uses seven check bits from a systematic `[39,32,4]` linear
code. Its parity-check columns are distinct and have odd weight, following the
minimum odd-weight-column SEC-DED construction associated with Hsiao. C256 uses
the code for detection only, composes eight lanes per 256-bit word, and proves
that every corruption of one, two, or three stored bits has nonzero syndrome.

- M. Y. Hsiao. "A Class of Optimal Minimum Odd-weight-column SEC-DED Codes."
  IBM Journal of Research and Development 14(4), 1970, pages 395-401.
  <https://doi.org/10.1147/rd.144.0395>

## FPGA and custom board

C256 Board v0 uses a project-owned pin assignment for the ECP5
`LFE5U-85F-6BG381C`; it is not derived from an existing board schematic or
constraint file. Electrical requirements must be checked against the current
Lattice data sheet, hardware checklist, and sysCONFIG guide before schematic
release.

The selected package-coordinate and I/O-bank facts are a small snapshot of the
CC0-1.0 Project Trellis ECP5 database. See
[`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) for the exact source and
license boundary.

- Lattice ECP5 product documentation: <https://www.latticesemi.com/ecp5>
- Project Trellis ECP5 database: <https://github.com/YosysHQ/prjtrellis>

## Toolchain boundary

Rust, Verilator, Yosys, Z3, nextpnr, Project Trellis, and Surfer are external
development tools. They are dependencies rather than source incorporated into
C256. Generated outputs are excluded from the repository and do not change the
license of C256 source files.
