module c256_masked_and_comb (
    input  logic [255:0] a_share0_i,
    input  logic [255:0] a_share1_i,
    input  logic [255:0] b_share0_i,
    input  logic [255:0] b_share1_i,
    input  logic [255:0] random_i,
    output logic [255:0] result_share0_o,
    output logic [255:0] result_share1_o
);
    // First-order ISW-style Boolean multiplication. The XOR ordering keeps
    // every named stable intermediate independent of the unmasked operands
    // under independent uniform input masks and fresh random_i. This is not a
    // claim about glitches or a synthesized netlist.
    logic [255:0] p00;
    logic [255:0] p01;
    logic [255:0] p10;
    logic [255:0] p11;
    logic [255:0] u0;
    logic [255:0] u1;

    assign p00 = a_share0_i & b_share0_i;
    assign p01 = a_share0_i & b_share1_i;
    assign p10 = a_share1_i & b_share0_i;
    assign p11 = a_share1_i & b_share1_i;
    assign u0 = random_i ^ p01;
    assign u1 = u0 ^ p10;
    assign result_share0_o = p00 ^ random_i;
    assign result_share1_o = u1 ^ p11;
endmodule
