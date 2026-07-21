# Threat model

## Assets

- Long-lived sideloaded keys.
- Ephemeral private scalars, nonces, masks, and intermediate values.
- Integrity of cryptographic programs and their outputs.
- Entropy-source and deterministic-generator state.

## Intended attacker capabilities

The mature design is intended to consider:

- observation of public buses, job timing, status, and released outputs;
- chosen public inputs and repeated invocations;
- power and electromagnetic measurements;
- clock, voltage, and electromagnetic fault injection;
- hostile host software that cannot bypass lifecycle or sideload controls; and
- a bounded number of physical probes as specified by an eventual masking
  order and leakage model.

Invasive probing, laser injection, aging, temperature manipulation, supply-chain
modification, and analog coupling must be evaluated separately. They are not
implicitly excluded merely because the RTL is verified.

## Intended public observations

The public architectural observation surface is limited to job acceptance,
job completion, public error class, instruction count where enabled, and
explicitly released result buffers. Internal registers, arithmetic flags,
memory addresses derived from secrets, entropy consumption timing, and internal
wipe progress are not intended public observations in a production wrapper.

The experimental RTL has a larger laboratory surface. In particular, the masked
core exposes both shares on `provision_*`, an external entropy valid/ready
handshake, verification-only register readback when enabled, and wipe status.
The FPGA shell narrows provisioning and entropy to distinct eight-bit lanes,
and the 50-bit board transport byte-frames the remaining public instruction,
lifecycle, status, and counter traffic. Both shares and all entropy are still
supplied at these boundaries. Those interfaces are useful for bring-up and
testing but do not satisfy the intended production observation boundary.

## Required invariants

1. Instruction and job latency do not depend on secret values.
2. Secret values never select public control flow or host-visible addresses.
3. Long-lived keys enter only through a dedicated sideload connection.
4. Fatal integrity or control faults suppress outputs and enter a terminal state.
5. All sensitive state is overwritten before a new security domain can use it.
6. Mask shares do not meet outside reviewed nonlinear gadgets.
7. Every masked gadget declares and receives sufficient fresh entropy.
8. Debug and test paths cannot observe secret state in a production lifecycle.

## Current enforcement boundary

The current `wld` and `wst` instructions address local data memory only through
their public eight-bit immediate. No secret register feeds the address or fetch
control path. Program and data reads have registered fixed latency, and memory
errors enter the same terminal fault/wipe lifecycle. Verification and
fault-injection ports exist only behind build-time test defines; a production
lifecycle and debug-lock implementation do not yet exist.

The experimental masked core keeps logical state in two named protected banks,
applies XOR/NOT/rotates sharewise, and routes AND through the reviewed masked
gadget. Entropy is consumed only for an otherwise eligible public `wand`, and
absence of entropy stalls acceptance without changing architectural state.
Either selected share's integrity failure is terminal and starts the synchronized
dual-bank wipe.

The synchronized schedule is checked compositionally with temporal induction:
both bank controllers must match a reference wipe state, write enable, and write
address on every cycle. A separate arbitrary-slot induction establishes digital
zeroization of all data/check slots at completion. These properties do not model
analog remanence.

The AND gadget is checked only in a stable, one-wire probing model with ideal
independent input masks and fresh randomness. Named RTL banks and
`keep_hierarchy` annotations are verified to survive generic-gate, iCE40, and
ECP5 Yosys synthesis. A conservative three-domain taint audit finds no
integration share/entropy mixing outside the retained gadget, and a recursive closure
check rejects unclassified cells anywhere in the reachable hierarchy. The
extracted combinational core transition and
public/pending state register, both combinational and registered masked-AND
modules, each complete protected share bank, and the complete sequential masked
core are proved functionally unchanged by generic synthesis through explicit
component and compositional checks. Functional equivalence and structural
constraint anchors are not physical-separation evidence. The current profile
therefore does not satisfy
the mature design's glitch, transition, entropy-source, secure-provisioning,
placed/routed, or physical requirements. Neither FPGA mapping produces a
placed/routed bitstream. The exact 50-bit ECP5 board transport has a checked,
custom `LFE5U-85F-6BG381C` assignment that separates public/control, share 0,
share 1, and entropy by I/O bank, and nextpnr packs the complete top. No
completed placement, routing, timing result, post-route separation audit,
bitstream, or physical side-channel measurement exists.

## Claims discipline

A proof is always scoped to its explicit model. RTL functional equivalence does
not imply physical leakage resistance. A passing statistical leakage test means
only that the configured experiment did not detect leakage. Security claims
must name the netlist, implementation technology, leakage model, masking order,
fault model, test setup, and tool versions.
