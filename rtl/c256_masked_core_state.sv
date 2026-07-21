module c256_masked_core_state (
    input  logic        clk_i,
    input  logic        rst_ni,
    input  logic        pending_d_i,
    output logic        pending_q_o,
    input  logic [4:0]  pending_rd_d_i,
    output logic [4:0]  pending_rd_q_o,
    input  logic        wipe_request_seen_d_i,
    output logic        wipe_request_seen_q_o,
    input  logic        retire_d_i,
    output logic        retire_q_o,
    input  logic        halted_d_i,
    output logic        halted_q_o,
    input  logic        fault_d_i,
    output logic        fault_q_o,
    input  logic [31:0] pc_d_i,
    output logic [31:0] pc_q_o,
    input  logic [31:0] instruction_count_d_i,
    output logic [31:0] instruction_count_q_o
);
    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            pending_q_o <= 1'b0;
            pending_rd_q_o <= '0;
            wipe_request_seen_q_o <= 1'b0;
            retire_q_o <= 1'b0;
            halted_q_o <= 1'b0;
            fault_q_o <= 1'b0;
            pc_q_o <= '0;
            instruction_count_q_o <= '0;
        end else begin
            pending_q_o <= pending_d_i;
            pending_rd_q_o <= pending_rd_d_i;
            wipe_request_seen_q_o <= wipe_request_seen_d_i;
            retire_q_o <= retire_d_i;
            halted_q_o <= halted_d_i;
            fault_q_o <= fault_d_i;
            pc_q_o <= pc_d_i;
            instruction_count_q_o <= instruction_count_d_i;
        end
    end
endmodule
