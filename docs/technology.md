# Technology mapping boundary

C256 has three reproducible post-synthesis structural audits. They answer
different questions and none is a physical side-channel result.

## Generic mapping

`make netlist` runs the complete generic Yosys `synth` flow. It preserves the
two protected share-bank instances and the registered masked-AND instance as
named review boundaries, maps the surrounding integration to Yosys one-bit
generic cells, and runs the three-domain separation audit.

The current artifact contains 14,711 mapped integration cells. Recursively
expanding the retained module instances gives 125,063 mapped primitive
instances. The audit labels 16,534 integration bits with a share or entropy
domain and finds no forbidden mixed cell.

## iCE40 primitive mapping

`make ice40` runs Yosys `synth_ice40` over the same RTL and retained boundaries.
Every reachable leaf cell must be one of the explicitly reviewed primitives:

- `SB_LUT4`;
- `SB_CARRY`;
- `SB_DFFR`; or
- `SB_DFFER`.

The current artifact contains 10,522 mapped integration primitives: 10,391
LUTs, 59 carry cells, and 72 flip-flops. Recursively expanding the retained
module instances gives 62,556 primitive instances: 41,924 `SB_LUT4`, 65
`SB_CARRY`, 20,560 `SB_DFFER`, and 7 `SB_DFFR`. The audit labels 12,544
sensitive-domain bits and finds no forbidden mixed primitive. A candidate device
must accommodate at least those fully expanded resources before routing and
timing overhead are considered.

The primitive count is not a device-fit result. No iCE40 part, package, clock,
pinout, or utilization limit is selected, and no place-and-route or bitstream
step is run. The named hierarchy is still present in the JSON even though each
reachable module body is closed over iCE40 primitives.

## ECP5-85 logic planning

`make ecp5` runs `synth_ecp5 -noabc9 -nowidelut`. The explicit flags avoid the
installed Yosys build's crashing ABC9 path and prevent wide-LUT mux primitives
from obscuring the LUT4 resource count. Every reachable leaf must be one of
`LUT4`, `TRELLIS_FF`, or `CCU2C`.

The current artifact contains 11,441 mapped integration primitives and 63,075
instance-expanded primitives: 42,454 `LUT4`, 20,568 `TRELLIS_FF`, and 53
`CCU2C`. The audit labels 13,214 sensitive-domain bits and finds no forbidden
mixed primitive.

The [ECP5 family datasheet](https://www.latticesemi.com/-/media/LatticeSemi/Documents/DataSheets/ECP5/FPGA-DS-02012-3-4-ECP5-ECP5G-Family-Data-Sheet.ashx?document_id=50461)
lists 84k LUTs for the LFE5U-85 and describes a register paired with each LUT4
position. The planning gate limits both LUT4 and register use to 58,800, or 70%
of those rounded capacities. Current use passes both limits. This deliberate
headroom is useful for selecting a candidate, but it does not model packing,
routing congestion, clocks, timing, or share-region constraints.

The raw `c256_masked_core` has 883 port bits, while the datasheet lists at most
365 user I/O for the family. It remains an internal/laboratory interface, not a
legal device top.

## ECP5 narrow-shell planning

`make ecp5-shell` maps `c256_masked_fpga_shell`, which converts both 256-bit
share inputs and the 256-bit entropy input to three distinct eight-bit lanes.
The shell top has 142 port bits and therefore passes the 365-I/O pre-board
planning bound.

The current shell artifact contains 14,887 mapped integration primitives and
66,521 instance-expanded primitives: 45,048 `LUT4`, 21,360 `TRELLIS_FF`, and
113 `CCU2C`. The audit labels 15,361 sensitive-domain bits and finds no forbidden
mixed primitive. It uses the same conservative 58,800 LUT4 and register limits
as the raw-core gate and passes both. Seven structural mutations and three
planning mutations, including interface overflow, must fail.

This resolves the raw interface's logical package-I/O blocker, but it is not a
package or board fit. The 365-I/O number is checked before reserving pins for
power, configuration, clocks, board peripherals, or duplicated/isolated
routing. A real target may impose a much smaller usable-pin budget.

## ECP5 board-transport planning

`make ecp5-board` maps `c256_masked_board_transport`. It serializes only public
instructions, lifecycle commands, counters, and status, while retaining
distinct eight-bit lanes for both shares and entropy. The production top has
exactly 50 port bits: 48 external connector signals plus onboard clock/reset on
C256 Board v0.

The current board artifact contains 14,247 mapped integration primitives and
65,881 instance-expanded primitives: 44,310 `LUT4`, 21,441 `TRELLIS_FF`, and
130 `CCU2C`. The audit labels 14,504 sensitive-domain bits and finds no
forbidden mixed primitive. It passes the 58,800 LUT/register limits. Seven
structural mutations and three planning mutations, including any change to the
exact 50-bit boundary, must fail. The protocol and lifecycle boundary are
documented in [`board-transport.md`](board-transport.md).

The local physical tool boundary is now Project Trellis 1.4, `ecppack` 1.4,
and official `nextpnr-ecp5` 0.10 at commit
`84856bd6696e91e11a0974141a09458fb33f42b8`, built for all Trellis ECP5 device
databases. C256 Board v0 uses a project-owned signal-to-ball assignment; its
selected package-coordinate and I/O-bank facts are frozen from the CC0-1.0
Project Trellis database. `make c256-board-constraints` checks the exact 50-bit
RTL boundary, four distinct domain banks, connector ground returns, dedicated
25 MHz clock input, signal directions, inactive pulls, frozen package facts,
and generated LPF, then rejects nine deliberate mutations.
`make c256-board-pack` asks nextpnr to bind all 50 package I/O, promote the
25 MHz clock to one global `DCCA`, and pack the complete design. The current
packed result uses 44,620 `TRELLIS_COMB` and 21,441 `TRELLIS_FF` cells.
No completed placement, routing, timing, or bitstream result exists.

## Fail-closed checks

All three mapping profiles require:

- exactly two protected share banks and one registered masked-AND boundary;
- the exact reviewed reachable user-module graph;
- no unclassified leaf cell anywhere in that hierarchy;
- share-zero and share-one writeback to reach only their respective banks;
- no sensitive-tainted bank or gadget control port;
- exact share-zero, share-one, and entropy domains at the gadget data inputs;
- no cross-domain mapped cell outside the masked-AND boundary; and
- no sensitive-tainted public output.

Each profile/top also rejects seven deliberate mutations: a mixed cell, an
unclassified top-level cell, an unclassified cell hidden inside the retained
gadget, cross-bank writeback, removed hierarchy protection, and separate share
and entropy leaks to a public output.

The taint propagation is deliberately conservative: every input domain of a
mapped cell propagates to all of its outputs. It does not use functional
don't-care arguments to excuse a structurally mixed LUT.

## What remains physical work

The two protected banks and masked-AND gadget are intentional logical review
boundaries. Their behavior is covered by RTL proofs, synthesis equivalence, and
concrete tests; their placement is not constrained here. A physical claim still
requires full implementation of the selected FPGA target, non-overlapping share
regions, controlled routing and clock/reset distribution, post-route structural
re-audit, timing closure, and leakage measurements under a declared model.

For an FPGA implementation, the next tool boundary is part-specific
place-and-route and bitstream generation. For an ASIC implementation, it is a
real Liberty/LEF/PDK plus a place-and-route flow. The current machine now has
the ECP5 place-and-route/bitstream tools and a checked pin boundary, but no
routed artifact. The ordered board gates are documented in
[`physical-roadmap.md`](physical-roadmap.md).
