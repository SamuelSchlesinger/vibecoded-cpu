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

## Public observations

The public architectural observation surface is limited to job acceptance,
job completion, public error class, instruction count where enabled, and
explicitly released result buffers. Internal registers, arithmetic flags,
memory addresses derived from secrets, entropy consumption timing, and wipe
state are not public observations.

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

The standalone masked-AND primitive is checked only in a stable, one-wire
probing model with ideal independent input masks and fresh randomness. It is not
yet on an architectural execution path and does not satisfy the mature design's
glitch, transition, entropy-source, or physical-separation requirements.

## Claims discipline

A proof is always scoped to its explicit model. RTL functional equivalence does
not imply physical leakage resistance. A passing statistical leakage test means
only that the configured experiment did not detect leakage. Security claims
must name the netlist, implementation technology, leakage model, masking order,
fault model, test setup, and tool versions.
