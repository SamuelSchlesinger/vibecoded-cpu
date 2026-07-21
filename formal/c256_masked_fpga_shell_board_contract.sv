// Nondeterministic public boundary for proving the board transport independently
// of the already checked masked FPGA shell and core.
module c256_masked_fpga_shell (
    input  logic        clk_i,
    input  logic        rst_ni,
    input  logic        secure_wipe_i,
    input  logic        instruction_valid_i,
    input  logic [31:0] instruction_i,
    output logic        instruction_ready_o,
    output logic        retire_o,
    input  logic        provision_start_valid_i,
    output logic        provision_start_ready_o,
    input  logic [4:0]  provision_addr_i,
    input  logic        provision_abort_i,
    input  logic        provision_byte_valid_i,
    output logic        provision_byte_ready_o,
    input  logic [7:0]  provision_share0_byte_i,
    input  logic [7:0]  provision_share1_byte_i,
    input  logic        random_byte_valid_i,
    output logic        random_byte_ready_o,
    input  logic [7:0]  random_byte_i,
    output logic        halted_o,
    output logic        fault_o,
    output logic        wipe_busy_o,
    output logic        wipe_done_o,
    output logic [31:0] pc_o,
    output logic [31:0] instruction_count_o
);
    (* anyseq *) logic instruction_ready_symbolic;
    (* anyseq *) logic provision_start_ready_symbolic;
    (* anyseq *) logic provision_byte_ready_symbolic;
    (* anyseq *) logic random_byte_ready_symbolic;
    (* anyseq *) logic retire_symbolic;
    (* anyseq *) logic halted_symbolic;
    (* anyseq *) logic fault_symbolic;
    (* anyseq *) logic wipe_busy_symbolic;
    (* anyseq *) logic wipe_done_symbolic;
    (* anyseq *) logic [31:0] pc_symbolic;
    (* anyseq *) logic [31:0] instruction_count_symbolic;

    assign instruction_ready_o =
        rst_ni && !secure_wipe_i && instruction_ready_symbolic;
    assign provision_start_ready_o =
        rst_ni && !secure_wipe_i && provision_start_ready_symbolic;
    assign provision_byte_ready_o =
        rst_ni && !secure_wipe_i && provision_byte_ready_symbolic;
    assign random_byte_ready_o =
        rst_ni && !secure_wipe_i && random_byte_ready_symbolic;
    assign retire_o = retire_symbolic;
    assign halted_o = halted_symbolic;
    assign fault_o = fault_symbolic;
    assign wipe_busy_o = wipe_busy_symbolic;
    assign wipe_done_o = wipe_done_symbolic;
    assign pc_o = pc_symbolic;
    assign instruction_count_o = instruction_count_symbolic;

    wire _unused = &{1'b0, clk_i, instruction_valid_i, instruction_i,
                     provision_start_valid_i, provision_addr_i,
                     provision_abort_i, provision_byte_valid_i,
                     provision_share0_byte_i, provision_share1_byte_i,
                     random_byte_valid_i, random_byte_i};
endmodule
