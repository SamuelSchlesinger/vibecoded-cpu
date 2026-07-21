module c256_masked_core_step (
    input  logic         rst_ni,
    input  logic         secure_wipe_i,
    input  logic         instruction_valid_i,
    input  logic [31:0]  instruction_i,
    output logic         instruction_ready_o,
    input  logic         provision_valid_i,
    output logic         provision_ready_o,
    input  logic [4:0]   provision_addr_i,
    input  logic [255:0] provision_share0_i,
    input  logic [255:0] provision_share1_i,
    input  logic         random_valid_i,
    input  logic [255:0] lhs_share0_i,
    input  logic [255:0] lhs_share1_i,
    input  logic [255:0] rhs_share0_i,
    input  logic [255:0] rhs_share1_i,
    input  logic         lhs_integrity_error_i,
    input  logic         rhs_integrity_error_i,
    input  logic         wipe_busy_i,
    input  logic         and_response_valid_i,
    input  logic [255:0] and_result_share0_i,
    input  logic [255:0] and_result_share1_i,
    input  logic         pending_q_i,
    input  logic [4:0]   pending_rd_q_i,
    input  logic         wipe_request_seen_q_i,
    input  logic         halted_q_i,
    input  logic         fault_q_i,
    input  logic [31:0]  pc_q_i,
    input  logic [31:0]  instruction_count_q_i,
    output logic [4:0]   lhs_addr_o,
    output logic [4:0]   rhs_addr_o,
    output logic         register_write_o,
    output logic [4:0]   register_write_addr_o,
    output logic [255:0] register_write_share0_o,
    output logic [255:0] register_write_share1_o,
    output logic         and_request_valid_o,
    output logic         wipe_start_o,
    output logic         pending_d_o,
    output logic [4:0]   pending_rd_d_o,
    output logic         wipe_request_seen_d_o,
    output logic         retire_d_o,
    output logic         halted_d_o,
    output logic         fault_d_o,
    output logic [31:0]  pc_d_o,
    output logic [31:0]  instruction_count_d_o,
    output logic         and_issue_eligible_o
`ifdef C256_FAULT_INJECTION
    , input logic verify_corrupt_valid_i
`endif
);
    logic [5:0] opcode;
    logic [4:0] rd;
    logic [4:0] rs1;
    logic [4:0] rs2;
    logic [7:0] immediate;
    logic decode_legal;
    logic uses_lhs;
    logic uses_rhs;
    logic [255:0] exec_share0;
    logic [255:0] exec_share1;
    logic exec_legal;
    logic exec_write;
    logic exec_halt;
    logic exec_requires_entropy;
    logic effective_integrity_error;
    logic counter_safe;
    logic control_active;
    logic control_ready;
    logic control_instruction_valid;
    logic control_decode_legal;
    logic control_exec_legal;
    logic control_exec_write;
    logic control_exec_halt;
    logic control_defer;
    logic control_lhs_error;
    logic control_rhs_error;
    logic control_retire_d;
    logic control_halted_d;
    logic control_fault_d;
    logic [31:0] control_pc_d;
    logic [31:0] control_instruction_count_d;
    logic control_register_write;
    logic defer_accept;
    logic provision_accept;

    c256_masked_decode decode (
        .instruction_i(instruction_i),
        .opcode_o(opcode),
        .rd_o(rd),
        .rs1_o(rs1),
        .rs2_o(rs2),
        .imm_o(immediate),
        .legal_o(decode_legal),
        .uses_lhs_o(uses_lhs),
        .uses_rhs_o(uses_rhs)
    );

    c256_masked_exec execute (
        .opcode_i(opcode),
        .lhs_share0_i(lhs_share0_i),
        .lhs_share1_i(lhs_share1_i),
        .rhs_share0_i(rhs_share0_i),
        .rhs_share1_i(rhs_share1_i),
        .imm_i(immediate),
        .result_share0_o(exec_share0),
        .result_share1_o(exec_share1),
        .legal_o(exec_legal),
        .write_o(exec_write),
        .halt_o(exec_halt),
        .requires_entropy_o(exec_requires_entropy)
    );

    assign lhs_addr_o = rs1;
    assign rhs_addr_o = rs2;
    assign effective_integrity_error =
        (uses_lhs && lhs_integrity_error_i) ||
        (uses_rhs && rhs_integrity_error_i);
    assign counter_safe = pc_q_i <= 32'hffff_fffb &&
                          instruction_count_q_i != 32'hffff_ffff;

