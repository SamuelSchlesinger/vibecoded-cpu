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
    logic [255:0] registers_q [0:31];
    logic [55:0]  register_checks_q [0:31];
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
    logic [55:0] exec_result_check;
    logic lhs_integrity_error;
    logic rhs_integrity_error;
    integer register_index;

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
        .lhs_i(registers_q[rs1]),
        .rhs_i(registers_q[rs2]),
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

    c256_wide_integrity_check lhs_integrity (
        .data_i(registers_q[rs1]),
        .check_i(register_checks_q[rs1]),
        .error_o(lhs_integrity_error)
    );

    c256_wide_integrity_check rhs_integrity (
        .data_i(registers_q[rs2]),
        .check_i(register_checks_q[rs2]),
        .error_o(rhs_integrity_error)
    );

    c256_wide_integrity_encode result_integrity (
        .data_i(exec_result),
        .check_o(exec_result_check)
    );

    assign instruction_ready_o = rst_ni && !halted_o && !fault_o;

`ifdef C256_VERIFICATION
    assign verify_register_data_o = registers_q[verify_register_addr_i];
    assign verify_register_check_o = register_checks_q[verify_register_addr_i];
    assign verify_carry_o = carry_q;
    assign verify_borrow_o = borrow_q;
    assign verify_zero_o = zero_q;
`endif

    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            for (register_index = 0; register_index < 32; register_index = register_index + 1) begin
                registers_q[register_index] <= '0;
                register_checks_q[register_index] <= '0;
            end
            carry_q <= 1'b0;
            borrow_q <= 1'b0;
            zero_q <= 1'b0;
            retire_o <= 1'b0;
            halted_o <= 1'b0;
            fault_o <= 1'b0;
            pc_o <= '0;
            instruction_count_o <= '0;
        end else begin
            retire_o <= 1'b0;
`ifdef C256_FAULT_INJECTION
            if (verify_corrupt_valid_i) begin
                if (verify_corrupt_bit_i < 9'd256) begin
                    registers_q[verify_corrupt_register_i][verify_corrupt_bit_i[7:0]] <=
                        ~registers_q[verify_corrupt_register_i][verify_corrupt_bit_i[7:0]];
                end else if (verify_corrupt_bit_i < 9'd312) begin
                    register_checks_q[verify_corrupt_register_i][verify_corrupt_bit_i[5:0]] <=
                        ~register_checks_q[verify_corrupt_register_i][verify_corrupt_bit_i[5:0]];
                end
            end else begin
`endif
            if (instruction_valid_i && instruction_ready_o) begin
                if (!decode_legal || !exec_legal || pc_o > 32'hffff_fffb ||
                    instruction_count_o == 32'hffff_ffff ||
                    lhs_integrity_error || rhs_integrity_error) begin
                    fault_o <= 1'b1;
                end else begin
                    if (exec_write) begin
                        registers_q[rd] <= exec_result;
                        register_checks_q[rd] <= exec_result_check;
                        carry_q <= exec_carry;
                        borrow_q <= exec_borrow;
                        zero_q <= exec_zero;
                    end
                    retire_o <= 1'b1;
                    pc_o <= pc_o + 32'd4;
                    instruction_count_o <= instruction_count_o + 32'd1;
                    if (exec_halt) begin
                        halted_o <= 1'b1;
                    end
                end
            end
`ifdef C256_FAULT_INJECTION
            end
`endif
        end
    end
endmodule
