module c256_protected_register_formal;
    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic [2:0] formal_step = '0;
    logic past_valid = 1'b0;

    (* anyseq *) logic write;
    (* anyseq *) logic [255:0] write_data;
    (* anyseq *) logic [55:0] write_check;
    logic [255:0] data;
    logic [55:0] check;

    c256_protected_register dut (
        .clk_i(clk),
        .rst_ni(rst_n),
        .write_i(write),
        .write_data_i(write_data),
        .write_check_i(write_check),
        .data_o(data),
        .check_o(check)
    );

    always @($global_clock) begin
        clk <= !clk;
        formal_step <= formal_step + 1'b1;
        if (formal_step >= 1) begin
            rst_n <= 1'b1;
        end
        past_valid <= 1'b1;

        if (past_valid && clk && !$past(clk)) begin
            if (!$past(rst_n)) begin
                assert(data == '0);
                assert(check == '0);
            end else if (rst_n) begin
                if ($past(write)) begin
                    assert(data == $past(write_data));
                    assert(check == $past(write_check));
                end else begin
                    assert($stable(data));
                    assert($stable(check));
                end
            end
        end
    end
endmodule
