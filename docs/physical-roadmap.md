# Physical implementation roadmap

## Reference target

The reference development target is the open-hardware
[ULX3S-85F](https://github.com/emard/ulx3s), using its
`LFE5U-85F-6BG381C`, 25 MHz onboard clock, and open Project Trellis/nextpnr
flow. This is a reproducible engineering baseline, not a requirement to buy a
particular board and not a production target.

The 85F density is required by the current pre-route board-top inventory of
44,310 LUT4s; smaller 25F and 45F variants are not credible targets. The result
still has no packing, routing, timing, or region-constrained fit evidence on the
85F.

The board exposes 56 GPIO pins. The current 142-bit masked FPGA shell is legal
against the package-level planning bound but cannot be connected directly to
those headers. The alternative open-hardware OrangeCrab exposes only 20 header
I/O and would require an even narrower or fully serial transport. The current
board top uses 48 exposed GPIO plus the onboard clock and reset, leaving eight
of the ULX3S header pins unassigned. ULX3S is the better first reference because
it preserves distinct parallel share and entropy lanes.

## Implemented RTL boundary

`c256_masked_board_transport` wraps `c256_masked_fpga_shell` with a
byte-oriented public command/response transport while leaving sensitive lanes
distinct:

| Signal group | Port bits | Intended contents |
|---|---:|---|
| board clock and reset | 2 | onboard 25 MHz clock and physical reset |
| public request lane | 10 | eight data bits plus valid/ready |
| public response lane | 10 | eight data bits plus valid/ready |
| paired provisioning lane | 18 | separate eight-bit share lanes plus shared valid/ready |
| entropy lane | 10 | eight random bits plus valid/ready |
| total | 50 | eight exposed GPIO remain before board-specific assignment |

Only public instructions, register addresses, lifecycle commands, and status
may traverse the public request/response lanes. Provisioning shares must remain
on their respective eight-bit lanes, and entropy must remain on its own lane.
The transport must not add secret readback or verification ports to the
production interface.

The command protocol provides framed 32-bit instruction submission,
provision-start address submission, provisioning abort, secure wipe, and
snapshotted public status/counter reads. It backpressures requests until the
inner operation is accepted, retains pulse-like retirement/wipe events until the
host reads them, and treats malformed commands or payloads as a fail-closed
transport fault followed by wipe. The exact byte protocol and lifecycle limits
are documented in [`board-transport.md`](board-transport.md).

The logical board gate now has:

- concrete protocol simulation through the exact 50-bit production interface;
- temporal proofs of frame parsing, response stability, and zeroization;
- synthesis equivalence for parser control, state, and final composition;
- fail-closed command, state, entropy, and sensitive-to-public mutation tests;
  and
- an ECP5 netlist audit tracing three sensitive domains and finding no forbidden
  mixing or public response leak.

The mapped board artifact has 44,310 `LUT4`, 21,441 `TRELLIS_FF`, and 130
`CCU2C` cells. Its interface is exactly 50 bits. These are synthesis and
planning results, not a routed-device result.

## Ordered physical gates

1. **Board transport — complete at RTL/pre-route:** the 50-bit boundary,
   simulation, formal parser/state proof, synthesis equivalence, ECP5 structural
   audit, and planning mutations pass.
2. **Physical tools, pins, and packing — complete:** Project Trellis 1.4,
   `nextpnr-ecp5` 0.10, and `ecppack` 1.4 are installed. The exact ULX3S
   v2.x/v3.0.x LPF assigns clock/reset and 48 exposed GPIO, enforces inactive
   pulls, groups public/entropy/share lanes, leaves header pairs 24 through 27
   unused, and passes five fail-closed constraint mutations. Nextpnr accepts all
   50 package bindings, promotes the clock globally, and packs the complete
   design into 44,620 `TRELLIS_COMB` and 21,441 `TRELLIS_FF` cells.
3. **Unconstrained fit — next:** target `LFE5U-85F-6BG381C` and place and route
   the complete board top at 25 MHz.
4. **Timing baseline:** require timing closure and archive utilization,
   critical-path, clock, placement, and routing reports with exact tool
   versions.
5. **Physical share policy:** assign share banks to non-overlapping regions,
   keep their external byte lanes in distinct pin groups, constrain the
   nonlinear gadget boundary, and review clock/reset/entropy distribution.
6. **Post-route audit:** classify the placed/routed cells and nets, re-run
   domain-flow checks, detect region/routing violations, and compare the final
   logical function with the proved netlist boundary.
7. **Bitstream and bring-up:** generate and program a bitstream, run known-answer
   and fault/wipe tests on hardware, and preserve the exact build artifacts.
8. **Leakage campaign:** define the leakage model and measurement setup before
   running fixed-versus-random power/EM tests, transition/glitch experiments,
   entropy-quality checks, and fault injection.

Passing an earlier gate does not imply a later one. In particular, successful
place-and-route is neither a share-separation proof nor a side-channel result,
and a statistical test that finds no leakage is not proof that leakage is
absent.
