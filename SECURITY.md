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
- Exhaustive next-state properties for retirement, overflow containment,
  terminal faults, and terminal-state stability in the control module.
- Sequential retirement and terminal illegal-instruction behavior in
  deterministic randomized tests and a ten-step compositional bounded model
  check.
- Atomic storage of each 256-bit register and its 56 check bits, with a base
  proof and a successful temporal-induction proof.
- Detection of every one-, two-, or three-bit corruption within a protected
  312-bit register word. The code theorem is proved per 39-bit lane, and the
  eight-lane construction preserves that guarantee for up to three corruptions
  across the complete word.
- Full-core fault simulations covering all 312 single-bit corruptions plus 128
  deterministic samples each of double- and triple-bit corruption.

## Not yet established

- A complete processor, memory subsystem, key sideload path, or entropy path.
- Integrity protection for the program counter, instruction counter, flags,
  terminal-state bits, instruction input, or control interconnect.
- Detection of register corruption before the affected register is read. A
  corrupted register that is overwritten before use need not raise a fault.
- Detection of four or more register-word corruptions, correction of any
  corruption, or resistance to faults that cancel before an integrity check.
- Masked execution or a proof in a probing, transition, or glitch leakage model.
- Post-synthesis share separation or placement-and-routing constraints.
- Power, EM, timing, or fault-injection resistance on an FPGA or ASIC.
- Secure boot, lifecycle management, debug locking, or tamper response.
- Independent review or certification.
- An unbounded proof of the complete sequential core. Atomic protected-register
  storage is inductive and the control transition is exhaustive, but the
  top-level composition check remains bounded and uses explicit contracts for
  the already-proved datapath and fault-free register file.

Passing the current tests establishes functional properties only. It does not
establish the absence of physical side channels.

Security-sensitive reports should include the commit or source archive, exact
tool versions, failing command, and smallest available reproducer.
