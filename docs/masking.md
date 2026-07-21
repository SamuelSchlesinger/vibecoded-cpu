# Masking model and first gadget

## Current scope

C256 now contains a standalone first-order Boolean-masked AND primitive. It is
a verified building block, not yet an instruction, masked register bank, masked
memory, key path, or end-to-end masked execution mode.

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

Each accepted request consumes exactly 256 fresh random bits. Request and
randomness use paired valid/ready signals: neither side is accepted alone. If
fresh randomness is unavailable, no response is produced and no secret output
state changes. An accepted request produces a registered response exactly one
clock later, independent of shares or unmasked values, and the pipeline can
accept one operation per clock. `wipe_i` suppresses acceptance and clears both
output-share registers and response validity on the next rising edge.

The eventual instruction controller must issue masked operations according to
public control only. Otherwise entropy-consumption timing itself could become an
observation channel. The project does not yet contain an entropy source or
health-tested deterministic generator.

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
glitch-resistant gadget family, registered share-domain boundaries,
post-synthesis structural checks, and physical leakage experiments are required
before claiming side-channel resistance.
