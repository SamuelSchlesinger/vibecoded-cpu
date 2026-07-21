module c256_data_memory_formal #(
    parameter integer ADDR_WIDTH = 1
);
    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic [3:0] formal_step = '0;
    logic past_valid = 1'b0;

    (* anyseq *) logic request;
    (* anyseq *) logic write;
    (* anyseq *) logic [ADDR_WIDTH-1:0] addr;
    (* anyseq *) logic [255:0] write_data;
    (* anyconst *) logic [ADDR_WIDTH-1:0] observed_addr;

    logic response_valid;
    logic [255:0] response_data;
    logic response_error;
    logic wipe_busy;
    logic wipe_done;
    logic [255:0] model_data = '0;
    logic model_initialized = 1'b0;

    c256_data_memory #(.ADDR_WIDTH(ADDR_WIDTH)) dut (
        .clk_i(clk),
        .rst_ni(rst_n),
        .request_i(request),
        .write_i(write),
        .addr_i(addr),
        .write_data_i(write_data),
        .response_valid_o(response_valid),
        .response_data_o(response_data),
        .response_error_o(response_error),
        .wipe_start_i(1'b0),
        .wipe_busy_o(wipe_busy),
        .wipe_done_o(wipe_done)
    );

    always @($global_clock) begin
        clk <= !clk;
        formal_step <= formal_step + 1'b1;
        if (formal_step >= 1) begin
            rst_n <= 1'b1;
        end
        past_valid <= 1'b1;

        assert(!wipe_busy);
        assert(!wipe_done);

        if (past_valid && clk && !$past(clk)) begin
            if (!$past(rst_n)) begin
                assert(!response_valid);
                model_data <= '0;
                model_initialized <= 1'b0;
            end else if (rst_n) begin
                assert(response_valid == $past(request));
                if ($past(request && write)) begin
                    assert(!response_error);
                end else if ($past(request && !write && addr == observed_addr)) begin
                    if (model_initialized) begin
                        assert(!response_error);
                        assert(response_data == model_data);
                    end else begin
                        assert(response_error);
                    end
                end

                if ($past(request && write && addr == observed_addr)) begin
                    model_data <= $past(write_data);
                    model_initialized <= 1'b1;
                end
            end
        end
    end
endmodule
