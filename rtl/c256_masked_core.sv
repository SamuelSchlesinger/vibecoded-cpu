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
`ifdef C256_VERIFICATION
    , input  logic [4:0]   verify_register_addr_i
    , output logic [255:0] verify_share0_data_o
    , output logic [55:0]  verify_share0_check_o
    , output logic [255:0] verify_share1_data_o
    , output logic [55:0]  verify_share1_check_o
`endif
`ifdef C256_FAULT_INJECTION
    , input logic         verify_corrupt_valid_i
    , input logic         verify_corrupt_share_i
    , input logic [4:0]   verify_corrupt_register_i
    , input logic [8:0]   verify_corrupt_bit_i
`endif
`ifdef FORMAL
    , output logic         formal_pending_o
    , output logic         formal_and_issue_eligible_o
`endif
);
    logic [4:0] lhs_addr;
    logic [4:0] rhs_addr;
    logic [255:0] lhs_share0;
    logic [255:0] lhs_share1;
    logic [255:0] rhs_share0;
    logic [255:0] rhs_share1;
    logic lhs_integrity_error;
    logic rhs_integrity_error;
    logic register_write;
    logic [4:0] register_write_addr;
    logic [255:0] register_write_share0;
    logic [255:0] register_write_share1;
    logic and_request_valid;
    logic and_response_valid;
    logic [255:0] and_result_share0;
    logic [255:0] and_result_share1;
    logic wipe_start;
    logic pending_q;
    logic pending_d;
    logic [4:0] pending_rd_q;
    logic [4:0] pending_rd_d;
    logic wipe_request_seen_q;
    logic wipe_request_seen_d;
    logic retire_d;
    logic halted_d;
    logic fault_d;
    logic [31:0] pc_d;
    logic [31:0] instruction_count_d;
    /* verilator lint_off UNUSEDSIGNAL */
    logic and_request_ready;
    logic and_issue_eligible;
    /* verilator lint_on UNUSEDSIGNAL */

    c256_masked_register_file register_file (
        .clk_i(clk_i),
        .rst_ni(rst_ni),
        .lhs_addr_i(lhs_addr),
        .rhs_addr_i(rhs_addr),
        .lhs_share0_o(lhs_share0),
        .lhs_share1_o(lhs_share1),
        .rhs_share0_o(rhs_share0),
        .rhs_share1_o(rhs_share1),
        .lhs_integrity_error_o(lhs_integrity_error),
        .rhs_integrity_error_o(rhs_integrity_error),
        .write_i(register_write),
        .write_addr_i(register_write_addr),
        .write_share0_i(register_write_share0),
        .write_share1_i(register_write_share1),
        .wipe_start_i(wipe_start),
        .wipe_busy_o(wipe_busy_o),
        .wipe_done_o(wipe_done_o)
`ifdef C256_VERIFICATION
        , .verify_register_addr_i(verify_register_addr_i)
        , .verify_share0_data_o(verify_share0_data_o)
        , .verify_share0_check_o(verify_share0_check_o)
        , .verify_share1_data_o(verify_share1_data_o)
        , .verify_share1_check_o(verify_share1_check_o)
        , .verify_share0_wipe_busy_o()
        , .verify_share0_wipe_done_o()
        , .verify_share1_wipe_busy_o()
        , .verify_share1_wipe_done_o()
        , .verify_share0_wipe_write_o()
        , .verify_share0_wipe_write_addr_o()
        , .verify_share1_wipe_write_o()
        , .verify_share1_wipe_write_addr_o()
`endif
`ifdef C256_FAULT_INJECTION
        , .verify_corrupt_valid_i(verify_corrupt_valid_i)
        , .verify_corrupt_share_i(verify_corrupt_share_i)
        , .verify_corrupt_register_i(verify_corrupt_register_i)
        , .verify_corrupt_bit_i(verify_corrupt_bit_i)
`endif
    );

    // Preserve the complete registered gadget as the only reviewed
    // cross-share boundary in post-synthesis structural checks.
    (* keep_hierarchy = "yes" *) c256_masked_and masked_and (
        .clk_i(clk_i),
        .rst_ni(rst_ni),
        .wipe_i(wipe_start || wipe_busy_o),
        .request_valid_i(and_request_valid),
        .request_ready_o(and_request_ready),
        .a_share0_i(lhs_share0),
        .a_share1_i(lhs_share1),
        .b_share0_i(rhs_share0),
        .b_share1_i(rhs_share1),
        .random_valid_i(random_valid_i),
        .random_ready_o(random_ready_o),
        .random_i(random_i),
        .response_valid_o(and_response_valid),
        .result_share0_o(and_result_share0),
        .result_share1_o(and_result_share1)
    );

    c256_masked_core_step step (
        .rst_ni(rst_ni),
        .secure_wipe_i(secure_wipe_i),
        .instruction_valid_i(instruction_valid_i),
        .instruction_i(instruction_i),
        .instruction_ready_o(instruction_ready_o),
        .provision_valid_i(provision_valid_i),
        .provision_ready_o(provision_ready_o),
        .provision_addr_i(provision_addr_i),
        .provision_share0_i(provision_share0_i),
        .provision_share1_i(provision_share1_i),
        .random_valid_i(random_valid_i),
        .lhs_share0_i(lhs_share0),
        .lhs_share1_i(lhs_share1),
        .rhs_share0_i(rhs_share0),
        .rhs_share1_i(rhs_share1),
        .lhs_integrity_error_i(lhs_integrity_error),
        .rhs_integrity_error_i(rhs_integrity_error),
        .wipe_busy_i(wipe_busy_o),
        .and_response_valid_i(and_response_valid),
        .and_result_share0_i(and_result_share0),
        .and_result_share1_i(and_result_share1),
        .pending_q_i(pending_q),
        .pending_rd_q_i(pending_rd_q),
        .wipe_request_seen_q_i(wipe_request_seen_q),
        .halted_q_i(halted_o),
        .fault_q_i(fault_o),
        .pc_q_i(pc_o),
        .instruction_count_q_i(instruction_count_o),
        .lhs_addr_o(lhs_addr),
        .rhs_addr_o(rhs_addr),
        .register_write_o(register_write),
        .register_write_addr_o(register_write_addr),
        .register_write_share0_o(register_write_share0),
        .register_write_share1_o(register_write_share1),
        .and_request_valid_o(and_request_valid),
        .wipe_start_o(wipe_start),
        .pending_d_o(pending_d),
        .pending_rd_d_o(pending_rd_d),
        .wipe_request_seen_d_o(wipe_request_seen_d),
        .retire_d_o(retire_d),
        .halted_d_o(halted_d),
        .fault_d_o(fault_d),
        .pc_d_o(pc_d),
        .instruction_count_d_o(instruction_count_d),
        .and_issue_eligible_o(and_issue_eligible)
`ifdef C256_FAULT_INJECTION
        , .verify_corrupt_valid_i(verify_corrupt_valid_i)
`endif
    );

`ifdef FORMAL
    assign formal_pending_o = pending_q;
    assign formal_and_issue_eligible_o = and_issue_eligible;
`endif

    // Keep the sequential architectural state as a separately synthesized and
    // proved boundary. Transition policy remains entirely in `step`.
    c256_masked_core_state state (
        .clk_i(clk_i),
        .rst_ni(rst_ni),
        .pending_d_i(pending_d),
        .pending_q_o(pending_q),
        .pending_rd_d_i(pending_rd_d),
        .pending_rd_q_o(pending_rd_q),
        .wipe_request_seen_d_i(wipe_request_seen_d),
        .wipe_request_seen_q_o(wipe_request_seen_q),
        .retire_d_i(retire_d),
        .retire_q_o(retire_o),
        .halted_d_i(halted_d),
        .halted_q_o(halted_o),
        .fault_d_i(fault_d),
        .fault_q_o(fault_o),
        .pc_d_i(pc_d),
        .pc_q_o(pc_o),
        .instruction_count_d_i(instruction_count_d),
        .instruction_count_q_o(instruction_count_o)
    );

endmodule
