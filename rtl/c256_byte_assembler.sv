module c256_byte_assembler (
    input  logic         clk_i,
    input  logic         rst_ni,
    input  logic         clear_i,
    input  logic         byte_valid_i,
    output logic         byte_ready_o,
    input  logic [7:0]   byte_i,
    output logic         word_valid_o,
    input  logic         word_ready_i,
    output logic [255:0] word_o,
    output logic [4:0]   byte_count_o
);
    logic byte_accept;

    assign byte_ready_o = rst_ni && !clear_i && !word_valid_o;
    assign byte_accept = byte_valid_i && byte_ready_o;

    // Bytes arrive least-significant first. A complete word is held stable
    // until consumed; consumption and every clear event erase the staging
    // register instead of merely dropping its valid bit.
    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            word_valid_o <= 1'b0;
            word_o <= '0;
            byte_count_o <= '0;
        end else if (clear_i) begin
            word_valid_o <= 1'b0;
`ifdef C256_FORMAL_MUTATION
            word_o <= word_o;
`else
            word_o <= '0;
`endif
            byte_count_o <= '0;
        end else if (word_valid_o) begin
            if (word_ready_i) begin
                word_valid_o <= 1'b0;
                word_o <= '0;
                byte_count_o <= '0;
            end
        end else if (byte_accept) begin
            word_o[byte_count_o * 8 +: 8] <= byte_i;
            if (byte_count_o == 5'd31) begin
                word_valid_o <= 1'b1;
                byte_count_o <= '0;
            end else begin
                byte_count_o <= byte_count_o + 1'b1;
            end
        end
    end
endmodule
