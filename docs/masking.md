# Masked execution profile

## Current scope

C256 contains an experimental two-share execution core. It composes a restricted
instruction decoder, sharewise linear datapath, first-order Boolean-masked AND
gadget, and two protected 32 x 256-bit register banks. It is a separate RTL top
from the ordinary machine and has no program memory, data memory, secure key
path, entropy generator, or released-result interface.

The masked profile accepts the canonical encodings for `nop`, `wxor`, `wand`,
`wnot`, `wrol`, `wror`, and `halt`. Every other ordinary C256 instruction is
illegal in this profile. Linear operations transform the two shares separately.
`wnot` complements share zero only, preserving Boolean recombination. `wand` is
the only path that sends both input shares to a reviewed nonlinear gadget.

The two register banks are separate named hierarchy instances with
`keep_hierarchy` annotations. This creates useful anchors for later synthesis
and placement constraints; it does not prove physical separation. Writes target
the same logical address in both banks, integrity failure in either selected
share faults the instruction, and an explicit or fault-triggered wipe scrubs
both banks in the same fixed 32-cycle schedule.

The top-level `provision_*` interface writes an already-shared pair while the
core is idle. It exists for bring-up and verification. Because both shares cross
this public interface together, it must not be interpreted as a secure
key-sideload boundary.

`c256_masked_fpga_shell` provides a narrower integration top. It accepts the two
shares on distinct eight-bit lanes, captures one public register address, and
accepts 32 byte pairs in lockstep before one atomic core write. A separate
eight-bit lane assembles each 256-bit entropy word. The shell blocks instruction
acceptance during a provisioning frame and erases staging registers on
consumption, abort, reset, explicit wipe, halt, fault, or wipe-in-progress as
applicable. Separate lanes preserve logical taint domains and reduce package
I/O; they do not hide either share from the external host or prove physical
separation. See [`fpga-shell.md`](fpga-shell.md).

`c256_masked_board_transport` adds byte-framed public command/response lanes
without merging the paired-share or entropy lanes. Its production interface is
exactly 50 bits and exposes no secret readback. The public parser is fail-closed
on malformed commands and addresses, but it remains a laboratory interface:
the external host still supplies both shares and all randomness. See
[`board-transport.md`](board-transport.md).

## Boolean sharing and nonlinear gadget

An unmasked value `a` is represented as two shares with
`a = a_share0 XOR a_share1`. For two masked inputs and a fresh 256-bit random
word `r`, the combinational gadget computes:

```text
p00 = a0 AND b0
p01 = a0 AND b1
p10 = a1 AND b0
p11 = a1 AND b1
u0  = r XOR p01
u1  = u0 XOR p10
z0  = p00 XOR r
z1  = u1 XOR p11
```

Thus `z0 XOR z1 = (a0 XOR a1) AND (b0 XOR b1)`. The actual 256-bit RTL
identity is discharged by Yosys SMTBMC and Z3.

## Entropy and timing contract

Each accepted AND consumes exactly 256 fresh random bits. Request and randomness
use paired valid/ready signals: neither side is accepted alone. If fresh
randomness is unavailable, the instruction remains pending at the input, the
program counter and instruction count do not advance, and no output state
changes. `random_ready_o` is asserted whenever a canonical, integrity-good,
counter-safe `wand` is otherwise eligible to issue.

Linear instructions retire on their acceptance edge. An entropy-available
`wand` is accepted without retirement, then retires on the following rising edge
with the gadget's registered response. These schedules depend on public opcode
and entropy availability, not operand or recombined secret values. The current
external entropy handshake is observable and is not yet a complete job-level
constant-time contract.

`wipe_i` suppresses gadget acceptance and clears both output-share registers and
response validity on the next rising edge. The core includes the gadget in its
same-cycle explicit/fault wipe request. The project does not yet contain an
entropy source, health tests, or a deterministic random-bit generator.

## Proved probing model

