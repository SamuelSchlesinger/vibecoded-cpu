# Physical implementation roadmap

## Custom target

The physical development target is C256 Board v0, a project-owned architecture
around `LFE5U-85F-6BG381C`, a 25 MHz onboard clock, and the open Project
Trellis/nextpnr flow. The authoritative manifest, selected package facts,
electrical outline, and fabrication gates are in
[`boards/c256-v0`](../boards/c256-v0/README.md).

The 85F density is required by the current pre-route board-top inventory of
44,310 LUT4s; smaller 25F and 45F variants are not credible targets. The custom
assignment is accepted by nextpnr and the complete top packs at 44,620
`TRELLIS_COMB`, 21,441 `TRELLIS_FF`, 50 `TRELLIS_IO`, and one `DCCA`. This is
device/package-fit evidence only. There is no completed placement, route,
timing result, or bitstream.

The current checkpoint deliberately stops before schematic capture. Power,
configuration, reset, clock, connector, and domain-zoning requirements are
recorded, but component selection, ERC, PCB layout, DRC, assembly data, and
bring-up are future gates.

## Implemented RTL boundary

`c256_masked_board_transport` wraps `c256_masked_fpga_shell` with a
byte-oriented public command/response transport while leaving sensitive lanes
distinct:

| Signal group | Port bits | C256 Board v0 location |
|---|---:|---|
| board clock and reset | 2 | onboard, bank 0 |
| public request lane | 10 | `J_HOST_REQ`, bank 0 |
| public response lane | 10 | `J_HOST_RESP`, bank 0 |
| provisioning control | 2 | `J_PROVISION_CTL`, bank 0 |
| provisioning share 0 | 8 | `J_SHARE0`, bank 2 |
| provisioning share 1 | 8 | `J_SHARE1`, bank 6 |
| entropy lane | 10 | `J_ENTROPY`, bank 7 |
| total | 50 | four explicit I/O-bank domains |

Only public instructions, register addresses, lifecycle commands, and status
may traverse the public request/response lanes. Provisioning shares remain on
their respective eight-bit lanes, entropy remains on its own lane, and the
production interface contains no secret readback or verification ports. All
external connectors alternate signals with ground returns and export no power.

The command protocol provides framed 32-bit instruction submission,
provision-start address submission, provisioning abort, secure wipe, and
snapshotted public status/counter reads. It backpressures requests until the
inner operation is accepted, retains pulse-like retirement/wipe events until
the host reads them, and treats malformed commands or payloads as a fail-closed
transport fault followed by wipe. The exact protocol is documented in
[`board-transport.md`](board-transport.md).

The logical board gate has concrete simulation, temporal parser and
zeroization proofs, synthesis equivalence, fail-closed mutations, and an ECP5
netlist audit tracing three sensitive domains with no forbidden mixing or
public response leak. These are logical results, not physical-separation
evidence.

## Ordered physical gates

1. **Board transport — complete at RTL/pre-route:** exact 50-bit boundary,
   simulation, formal parser/state proofs, synthesis equivalence, structural
   domain audit, and planning mutations pass.
2. **Custom pin architecture and packing — complete:** the manifest freezes
   the device, package, connector returns, clock, I/O policy, and four-bank
   domain partition. Its checker rejects nine mutations. Nextpnr accepts every
   ball, promotes the clock globally, and packs the complete top.
3. **Schematic — next board-design gate:** select supported parts from current
   Lattice requirements, capture power/configuration/clock/reset/JTAG and all
   connectors, then pass ERC and independent review.
4. **PCB and manufacturing review:** preserve domain zoning and return paths,
   constrain sensitive routing, pass DRC and power/signal-integrity review, and
   inspect BOM and assembly outputs.
5. **Unconstrained FPGA route:** place and route the complete board top at
   25 MHz. Archive utilization, clock, critical-path, placement, routing, seed,
   and exact tool-version evidence.
6. **Physical share policy:** constrain non-overlapping share regions and the
   nonlinear gadget boundary; review clock, reset, entropy, and cross-domain
   routing.
7. **Post-route audit and timing closure:** classify placed/routed cells and
   nets, detect region/routing violations, compare logical function with the
   proved boundary, and close the declared clock.
8. **Bitstream and bring-up:** program only untrusted prototypes first, prove
   recovery, and run known-answer plus fault/wipe tests before loading secrets.
9. **Leakage campaign:** declare the leakage/fault model and measurement setup,
   then run fixed-versus-random power/EM tests, transition/glitch experiments,
   entropy-quality checks, and fault injection.

Passing an earlier gate does not imply a later one. Successful place-and-route
would be neither a share-separation proof nor a side-channel result, and a
statistical test that finds no leakage would not prove that leakage is absent.
