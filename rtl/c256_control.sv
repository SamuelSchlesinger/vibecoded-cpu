module c256_control (
    input  logic        active_i,
    input  logic        instruction_valid_i,
    input  logic        decode_legal_i,
    input  logic        exec_legal_i,
    input  logic        exec_write_i,
    input  logic        exec_halt_i,
    input  logic        lhs_integrity_error_i,
    input  logic        rhs_integrity_error_i,
    input  logic        halted_q_i,
    input  logic        fault_q_i,
    input  logic [31:0] pc_q_i,
    input  logic [31:0] instruction_count_q_i,
    output logic        instruction_ready_o,
    output logic        retire_d_o,
    output logic        halted_d_o,
    output logic        fault_d_o,
    output logic [31:0] pc_d_o,
    output logic [31:0] instruction_count_d_o,
    output logic        register_write_o
);
    logic accepted;
    logic accepted_fault;

    always_comb begin
        instruction_ready_o = active_i && !halted_q_i && !fault_q_i;
        accepted = instruction_valid_i && instruction_ready_o;
        accepted_fault = !decode_legal_i || !exec_legal_i ||
                         pc_q_i > 32'hffff_fffb ||
                         instruction_count_q_i == 32'hffff_ffff ||
                         lhs_integrity_error_i || rhs_integrity_error_i;

        retire_d_o = 1'b0;
        halted_d_o = halted_q_i;
        fault_d_o = fault_q_i;
        pc_d_o = pc_q_i;
        instruction_count_d_o = instruction_count_q_i;
        register_write_o = 1'b0;

        if (accepted) begin
            if (accepted_fault) begin
                fault_d_o = 1'b1;
            end else begin
                retire_d_o = 1'b1;
                halted_d_o = exec_halt_i;
                pc_d_o = pc_q_i + 32'd4;
                instruction_count_d_o = instruction_count_q_i + 32'd1;
                register_write_o = exec_write_i;
            end
        end
    end
endmodule