`formal/prove_masked_and_probing.py` exhaustively enumerates one bit of the
source-level network. It assumes independent uniform masks for both inputs and a
fresh independent uniform random bit. For each of the four possible unmasked
input pairs, it compares the exact distribution of every one of these 13 stable
wires:

- the four input shares and random bit;
- `p00`, `p01`, `p10`, `p11`, `u0`, and `u1`; and
- both output shares.

Every single-wire distribution is identical for all secret inputs. The result
lifts bitwise to the 256-bit implementation only under the stated independence
and freshness assumptions.

## What this does not prove

This source-level stable-value argument does not model glitches, transitions,
coupling, multi-wire probes, randomness reuse, biased entropy, synthesis
rewrites, placement, routing, power, or EM leakage. In particular, a synthesis
tool may restructure the XOR tree and introduce different internal nodes. A
glitch-resistant gadget family, technology-specific constraints, and physical
leakage experiments are required before claiming side-channel resistance.

## RTL-to-synthesis equivalence

`make equivalence` proves `c256_masked_and_comb`, the registered
`c256_masked_and` wrapper, `c256_masked_core_step`, and
`c256_masked_core_state` unchanged by the complete generic Yosys `synth` flow.
It also proves the lane and wide integrity logic, register-bank selectors and
write logic, protected-register storage element, and wipe controller used
inside each share bank. The 32-entry bank and complete sequential masked core
are then proved compositionally across those independently proved boundaries.
The transition module includes decode, entropy admission, provisioning
arbitration, fault and wipe decisions, share-specific writeback, and every
architectural next-state value, while treating protected boundary responses as
inputs. Direct SAT checks every combinational input/state combination.
Asynchronous-reset normalization plus temporal induction covers the protected
register, public/pending core state, and the registered gadget's acceptance,
wipe, response-valid, and held-result state. Companion negative tests alter
synthesized protected state, a bank output, result-share data, response
validity, public state, a complete-core output, byte/parser-buffer state,
shell/transport control and state, and complete shell/board outputs and require
`equiv_status` to reject all thirteen.

The same gate separately proves `c256_byte_assembler`,
`c256_masked_fpga_shell_control`, and `c256_masked_fpga_shell_state`, then proves
the complete shell composition while retaining the already proved core and
shell components. This checks functional preservation of the narrow protocol
through synthesis, not its physical leakage behavior.

The gate also proves `c256_board_transport_control` and
`c256_board_transport_state`, then proves the complete board composition while
retaining the already proved shell and transport components. This adds
functional preservation of command parsing, responses, status snapshots, and
the final 50-bit wiring boundary.

This is functional equivalence, not leakage equivalence. Synthesis may still
replace a secure-looking source expression with a functionally identical but
physically leaky gate network. The check covers each retained 32-entry bank and
the complete sequential masked core by proved-module composition.

## Generic-gate, iCE40, and ECP5 netlist audits

`make netlist` runs Yosys `synth -flatten`, and `make ice40` runs
`synth_ice40`; `make ecp5` uses the constrained ECP5 logic-planning flow.
All preserve the two protected share-bank instances and the complete registered
masked-AND instance with `keep_hierarchy`. They map the integration to generic
one-bit cells, reviewed iCE40 LUT/carry/flip-flop primitives, or reviewed ECP5
LUT4/carry/flip-flop primitives. Every profile requires the complete reachable
module hierarchy to terminate in classified cells.

`formal/check_netlist_separation.py` then performs a conservative three-domain
taint propagation:

- provisioning inputs and each bank's data outputs seed their corresponding
  share domain;
- the external randomness input seeds a separate entropy domain;
- each bank write-data input must carry exactly its own domain, while its
  address, enable, clock, reset, and wipe controls must be untainted;
- all four gadget share inputs must reach the correctly labeled port, all gadget
  controls must be untainted, the randomness input must carry exactly the
  entropy domain, and the registered gadget outputs are treated as freshly
  reviewed share-zero/share-one values;
- no other mapped primitive may combine sensitive domains; and
- no top-level public output may depend on a share or entropy.

