# Masked FPGA shell

## Purpose and boundary

`c256_masked_fpga_shell` adapts the raw masked core's 883-bit laboratory
interface to a 142-bit FPGA-facing interface. It keeps the two provisioning
shares on distinct eight-bit input lanes and assembles entropy through a third
eight-bit lane. Instructions retain their public 32-bit interface.

The shell is a logic-integration boundary, not a secure key-sideload design.
Both shares remain externally supplied and observable, and they are transferred
on the same clock. Separate RTL ports and separate taint domains make later pin,
floorplan, and routing constraints possible; they do not establish physical
separation or resistance to power, electromagnetic, transition, or glitch
leakage.

## Provisioning protocol

Provisioning is one address frame followed by one paired data frame:

1. The producer holds `provision_start_valid_i` and `provision_addr_i` until
   `provision_start_ready_o` is high on a rising edge. Ready is asserted only
   when no frame is active, no clear or terminal condition is present, and the
   masked core reports that direct provisioning is currently safe.
2. The shell captures the five-bit address. While the frame is active,
   instruction acceptance is blocked and the address remains stable.
3. The producer presents 32 byte pairs on `provision_share0_byte_i` and
   `provision_share1_byte_i`. One shared `provision_byte_valid_i` and
   `provision_byte_ready_o` handshake accepts the two bytes atomically. Bytes
   arrive least-significant first: byte zero becomes bits 7:0 and byte 31
   becomes bits 255:248.
4. After the final pair, both 256-bit staging words remain stable until the core
   accepts one atomic paired register write at the captured address. The shell
   then erases both words, clears the captured address, and returns to idle.

A start request has priority over a simultaneously presented instruction. The
producer may hold a start request while the core completes a deferred masked
AND; the shell does not accept the frame until the core becomes idle.
`provision_abort_i`, explicit wipe, halt, fault, wipe-in-progress, and reset all
discard a partial or completed frame and zero its address, counts, valid bits,
and both data buffers. Abort affects only provisioning state.

## Entropy protocol

The entropy lane uses `random_byte_valid_i`, `random_byte_ready_o`, and
`random_byte_i`. It independently assembles 32 least-significant-first bytes
into one 256-bit random word. A completed word is held until the masked core
accepts it for an otherwise eligible `wand`; consumption zeroes the buffer.
Backpressure prevents a second word from overwriting a completed word.

Entropy may be staged while a provisioning frame is active, but no instruction
can consume it until provisioning completes or aborts. Reset, explicit wipe,
halt, fault, and wipe-in-progress zero the partial or completed entropy word.
When a core fault first becomes visible, ingress is blocked combinationally and
the staging registers are erased on the following rising edge.

## Control organization

The shell is intentionally split into small review boundaries:

- `c256_masked_fpga_shell_control` contains only arbitration, readiness, clear,
  and next-state policy;
- `c256_masked_fpga_shell_state` stores only the active flag and captured
  provisioning address;
- three `c256_byte_assembler` instances store the two share streams and entropy
  stream; and
- `c256_masked_fpga_shell` is wiring and masked-core composition.

This split allows the control, state, byte assembler, and complete wrapper to be
checked independently across generic synthesis.

## Current verification

The concrete Verilator test covers frame priority, byte order, atomic paired
write, abort, instruction exclusion, core-idle admission, entropy consumption,
masked XOR and AND execution, explicit wipe, automatic fault clearing, and the
32-cycle core scrub.

Yosys SMTBMC and Z3 prove the byte assembler's update, holding, consumption, and
zeroization properties by temporal induction. A separate compositional shell
proof checks paired counts and valid bits, address stability, atomic core
provisioning, instruction exclusion, and clearing under arbitrary core
handshake and status behavior. A retained-data mutation must fail.

Generic-synthesis equivalence checks the byte assembler, shell control, shell
state, and complete shell composition; four shell-specific mutations must fail.
The ECP5 shell artifact contains 14,887 mapped integration cells and 66,521
hierarchy-expanded primitive cells. Its audit labels 15,361 sensitive-domain
bits and finds zero forbidden mixed cells. The current inventory is 45,048 `LUT4`,
21,360 `TRELLIS_FF`, and 113 `CCU2C`, with 142 of the planning gate's 365
package-I/O limit used. Seven structural audit mutations must fail.

These results are pre-route. They do not establish a board pinout, floorplan,
placement, routing, timing result, or bitstream.