`ifdef C256_FAULT_INJECTION
    assign control_active = rst_ni && !secure_wipe_i && !wipe_busy_i &&
                            !verify_corrupt_valid_i;
`else
    assign control_active = rst_ni && !secure_wipe_i && !wipe_busy_i;
`endif

    // Entropy is admitted only after all public/control and integrity checks
    // have passed. Other instructions remain immediately acceptable so an
    // illegal or faulting instruction can enter the terminal fault path.
    assign and_issue_eligible_o = !pending_q_i && instruction_valid_i &&
                                  decode_legal && exec_legal &&
                                  exec_requires_entropy &&
                                  !effective_integrity_error && counter_safe;
    assign control_instruction_valid = pending_q_i ? and_response_valid_i :
                                       instruction_valid_i &&
                                       (!and_issue_eligible_o ||
                                        random_valid_i);
    assign control_decode_legal = pending_q_i ? 1'b1 : decode_legal;
    assign control_exec_legal = pending_q_i ? 1'b1 : exec_legal;
    assign control_exec_write = pending_q_i ? 1'b1 : exec_write;
    assign control_exec_halt = pending_q_i ? 1'b0 : exec_halt;
    assign control_defer = !pending_q_i && exec_requires_entropy;
    assign control_lhs_error = pending_q_i ? 1'b0 :
                               (uses_lhs && lhs_integrity_error_i);
    assign control_rhs_error = pending_q_i ? 1'b0 :
                               (uses_rhs && rhs_integrity_error_i);

    assign instruction_ready_o = !pending_q_i && control_ready &&
                                 (!and_issue_eligible_o || random_valid_i);
    assign and_request_valid_o = !pending_q_i && control_ready &&
                                 and_issue_eligible_o;

    c256_control control (
        .active_i(control_active),
        .external_fault_i(1'b0),
        .instruction_valid_i(control_instruction_valid),
        .decode_legal_i(control_decode_legal),
        .exec_legal_i(control_exec_legal),
        .exec_write_i(control_exec_write),
        .exec_halt_i(control_exec_halt),
        .defer_i(control_defer),
        .lhs_integrity_error_i(control_lhs_error),
        .rhs_integrity_error_i(control_rhs_error),
        .halted_q_i(halted_q_i),
        .fault_q_i(fault_q_i),
        .pc_q_i(pc_q_i),
        .instruction_count_q_i(instruction_count_q_i),
        .instruction_ready_o(control_ready),
        .retire_d_o(control_retire_d),
        .halted_d_o(control_halted_d),
        .fault_d_o(control_fault_d),
        .pc_d_o(control_pc_d),
        .instruction_count_d_o(control_instruction_count_d),
        .register_write_o(control_register_write),
        .defer_accept_o(defer_accept)
    );

    // This direct two-share write port is a bring-up/provisioning interface,
    // not a secure key-sideload boundary.
    assign provision_ready_o = control_active && !halted_q_i && !fault_q_i &&
                               !pending_q_i && !instruction_valid_i;
    assign provision_accept = provision_valid_i && provision_ready_o;
    assign register_write_o = provision_accept || control_register_write;
    assign register_write_addr_o = provision_accept ? provision_addr_i :
                                   (pending_q_i ? pending_rd_q_i : rd);
    assign register_write_share0_o = provision_accept ? provision_share0_i :
                                     (pending_q_i ? and_result_share0_i :
                                      exec_share0);
    assign register_write_share1_o = provision_accept ? provision_share1_i :
                                     (pending_q_i ? and_result_share1_i :
                                      exec_share1);

    assign wipe_start_o = (secure_wipe_i && !wipe_request_seen_q_i) ||
                          (control_fault_d && !fault_q_i);

    always_comb begin
        wipe_request_seen_d_o = secure_wipe_i;
        pending_d_o = pending_q_i;
        pending_rd_d_o = pending_rd_q_i;

        if (wipe_start_o || wipe_busy_i || control_fault_d) begin
            pending_d_o = 1'b0;
        end else if (defer_accept) begin
            pending_d_o = 1'b1;
            pending_rd_d_o = rd;
        end else if (pending_q_i && and_response_valid_i) begin
            pending_d_o = 1'b0;
        end

        if (secure_wipe_i && !wipe_request_seen_q_i) begin
            retire_d_o = 1'b0;
            halted_d_o = halted_q_i || !fault_q_i;
            fault_d_o = fault_q_i;
            pc_d_o = '0;
            instruction_count_d_o = '0;
        end else begin
            retire_d_o = control_retire_d;
            halted_d_o = control_halted_d;
            fault_d_o = control_fault_d;
            pc_d_o = control_pc_d;
            instruction_count_d_o = control_instruction_count_d;
        end
    end
endmodule
