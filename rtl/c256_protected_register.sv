module c256_protected_register (
    input  logic         clk_i,
    input  logic         rst_ni,
    input  logic         write_i,
    input  logic [255:0] write_data_i,
    input  logic [55:0]  write_check_i,
    output logic [255:0] data_o,
    output logic [55:0]  check_o
`ifdef C256_FAULT_INJECTION
    , input logic         verify_corrupt_valid_i
    , input logic [8:0]   verify_corrupt_bit_i
`endif
);
    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            data_o <= '0;
            check_o <= '0;
        end else begin
`ifdef C256_FAULT_INJECTION
            if (verify_corrupt_valid_i) begin
                if (verify_corrupt_bit_i < 9'd256) begin
                    data_o[verify_corrupt_bit_i[7:0]] <=
                        ~data_o[verify_corrupt_bit_i[7:0]];
                end else if (verify_corrupt_bit_i < 9'd312) begin
                    check_o[verify_corrupt_bit_i[5:0]] <=
                        ~check_o[verify_corrupt_bit_i[5:0]];
                end
            end else begin
`endif
            if (write_i) begin
                data_o <= write_data_i;
                check_o <= write_check_i;
            end
`ifdef C256_FAULT_INJECTION
            end
`endif
        end
    end
endmodule
