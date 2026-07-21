# Masked board transport

`c256_masked_board_transport` is the production-interface candidate for the
ULX3S-85F bring-up target. It wraps `c256_masked_fpga_shell` with a byte-framed
public command/response parser while preserving separate paired-share and
entropy lanes. The synthesizable top has exactly 50 port bits and exposes no
verification or secret-readback interface.

This is still a laboratory provisioning boundary. The external host supplies
both shares and all entropy, so it is not a secure key-sideload or randomness
source.

## Physical lanes

| Lane | Signals | Port bits | Classification |
|---|---|---:|---|
| clock/reset | `clk_i`, `rst_ni` | 2 | lifecycle |
| public request | `request_valid_i`, `request_ready_o`, `request_byte_i` | 10 | public |
| public response | `response_valid_o`, `response_ready_i`, `response_byte_o` | 10 | public |
| paired provisioning | `provision_byte_valid_i`, `provision_byte_ready_o`, `provision_share0_byte_i`, `provision_share1_byte_i` | 18 | two share domains |
| entropy | `random_byte_valid_i`, `random_byte_ready_o`, `random_byte_i` | 10 | entropy domain |

A byte transfers only when its lane's valid and ready signals are both high.
The two provisioning share bytes transfer atomically under their shared
handshake. Entropy has an independent handshake and must not be routed through
either public lane.

## Public commands

Multibyte values are least-significant byte first. Commands that do not return
data have no acknowledgement byte; their effects are observed through status
or counters.

| Command | Request payload | Response | Effect |
|---:|---|---|---|
| `0x01` | four instruction bytes | none | hold and submit one canonical 32-bit instruction |
| `0x02` | one address byte | none | begin a paired 32-byte provisioning frame |
| `0x03` | none | none | abort and erase staged provisioning data |
| `0x04` | none | none | request secure wipe |
| `0x80` | none | one status byte | snapshot public status and sticky events |
| `0x81` | none | four bytes | snapshot the 32-bit byte-addressed PC |
| `0x82` | none | four bytes | snapshot the 32-bit instruction count |

Only address bytes with bits 7 through 5 clear are canonical. After `0x02` and
its address are accepted by the inner shell, the provisioning lane accepts 32
share-byte pairs. The shell commits both assembled 256-bit shares to the same
register address atomically. The entropy lane independently accepts 32 bytes
for each fresh 256-bit random word consumed by `wand`.

The parser holds a pending instruction or provision-start request until the
inner shell accepts it. A public response byte remains stable under
backpressure. Only one public frame or response is active at a time.

## Status byte

| Bit | Meaning |
|---:|---|
| 0 | an instruction retired since the previous status snapshot, or retires on this snapshot edge |
| 1 | inner core halted |
| 2 | inner core faulted |
| 3 | wipe in progress |
| 4 | wipe completed since the previous status snapshot, or completes on this snapshot edge |
| 5 | sticky transport fault |
| 6 | inner shell currently ready for an instruction |
| 7 | inner shell currently ready to start provisioning |

Reading status snapshots and clears bits 0 and 4. Events arriving after that
snapshot are retained for the next read. The transport-fault bit clears only on
physical reset.

## Fault and reset behavior

An unknown command, noncanonical provisioning address, or invalid internal
parser state sets the sticky transport fault, clears transaction state, and
pulses the inner secure-wipe request. Once the transport or core is terminal,
non-read commands are locked out; status, PC, and instruction-count reads remain
available for diagnosis. A terminal inner-core event cancels an incomplete
frame or request waiting on the shell, while an already completed public
response may drain.

`rst_ni` is the only out-of-band recovery input. It asynchronously clears the
transport state and the inner shell/core. This distinction matters: after the
parser has accepted `0x01` or `0x02`, it interprets subsequent public bytes as
payload, so an in-band `0x04` byte cannot preempt an incomplete frame. A board
lifecycle controller must use physical reset when the public producer is
untrusted or has abandoned a frame.

## Verification boundary

The concrete Verilator test drives only the 50-bit production interface and
checks fragmented frames, physical-reset erasure, paired provisioning, abort,
XOR and masked AND execution, separate entropy consumption, response
backpressure, status/counter snapshots, explicit wipe, malformed input,
terminal lockout, and staging zeroization.

A 12-step compositional SMT proof plus temporal induction checks parser-state
invariants, byte assembly, stable responses, exact handshakes, snapshots,
terminal cancellation, sticky events, malformed-input wipe, and fault
monotonicity against an adversarial inner-shell contract. A mutation that
suppresses the transport fault must fail. Generic-synthesis equivalence covers
the combinational control, sequential state, and complete board composition;
three corresponding mutations must fail.

`make ecp5-board` maps and audits the complete top. The current artifact has
14,247 mapped integration primitives and 65,881 hierarchy-expanded primitives:
44,310 `LUT4`, 21,441 `TRELLIS_FF`, and 130 `CCU2C`. The three-domain audit
labels 14,504 sensitive-domain bits, finds zero forbidden mixed primitive, and
rejects seven structural mutations. The exact 50-bit interface and conservative
58,800-cell LUT/register limits also have fail-closed planning tests.

These are digital pre-route results. They do not establish pin assignment,
placement, routing, timing, glitch resistance, entropy quality, power/EM
leakage resistance, fault resistance, or physical data remanence.
