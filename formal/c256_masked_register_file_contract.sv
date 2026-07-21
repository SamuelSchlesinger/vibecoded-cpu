// Fault-free contract for the masked-core sequential proof. Each concrete
// share bank is composed from the separately proved protected-register block.
module c256_masked_register_file (
    input  logic         clk_i,
    input  logic         rst_ni,
    input  logic [4:0]   lhs_addr_i,
    input  logic [4:0]   rhs_addr_i,
    output logic [255:0] lhs_share0_o,
    output logic [255:0] lhs_share1_o,
    output logic [255:0] rhs_share0_o,
    output logic [255:0] rhs_share1_o,
    output logic         lhs_integrity_error_o,
    output logic         rhs_integrity_error_o,
    input  logic         write_i,
    input  logic [4:0]   write_addr_i,
    input  logic [255:0] write_share0_i,
    input  logic [255:0] write_share1_i,
    input  logic         wipe_start_i,
    output logic         wipe_busy_o,
    output logic         wipe_done_o
);
    (* anyseq *) logic [255:0] symbolic_lhs_share0;
    (* anyseq *) logic [255:0] symbolic_lhs_share1;
    (* anyseq *) logic [255:0] symbolic_rhs_share0;
    (* anyseq *) logic [255:0] symbolic_rhs_share1;

    wire _unused = &{1'b0, clk_i, rst_ni, lhs_addr_i, rhs_addr_i,
                     write_i, write_addr_i, write_share0_i, write_share1_i,
                     wipe_start_i};
    assign lhs_share0_o = symbolic_lhs_share0;
    assign lhs_share1_o = symbolic_lhs_share1;
    assign rhs_share0_o = symbolic_rhs_share0;
    assign rhs_share1_o = symbolic_rhs_share1;
    assign lhs_integrity_error_o = 1'b0;
    assign rhs_integrity_error_o = 1'b0;
    assign wipe_busy_o = 1'b0;
    assign wipe_done_o = 1'b0;
endmodule