The current generic artifact checks 14,711 mapped integration cells, 125,063
instance-expanded cells, and 16,534 sensitive-domain bits. The iCE40 artifact
checks 10,522 mapped integration primitives, 62,556 instance-expanded
primitives, and 12,544 sensitive-domain bits. The ECP5 artifact checks 11,441
mapped integration primitives, 63,075 instance-expanded primitives, and 13,214
sensitive-domain bits. All find zero forbidden mixed cells. Their companion
mutation tests reject a mixed cell, unclassified cells at the top and within the
retained gadget, a cross-bank write, a removed hierarchy attribute, and separate
share/entropy leaks to a public output.

`make ecp5-shell` applies the same audit to the package-feasible integration
top. Its current artifact checks 14,887 mapped integration cells, 66,521
instance-expanded primitives, and 15,361 sensitive-domain bits, with zero
forbidden mixed cells. The shell inventory is 45,048 `LUT4`, 21,360
`TRELLIS_FF`, and 113 `CCU2C`; its interface contains 142 port bits.

`make ecp5-board` applies the audit to the exact 50-bit board top. It checks
14,247 mapped integration cells, 65,881 instance-expanded primitives, and
14,504 sensitive-domain bits, with zero forbidden mixing. Its inventory is
44,310 `LUT4`, 21,441 `TRELLIS_FF`, and 130 `CCU2C`. Each mapped profile/top
rejects seven structural mutations.

These are structural results for the Yosys netlists, not evidence of physical
separation. The retained banks and gadget are intentional trust boundaries:
their internal behavior is covered by the corresponding RTL, formal-component,
and concrete tests, while the taint audit covers integration around them. The
separate equivalence gate covers the extracted combinational transition and the
complete public/pending state register and registered AND module, plus every
security-critical primitive within the retained register banks, and
compositionally proves each complete 32-instance bank and the complete
sequential masked core. The transition and public state are flattened and
inspected by the netlist audit; they are retained only inside the separate
equivalence flow. Neither check establishes glitch resistance, physical
technology-cell behavior, floorplanning, routing distance, coupling, power, or
EM leakage.

No FPGA result is a routed-device or bitstream claim. C256 Board v0 freezes a
project-owned `LFE5U-85F-6BG381C` pin assignment, 25 MHz clock, four-bank I/O
partition, and 50-bit logical boundary. Nextpnr accepts and packs all 50 I/O,
but no completed placement, routing, timing-closure, post-route separation, or
bitstream result exists. The raw ECP5 core's 883-bit laboratory interface
remains ineligible as a device top. See
[`technology.md`](technology.md) for the exact mapping boundary.

## Verification boundary

The concrete masked execution and decode modules have exhaustive combinational
SMT assertions for recombination and control metadata. The concrete AND gadget
has exhaustive 256-bit recombination assertions, an eight-step sequential
handshake proof, 4,096 Verilator vectors, and the stable one-probe distribution
check above. Concrete dual-bank simulation injects every single-bit corruption
across both 312-bit protected share words: 624 cases in total. It also checks the
coordinated 32-cycle wipe.

The dual-bank wipe control has a separate compositional source-level proof. Two
independent concrete wipe controllers are compared with a reference transition
model, including busy, done, write-enable, and current write address; temporal
induction proves they remain synchronized. A second induction selects an
arbitrary one of the 32 protected slots and proves its 256 data bits and 56 check
bits are zero by wipe completion despite arbitrary prior writes. Exhaustive
write-arbitration assertions establish wipe priority and one-hot slot selection.
This is a digital overwrite theorem, not a physical remanence claim.

The 12-global-step masked-core proof is compositional. Its register-file contract
supplies arbitrary fault-free operands and does not model write/read coherence.
Its AND contract preserves acceptance, registered response, holding, and wipe
timing while leaving result shares symbolic; the concrete data equation is proved
separately. The top proof therefore establishes bounded control sequencing,
entropy gating, illegal/counter faults, and counter updates—not an end-to-end
theorem that every architectural register always recombines to an unmasked reference
machine. Concrete linear and AND writeback are covered by the Verilated core
test.
