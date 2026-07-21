# Security status

C256 is experimental cryptographic hardware. No current revision should be
treated as side-channel resistant or suitable for protecting production keys.

## Currently checked

- Canonical instruction encodings and operand validation in the Rust model.
- Arithmetic and logical unit behavior against independent randomized vectors.
- SystemVerilog instruction semantics with SMT-backed assertions.
- One-cycle, operand-independent latency for the current combinational
  execution-unit instructions.
- Canonical decoding for every 32-bit instruction word.
- Sequential retirement and terminal illegal-instruction behavior in
  deterministic randomized tests and a ten-step bounded model check.

## Not yet established

- A complete processor, memory subsystem, key sideload path, or entropy path.
- Masked execution or a proof in a probing, transition, or glitch leakage model.
- Post-synthesis share separation or placement-and-routing constraints.
- Power, EM, timing, or fault-injection resistance on an FPGA or ASIC.
- Secure boot, lifecycle management, debug locking, or tamper response.
- Independent review or certification.
- An unbounded proof of the sequential core. The current state proof is bounded.

Passing the current tests establishes functional properties only. It does not
establish the absence of physical side channels.

Security-sensitive reports should include the commit or source archive, exact
tool versions, failing command, and smallest available reproducer.
