// Fault-free assume-guarantee contract used only by the top-level sequential
// proof. The concrete register implementation is proved separately by
// c256_protected_register_formal plus the exhaustive integrity-code proof.
module c256_register_file (
    input  logic         clk_i,
    input  logic         rst_ni,
    input  logic [4:0]   lhs_addr_i,
    input  logic [4:0]   rhs_addr_i,
    output logic [255:0] lhs_data_o,
    output logic [255:0] rhs_data_o,
    output logic         lhs_integrity_error_o,
    output logic         rhs_integrity_error_o,
    input  logic         write_i,
    input  logic [4:0]   write_addr_i,
    input  logic [255:0] write_data_i,
    input  logic         wipe_start_i,
    output logic         wipe_busy_o,
    output logic         wipe_done_o
);
    (* anyseq *) logic [255:0] symbolic_lhs;
    (* anyseq *) logic [255:0] symbolic_rhs;

    wire _unused = &{1'b0, clk_i, rst_ni, lhs_addr_i, rhs_addr_i,
                     write_i, write_addr_i, write_data_i, wipe_start_i};

    assign lhs_data_o = symbolic_lhs;
    assign rhs_data_o = symbolic_rhs;
    assign lhs_integrity_error_o = 1'b0;
    assign rhs_integrity_error_o = 1'b0;
    assign wipe_busy_o = 1'b0;
    assign wipe_done_o = 1'b0;
endmodule
