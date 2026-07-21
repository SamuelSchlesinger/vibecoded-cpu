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
    logic [5:0] opcode;
    logic [4:0] rd;
    logic [4:0] rs1;
    logic [4:0] rs2;
    logic [7:0] immediate;
    logic decode_legal;
    logic uses_lhs;
    logic uses_rhs;
    logic [255:0] lhs_share0;
    logic [255:0] lhs_share1;
    logic [255:0] rhs_share0;
    logic [255:0] rhs_share1;
    logic lhs_integrity_error;
    logic rhs_integrity_error;
    logic effective_integrity_error;
    logic [255:0] exec_share0;
    logic [255:0] exec_share1;
    logic exec_legal;
    logic exec_write;
    logic exec_halt;
    logic exec_requires_entropy;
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
    logic retire_d;
    logic halted_d;
    logic fault_d;
    logic [31:0] pc_d;
    logic [31:0] instruction_count_d;
    logic control_register_write;
    logic defer_accept;
    logic and_issue_eligible;
    logic counter_safe;
    logic and_request_valid;
    logic and_request_ready;
    logic and_response_valid;
    logic [255:0] and_result_share0;
    logic [255:0] and_result_share1;
    logic pending_q;
    logic [4:0] pending_rd_q;
    logic provision_accept;
    logic register_write;
    logic [4:0] register_write_addr;
    logic [255:0] register_write_share0;
    logic [255:0] register_write_share1;
    logic wipe_start;
    logic wipe_request_seen_q;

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
        .lhs_share0_i(lhs_share0),
        .lhs_share1_i(lhs_share1),
        .rhs_share0_i(rhs_share0),
        .rhs_share1_i(rhs_share1),
        .imm_i(immediate),
        .result_share0_o(exec_share0),
        .result_share1_o(exec_share1),
        .legal_o(exec_legal),
        .write_o(exec_write),
        .halt_o(exec_halt),
        .requires_entropy_o(exec_requires_entropy)
    );

    c256_masked_register_file register_file (
        .clk_i(clk_i),
        .rst_ni(rst_ni),
        .lhs_addr_i(rs1),
        .rhs_addr_i(rs2),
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
`endif
`ifdef C256_FAULT_INJECTION
        , .verify_corrupt_valid_i(verify_corrupt_valid_i)
        , .verify_corrupt_share_i(verify_corrupt_share_i)
        , .verify_corrupt_register_i(verify_corrupt_register_i)
        , .verify_corrupt_bit_i(verify_corrupt_bit_i)
`endif
    );

    assign effective_integrity_error =
        (uses_lhs && lhs_integrity_error) ||
        (uses_rhs && rhs_integrity_error);
    assign counter_safe = pc_o <= 32'hffff_fffb &&
                          instruction_count_o != 32'hffff_ffff;

`ifdef C256_FAULT_INJECTION
    assign control_active = rst_ni && !secure_wipe_i && !wipe_busy_o &&
                            !verify_corrupt_valid_i;
`else
    assign control_active = rst_ni && !secure_wipe_i && !wipe_busy_o;
`endif

    // A WAND can consume entropy only after every public/control and integrity
    // precondition has passed. Illegal or faulting instructions remain
    // immediately acceptable so they can enter the terminal fault path.
    assign and_issue_eligible = !pending_q && instruction_valid_i &&
                                decode_legal && exec_legal &&
                                exec_requires_entropy &&
                                !effective_integrity_error && counter_safe;
    // Do not feed and_request_ready back into shared control: the gadget's
    // same-cycle fault wipe depends on fault_d, which itself depends on
    // instruction acceptance. For an eligible WAND, the gadget contract makes
    // request readiness equivalent to random_valid_i; all other cases enter
    // the ordinary accept/fault path without consuming entropy.
    assign control_instruction_valid = pending_q ? and_response_valid :
                                       instruction_valid_i &&
                                       (!and_issue_eligible || random_valid_i);
    assign control_decode_legal = pending_q ? 1'b1 : decode_legal;
    assign control_exec_legal = pending_q ? 1'b1 : exec_legal;
    assign control_exec_write = pending_q ? 1'b1 : exec_write;
    assign control_exec_halt = pending_q ? 1'b0 : exec_halt;
    assign control_defer = !pending_q && exec_requires_entropy;
    assign control_lhs_error = pending_q ? 1'b0 :
                               (uses_lhs && lhs_integrity_error);
    assign control_rhs_error = pending_q ? 1'b0 :
                               (uses_rhs && rhs_integrity_error);

    assign instruction_ready_o = !pending_q && control_ready &&
                                 (!and_issue_eligible || random_valid_i);
    assign and_request_valid = !pending_q && control_ready &&
                               and_issue_eligible;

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
        .halted_q_i(halted_o),
        .fault_q_i(fault_o),
        .pc_q_i(pc_o),
        .instruction_count_q_i(instruction_count_o),
        .instruction_ready_o(control_ready),
        .retire_d_o(retire_d),
        .halted_d_o(halted_d),
        .fault_d_o(fault_d),
        .pc_d_o(pc_d),
        .instruction_count_d_o(instruction_count_d),
        .register_write_o(control_register_write),
        .defer_accept_o(defer_accept)
    );

    // This direct two-share write port is a bring-up/provisioning interface.
    // It is intentionally not described as a secure key-sideload boundary.
    assign provision_ready_o = control_active && !halted_o && !fault_o &&
                               !pending_q && !instruction_valid_i;
    assign provision_accept = provision_valid_i && provision_ready_o;
    assign register_write = provision_accept || control_register_write;
    assign register_write_addr = provision_accept ? provision_addr_i :
                                 (pending_q ? pending_rd_q : rd);
    assign register_write_share0 = provision_accept ? provision_share0_i :
                                   (pending_q ? and_result_share0 :
                                    exec_share0);
    assign register_write_share1 = provision_accept ? provision_share1_i :
                                   (pending_q ? and_result_share1 :
                                    exec_share1);

    assign wipe_start = (secure_wipe_i && !wipe_request_seen_q) ||
                        (fault_d && !fault_o);

`ifdef FORMAL
    assign formal_pending_o = pending_q;
    assign formal_and_issue_eligible_o = and_issue_eligible;
`endif

    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            wipe_request_seen_q <= 1'b0;
            pending_q <= 1'b0;
            pending_rd_q <= '0;
            retire_o <= 1'b0;
            halted_o <= 1'b0;
            fault_o <= 1'b0;
            pc_o <= '0;
            instruction_count_o <= '0;
        end else begin
            wipe_request_seen_q <= secure_wipe_i;
            if (wipe_start || wipe_busy_o || fault_d) begin
                pending_q <= 1'b0;
            end else if (defer_accept) begin
                pending_q <= 1'b1;
                pending_rd_q <= rd;
            end else if (pending_q && and_response_valid) begin
                pending_q <= 1'b0;
            end

            if (secure_wipe_i && !wipe_request_seen_q) begin
                retire_o <= 1'b0;
                halted_o <= halted_o || !fault_o;
                fault_o <= fault_o;
                pc_o <= '0;
                instruction_count_o <= '0;
            end else begin
                retire_o <= retire_d;
                halted_o <= halted_d;
                fault_o <= fault_d;
                pc_o <= pc_d;
                instruction_count_o <= instruction_count_d;
            end
        end
    end

    wire _unused = &{1'b0, and_request_ready};
endmodule
