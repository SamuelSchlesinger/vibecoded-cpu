module c256_core (
    input  logic        clk_i,
    input  logic        rst_ni,
    input  logic        secure_wipe_i,
    input  logic        external_fault_i,
    output logic        data_request_o,
    output logic        data_write_o,
    output logic [7:0]  data_addr_o,
    output logic [255:0] data_write_data_o,
    input  logic        data_response_valid_i,
    input  logic [255:0] data_response_data_i,
    input  logic        data_response_error_i,
    input  logic        instruction_valid_i,
    input  logic [31:0] instruction_i,
    output logic        instruction_ready_o,
    output logic        instruction_slot_ready_o,
    output logic        retire_o,
    output logic        halted_o,
    output logic        fault_o,
    output logic        wipe_busy_o,
    output logic        wipe_done_o,
    output logic        wipe_start_o,
    output logic [31:0] pc_o,
    output logic [31:0] instruction_count_o
`ifdef C256_VERIFICATION
    , input  logic [4:0]   verify_register_addr_i
    , output logic [255:0] verify_register_data_o
    , output logic [55:0]  verify_register_check_o
    , output logic         verify_carry_o
    , output logic         verify_borrow_o
    , output logic         verify_zero_o
`endif
`ifdef C256_FAULT_INJECTION
    , input logic         verify_corrupt_valid_i
    , input logic [4:0]   verify_corrupt_register_i
    , input logic [8:0]   verify_corrupt_bit_i
`endif
);
    logic         carry_q;
    logic         borrow_q;
    /* verilator lint_off UNUSEDSIGNAL */
    logic         zero_q;
    /* verilator lint_on UNUSEDSIGNAL */

    logic [5:0] opcode;
    logic [4:0] rd;
    logic [4:0] rs1;
    logic [4:0] rs2;
    logic [7:0] immediate;
    logic decode_legal;
    logic [255:0] exec_result;
    logic exec_carry;
    logic exec_borrow;
    logic exec_zero;
    logic exec_legal;
    logic exec_write;
    logic exec_halt;
    logic [255:0] lhs_data;
    logic [255:0] rhs_data;
    logic lhs_integrity_error;
    logic rhs_integrity_error;
    logic control_active;
    logic retire_d;
    logic halted_d;
    logic fault_d;
    logic [31:0] pc_d;
    logic [31:0] instruction_count_d;
    logic register_write;
    logic defer_accept;
    logic wipe_request_seen_q;
    logic wipe_start;
    logic control_ready;
    logic control_instruction_valid;
    logic control_decode_legal;
    logic control_exec_legal;
    logic control_exec_write;
    logic control_exec_halt;
    logic control_defer;
    logic control_lhs_integrity_error;
    logic control_rhs_integrity_error;
    logic memory_instruction;
    logic memory_pending_q;
    logic memory_load_q;
    logic [4:0] memory_rd_q;
    logic [4:0] register_write_addr;
    logic [255:0] register_write_data;
    logic register_write_carry;
    logic register_write_borrow;
    logic register_write_zero;

    c256_decode decode (
        .instruction_i(instruction_i),
        .opcode_o(opcode),
        .rd_o(rd),
        .rs1_o(rs1),
        .rs2_o(rs2),
        .imm_o(immediate),
        .legal_o(decode_legal)
    );

    c256_exec execute (
        .opcode_i(opcode),
        .lhs_i(lhs_data),
        .rhs_i(rhs_data),
        .imm_i(immediate),
        .carry_i(carry_q),
        .borrow_i(borrow_q),
        .result_o(exec_result),
        .carry_o(exec_carry),
        .borrow_o(exec_borrow),
        .zero_o(exec_zero),
        .legal_o(exec_legal),
        .write_o(exec_write),
        .halt_o(exec_halt)
    );

    c256_register_file register_file (
        .clk_i(clk_i),
        .rst_ni(rst_ni),
        .lhs_addr_i(rs1),
        .rhs_addr_i(rs2),
        .lhs_data_o(lhs_data),
        .rhs_data_o(rhs_data),
        .lhs_integrity_error_o(lhs_integrity_error),
        .rhs_integrity_error_o(rhs_integrity_error),
        .write_i(register_write),
        .write_addr_i(register_write_addr),
        .write_data_i(register_write_data),
        .wipe_start_i(wipe_start),
        .wipe_busy_o(wipe_busy_o),
        .wipe_done_o(wipe_done_o)
`ifdef C256_VERIFICATION
        , .verify_register_addr_i(verify_register_addr_i)
        , .verify_register_data_o(verify_register_data_o)
        , .verify_register_check_o(verify_register_check_o)
        , .verify_wipe_write_o()
        , .verify_wipe_write_addr_o()
`endif
`ifdef C256_FAULT_INJECTION
        , .verify_corrupt_valid_i(verify_corrupt_valid_i)
        , .verify_corrupt_register_i(verify_corrupt_register_i)
        , .verify_corrupt_bit_i(verify_corrupt_bit_i)
`endif
    );

