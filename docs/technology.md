# Technology mapping boundary

C256 has two reproducible post-synthesis structural audits. They answer
different questions and neither is a physical side-channel result.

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

## Fail-closed checks

Both mapping profiles require:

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
but neither of those physical implementation stacks installed.
