# Technology mapping boundary

C256 has three reproducible post-synthesis structural audits. They answer
different questions and none is a physical side-channel result.

## Generic mapping

`make netlist` runs the complete generic Yosys `synth` flow. It preserves the
two protected share-bank instances and the registered masked-AND instance as
named review boundaries, maps the surrounding integration to Yosys one-bit
generic cells, and runs the two-domain separation audit.

The current artifact contains 14,711 mapped integration cells. Recursively
expanding the retained module instances gives 125,063 mapped primitive
instances. The audit labels 16,278 integration bits with a share domain and
finds no forbidden mixed cell.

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
`SB_CARRY`, 20,560 `SB_DFFER`, and 7 `SB_DFFR`. The audit labels 12,288
integration bits and finds no forbidden mixed primitive. A candidate device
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
`CCU2C`. The audit labels 12,958 integration bits and finds no forbidden mixed
primitive.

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
113 `CCU2C`. The audit labels 14,391 integration bits with a share domain and
finds no forbidden mixed primitive. It uses the same conservative 58,800 LUT4
and register limits as the raw-core gate and passes both. Six structural
mutations and three planning mutations, including interface overflow, must
fail.

This resolves the raw interface's logical package-I/O blocker, but it is not a
package or board fit. The 365-I/O number is checked before reserving pins for
power, configuration, clocks, board peripherals, or duplicated/isolated
routing. A real target may impose a much smaller usable-pin budget.

The reference physical target is now ULX3S-85F. Its 56 exposed GPIO still cannot
carry the 142-bit shell, so the next RTL gate is a 50-bit board transport that
serializes only public instructions, commands, counters, and status while
retaining distinct eight-bit lanes for both shares and entropy. The interface
budget, protocol requirements, and ordered post-synthesis gates are specified in
[`physical-roadmap.md`](physical-roadmap.md).

The next ECP5 tool boundary is Project Trellis plus `nextpnr-ecp5`, as
documented by [nextpnr](https://github.com/YosysHQ/nextpnr). Neither
`nextpnr-ecp5` nor `ecppack` is installed in the current environment, and the
project has not selected a package, pinout, board, or clock constraint.

## Fail-closed checks

All three mapping profiles require:

- exactly two protected share banks and one registered masked-AND boundary;
- the exact reviewed reachable user-module graph;
- no unclassified leaf cell anywhere in that hierarchy;
- share-zero and share-one writeback to reach only their respective banks;
- no secret-tainted bank or gadget control port;
- no cross-share mapped cell outside the masked-AND boundary; and
- no secret-tainted public output.

Each profile also rejects six deliberate mutations: a mixed cell, an
unclassified top-level cell, an unclassified cell hidden inside the retained
gadget, cross-bank writeback, removed hierarchy protection, and a share wired to
a public fault output.

The taint propagation is deliberately conservative: every input domain of a
mapped cell propagates to all of its outputs. It does not use functional
don't-care arguments to excuse a structurally mixed LUT.

## What remains physical work

The two protected banks and masked-AND gadget are intentional logical review
boundaries. Their behavior is covered by RTL proofs, synthesis equivalence, and
concrete tests; their placement is not constrained here. A physical claim still
requires a selected FPGA or ASIC technology, full flattening or a hierarchy-
aware implementation flow, non-overlapping share regions, controlled routing
and clock/reset distribution, post-route structural re-audit, timing closure,
and leakage measurements under a declared model.

For an FPGA implementation, the next tool boundary is part-specific
place-and-route and bitstream generation. For an ASIC implementation, it is a
real Liberty/LEF/PDK plus a place-and-route flow. The current machine has Yosys
but neither physical implementation stack installed. The shell protocol and
its security boundary are documented in [`fpga-shell.md`](fpga-shell.md).