`ifdef C256_FAULT_INJECTION
    assign control_active = rst_ni && !secure_wipe_i && !wipe_busy_o &&
                            !verify_corrupt_valid_i;
`else
    assign control_active = rst_ni && !secure_wipe_i && !wipe_busy_o;
`endif

    assign wipe_start = (secure_wipe_i && !wipe_request_seen_q) ||
                        (fault_d && !fault_o);
    assign wipe_start_o = wipe_start;

    assign memory_instruction = opcode == 6'h12 || opcode == 6'h13;
    assign control_instruction_valid = memory_pending_q ?
                                       data_response_valid_i :
                                       instruction_valid_i;
    assign control_decode_legal = memory_pending_q ?
                                  !data_response_error_i : decode_legal;
    assign control_exec_legal = memory_pending_q ? 1'b1 : exec_legal;
    assign control_exec_write = memory_pending_q ? memory_load_q : exec_write;
    assign control_exec_halt = memory_pending_q ? 1'b0 : exec_halt;
    assign control_defer = !memory_pending_q && memory_instruction;
    assign control_lhs_integrity_error = memory_pending_q ?
                                         1'b0 : lhs_integrity_error;
    assign control_rhs_integrity_error = memory_pending_q ?
                                         1'b0 : rhs_integrity_error;

    assign instruction_ready_o = control_ready && !memory_pending_q;
    assign instruction_slot_ready_o = control_active && !halted_o && !fault_o &&
                                      !memory_pending_q;
    assign data_request_o = defer_accept;
    assign data_write_o = opcode == 6'h13;
    assign data_addr_o = immediate;
    assign data_write_data_o = lhs_data;

    assign register_write_addr = memory_pending_q ? memory_rd_q : rd;
    assign register_write_data = memory_pending_q ?
                                 data_response_data_i : exec_result;
    assign register_write_carry = memory_pending_q ? 1'b0 : exec_carry;
    assign register_write_borrow = memory_pending_q ? 1'b0 : exec_borrow;
    assign register_write_zero = memory_pending_q ?
                                  data_response_data_i == '0 : exec_zero;

    c256_control control (
        .active_i(control_active),
        .external_fault_i(external_fault_i),
        .instruction_valid_i(control_instruction_valid),
        .decode_legal_i(control_decode_legal),
        .exec_legal_i(control_exec_legal),
        .exec_write_i(control_exec_write),
        .exec_halt_i(control_exec_halt),
        .defer_i(control_defer),
        .lhs_integrity_error_i(control_lhs_integrity_error),
        .rhs_integrity_error_i(control_rhs_integrity_error),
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
        .register_write_o(register_write),
        .defer_accept_o(defer_accept)
    );

`ifdef C256_VERIFICATION
    assign verify_carry_o = carry_q;
    assign verify_borrow_o = borrow_q;
    assign verify_zero_o = zero_q;
`endif

    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            carry_q <= 1'b0;
            borrow_q <= 1'b0;
            zero_q <= 1'b0;
            wipe_request_seen_q <= 1'b0;
            memory_pending_q <= 1'b0;
            memory_load_q <= 1'b0;
            memory_rd_q <= '0;
            retire_o <= 1'b0;
            halted_o <= 1'b0;
            fault_o <= 1'b0;
            pc_o <= '0;
            instruction_count_o <= '0;
        end else begin
            wipe_request_seen_q <= secure_wipe_i;
            if (wipe_start || wipe_busy_o || fault_d) begin
                memory_pending_q <= 1'b0;
            end else if (defer_accept) begin
                memory_pending_q <= 1'b1;
                memory_load_q <= opcode == 6'h12;
                memory_rd_q <= rd;
            end else if (memory_pending_q && data_response_valid_i) begin
                memory_pending_q <= 1'b0;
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
            if (wipe_start || wipe_busy_o) begin
                carry_q <= 1'b0;
                borrow_q <= 1'b0;
                zero_q <= 1'b0;
            end else if (register_write) begin
                carry_q <= register_write_carry;
                borrow_q <= register_write_borrow;
                zero_q <= register_write_zero;
            end
        end
    end
endmodule
