# Physical implementation roadmap

## Reference target

The reference development target is the open-hardware
[ULX3S-85F](https://github.com/emard/ulx3s), using its
`LFE5U-85F-6BG381C`, 25 MHz onboard clock, and open Project Trellis/nextpnr
flow. This is a reproducible engineering baseline, not a requirement to buy a
particular board and not a production target.

The 85F density is required by the current pre-route shell inventory of 45,048
LUT4s; smaller 25F and 45F variants are not credible targets. The result still
has no packing, routing, timing, or region-constrained fit evidence on the 85F.

The board exposes 56 GPIO pins. The current 142-bit masked FPGA shell is legal
against the package-level planning bound but cannot be connected directly to
those headers. The alternative open-hardware OrangeCrab exposes only 20 header
I/O and would require an even narrower or fully serial transport. ULX3S is the
better first reference because it leaves enough pins to preserve distinct
parallel share and entropy lanes.

## Next RTL boundary

The next module will wrap `c256_masked_fpga_shell` with a byte-oriented public
command/response transport while leaving secret-bearing lanes distinct:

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

The command protocol must provide framed 32-bit instruction submission,
provision-start address submission, provisioning abort, secure wipe, and
snapshotted public status/counter reads. It must backpressure requests until the
inner operation is accepted, retain pulse-like retirement/wipe events until the
host reads them, and treat malformed commands or payloads as a fail-closed
transport fault followed by wipe.

Before it becomes a board top, this boundary needs:

- concrete randomized protocol simulation;
- temporal proofs of frame parsing, response stability, and zeroization;
- synthesis equivalence for parser control, state, and final composition;
- fail-closed command, state, and secret-to-public mutation tests; and
- an ECP5 netlist audit proving that the three secret-bearing lanes retain their
  declared domains and no secret reaches the public response lane.

## Ordered physical gates

1. **Board transport:** implement and prove the 50-bit boundary above.
2. **Unconstrained fit:** install Project Trellis, `nextpnr-ecp5`, and
   `ecppack`; select `LFE5U-85F-6BG381C`; place and route at 25 MHz with a
   complete LPF pin assignment.
3. **Timing baseline:** require timing closure and archive utilization,
   critical-path, clock, placement, and routing reports with exact tool
   versions.
4. **Physical share policy:** assign share banks to non-overlapping regions,
   keep their external byte lanes in distinct pin groups, constrain the
   nonlinear gadget boundary, and review clock/reset/entropy distribution.
5. **Post-route audit:** classify the placed/routed cells and nets, re-run
   domain-flow checks, detect region/routing violations, and compare the final
   logical function with the proved netlist boundary.
6. **Bitstream and bring-up:** generate and program a bitstream, run known-answer
   and fault/wipe tests on hardware, and preserve the exact build artifacts.
7. **Leakage campaign:** define the leakage model and measurement setup before
   running fixed-versus-random power/EM tests, transition/glitch experiments,
   entropy-quality checks, and fault injection.

Passing an earlier gate does not imply a later one. In particular, successful
place-and-route is neither a share-separation proof nor a side-channel result,
and a statistical test that finds no leakage is not proof that leakage is
absent.
