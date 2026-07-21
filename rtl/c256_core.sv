module c256_core (
    input  logic        clk_i,
    input  logic        rst_ni,
    input  logic        instruction_valid_i,
    input  logic [31:0] instruction_i,
    output logic        instruction_ready_o,
    output logic        retire_o,
    output logic        halted_o,
    output logic        fault_o,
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
        .write_addr_i(rd),
        .write_data_i(exec_result)
`ifdef C256_VERIFICATION
        , .verify_register_addr_i(verify_register_addr_i)
        , .verify_register_data_o(verify_register_data_o)
        , .verify_register_check_o(verify_register_check_o)
`endif
`ifdef C256_FAULT_INJECTION
        , .verify_corrupt_valid_i(verify_corrupt_valid_i)
        , .verify_corrupt_register_i(verify_corrupt_register_i)
        , .verify_corrupt_bit_i(verify_corrupt_bit_i)
`endif
    );

`ifdef C256_FAULT_INJECTION
    assign control_active = rst_ni && !verify_corrupt_valid_i;
`else
    assign control_active = rst_ni;
`endif

    c256_control control (
        .active_i(control_active),
        .instruction_valid_i(instruction_valid_i),
        .decode_legal_i(decode_legal),
        .exec_legal_i(exec_legal),
        .exec_write_i(exec_write),
        .exec_halt_i(exec_halt),
        .lhs_integrity_error_i(lhs_integrity_error),
        .rhs_integrity_error_i(rhs_integrity_error),
        .halted_q_i(halted_o),
        .fault_q_i(fault_o),
        .pc_q_i(pc_o),
        .instruction_count_q_i(instruction_count_o),
        .instruction_ready_o(instruction_ready_o),
        .retire_d_o(retire_d),
        .halted_d_o(halted_d),
        .fault_d_o(fault_d),
        .pc_d_o(pc_d),
        .instruction_count_d_o(instruction_count_d),
        .register_write_o(register_write)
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
            retire_o <= 1'b0;
            halted_o <= 1'b0;
            fault_o <= 1'b0;
            pc_o <= '0;
            instruction_count_o <= '0;
        end else begin
            retire_o <= retire_d;
            halted_o <= halted_d;
            fault_o <= fault_d;
            pc_o <= pc_d;
            instruction_count_o <= instruction_count_d;
            if (register_write) begin
                carry_q <= exec_carry;
                borrow_q <= exec_borrow;
                zero_q <= exec_zero;
            end
        end
    end
endmodule
