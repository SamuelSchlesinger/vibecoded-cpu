module c256_board_transport_state (
    input  logic        clk_i,
    input  logic        rst_ni,
    input  logic [2:0]  state_d_i,
    output logic [2:0]  state_q_o,
    input  logic [1:0]  payload_count_d_i,
    output logic [1:0]  payload_count_q_o,
    input  logic [31:0] instruction_d_i,
    output logic [31:0] instruction_q_o,
    input  logic [4:0]  provision_addr_d_i,
    output logic [4:0]  provision_addr_q_o,
    input  logic [31:0] response_d_i,
    output logic [31:0] response_q_o,
    input  logic [2:0]  response_length_d_i,
    output logic [2:0]  response_length_q_o,
    input  logic [1:0]  response_index_d_i,
    output logic [1:0]  response_index_q_o,
    input  logic        retire_sticky_d_i,
    output logic        retire_sticky_q_o,
    input  logic        wipe_done_sticky_d_i,
    output logic        wipe_done_sticky_q_o,
    input  logic        transport_fault_d_i,
    output logic        transport_fault_q_o
);
    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            state_q_o <= '0;
            payload_count_q_o <= '0;
            instruction_q_o <= '0;
            provision_addr_q_o <= '0;
            response_q_o <= '0;
            response_length_q_o <= '0;
            response_index_q_o <= '0;
            retire_sticky_q_o <= 1'b0;
            wipe_done_sticky_q_o <= 1'b0;
            transport_fault_q_o <= 1'b0;
        end else begin
            state_q_o <= state_d_i;
            payload_count_q_o <= payload_count_d_i;
            instruction_q_o <= instruction_d_i;
            provision_addr_q_o <= provision_addr_d_i;
            response_q_o <= response_d_i;
            response_length_q_o <= response_length_d_i;
            response_index_q_o <= response_index_d_i;
            retire_sticky_q_o <= retire_sticky_d_i;
            wipe_done_sticky_q_o <= wipe_done_sticky_d_i;
            transport_fault_q_o <= transport_fault_d_i;
        end
    end
endmodule
