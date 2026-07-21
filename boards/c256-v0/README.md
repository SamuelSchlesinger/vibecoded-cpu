# C256 Board v0

This directory freezes the first C256-owned electrical architecture and FPGA
pin assignment. It is deliberately a board-definition checkpoint, not a
fabrication release. No schematic, PCB layout, ERC/DRC report, power-integrity
analysis, or measured leakage result exists yet.

## Architecture

- `U1`: the tool target is Lattice ECP5 `LFE5U-85F-6BG381C` in `CABGA381`.
  Procurement may require a compatible temperature-grade choice at the
  schematic gate; any change must be reflected in the manifest.
- FPGA rails: 1.1 V core, 2.5 V auxiliary, and 3.3 V VCCIO for the four used
  I/O banks. Every supply, reference, decoupling, sequencing, and unused-bank
  requirement must be checked against the current Lattice data sheet and
  hardware checklist before schematic release.
- Clock: one onboard 25 MHz single-ended oscillator on the dedicated
  `PCLKT0_1` input at A10.
- Reset: an active-low power supervisor on A7, with a manual reset input as a
  possible schematic option. The constraint uses the FPGA pull-up only as an
  inactive default; it is not a substitute for deterministic power-on reset.
- Configuration and recovery: dedicated sysCONFIG SPI flash plus an accessible
  JTAG header. Flash, regulator, oscillator, and supervisor part numbers are
  intentionally not frozen here.
- I/O voltage: the v0 logical interface is 3.3 V LVCMOS. External equipment
  must share ground and must not drive signals while the board is unpowered.

## Physical-domain plan

The checked manifest assigns the public/control interface to bank 0, share 0
to bank 2, share 1 to bank 6, and entropy to bank 7. This creates four explicit
FPGA I/O regions and places the two share connectors on opposite device edges.
It is a floorplanning requirement for the future PCB, not evidence that routing
or coupling is already controlled.

Each external connector alternates a signal with a ground return. The
connectors export no power. `J_HOST_REQ` and `J_HOST_RESP` are public;
`J_SHARE0`, `J_SHARE1`, and `J_ENTROPY` are physically distinct sensitive
inputs; `J_PROVISION_CTL` carries the shared atomic provisioning handshake.
Clock and reset are onboard.

The entropy connector is only a laboratory entropy-input interface. C256 v0
does not contain an approved random-number generator, a secure key store, or a
protected key-loading enclosure.

## Authoritative artifacts

- `board.toml` is the reviewable logical pin and connector manifest.
- `selected-package-pins.csv` records the package-coordinate and bank facts
  used for the selected balls. It is a small snapshot derived from the
  Project Trellis ECP5 database, whose database files are CC0-1.0.
- `constraints/c256_v0.lpf` is generated deterministically from the manifest.
- `formal/check_c256_board.py` checks the exact 50-bit RTL boundary, frozen
  package facts, domain-to-bank separation, connector returns, clock input,
  I/O policy, and generated LPF.

## Gates before fabrication

1. Choose supported, available power/configuration/clock/reset components and
   produce a reviewed schematic from the current Lattice documentation.
2. Pass schematic ERC and an independent power, configuration, and recovery
   review.
3. Lay out the PCB with domain zoning, continuous return paths, decoupling,
   controlled clock routing, and explicit sensitive-net spacing; then pass DRC.
4. Review signal and power integrity, assembly outputs, and the complete BOM.
5. Prove programming recovery on untrusted prototypes before loading secrets.
6. Complete functional bring-up and then measure power/EM leakage and fault
   behavior. Passing the logical checks in this repository is not a physical
   side-channel result.
