module c256_masked_fpga_shell_state (
    input  logic       clk_i,
    input  logic       rst_ni,
    input  logic       provision_active_d_i,
    output logic       provision_active_q_o,
    input  logic [4:0] provision_addr_d_i,
    output logic [4:0] provision_addr_q_o
);
    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            provision_active_q_o <= 1'b0;
            provision_addr_q_o <= '0;
        end else begin
            provision_active_q_o <= provision_active_d_i;
            provision_addr_q_o <= provision_addr_d_i;
        end
    end
endmodule
