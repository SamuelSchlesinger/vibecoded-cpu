// Nondeterministic public handshake/status boundary for proving the FPGA
// shell's buffering and arbitration independently of the already checked core.
module c256_masked_core (
    input  logic         clk_i,
    input  logic         rst_ni,
    input  logic         secure_wipe_i,
    input  logic         instruction_valid_i,
    input  logic [31:0]  instruction_i,
    output logic         instruction_ready_o,
    output logic         retire_o,
    input  logic         provision_valid_i,
    output logic         provision_ready_o,
    input  logic [4:0]   provision_addr_i,
    input  logic [255:0] provision_share0_i,
    input  logic [255:0] provision_share1_i,
    input  logic         random_valid_i,
    output logic         random_ready_o,
    input  logic [255:0] random_i,
    output logic         halted_o,
    output logic         fault_o,
    output logic         wipe_busy_o,
    output logic         wipe_done_o,
    output logic [31:0]  pc_o,
    output logic [31:0]  instruction_count_o
`ifdef FORMAL
    , output logic formal_pending_o
    , output logic formal_and_issue_eligible_o
`endif
);
    (* anyseq *) logic instruction_ready_symbolic;
    (* anyseq *) logic provision_ready_symbolic;
    (* anyseq *) logic random_ready_symbolic;
    (* anyseq *) logic retire_symbolic;
    (* anyseq *) logic halted_symbolic;
    (* anyseq *) logic fault_symbolic;
    (* anyseq *) logic wipe_busy_symbolic;
    (* anyseq *) logic wipe_done_symbolic;
    (* anyseq *) logic [31:0] pc_symbolic;
    (* anyseq *) logic [31:0] instruction_count_symbolic;

    assign instruction_ready_o =
        rst_ni && !secure_wipe_i && instruction_ready_symbolic;
    assign provision_ready_o =
        rst_ni && !secure_wipe_i && provision_ready_symbolic;
    assign random_ready_o =
        rst_ni && !secure_wipe_i && random_ready_symbolic;
    assign retire_o = retire_symbolic;
    assign halted_o = halted_symbolic;
    assign fault_o = fault_symbolic;
    assign wipe_busy_o = wipe_busy_symbolic;
    assign wipe_done_o = wipe_done_symbolic;
    assign pc_o = pc_symbolic;
    assign instruction_count_o = instruction_count_symbolic;

`ifdef FORMAL
    assign formal_pending_o = 1'b0;
    assign formal_and_issue_eligible_o = 1'b0;
`endif

    wire _unused = &{1'b0, clk_i, instruction_valid_i, instruction_i,
                     provision_valid_i, provision_addr_i,
                     provision_share0_i, provision_share1_i,
                     random_valid_i, random_i};
endmodule
