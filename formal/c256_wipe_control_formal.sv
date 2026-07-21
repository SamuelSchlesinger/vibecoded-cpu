module c256_wipe_control_formal #(
    parameter integer ADDR_WIDTH = 5
);
    localparam logic [ADDR_WIDTH-1:0] LAST_ADDR = {ADDR_WIDTH{1'b1}};
    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic [2:0] formal_step = '0;
    logic past_valid = 1'b0;
    (* anyseq *) logic start;

    logic busy;
    logic done;
    logic write;
    logic [ADDR_WIDTH-1:0] write_addr;

    c256_wipe_control #(.ADDR_WIDTH(ADDR_WIDTH)) dut (
        .clk_i(clk),
        .rst_ni(rst_n),
        .start_i(start),
        .busy_o(busy),
        .done_o(done),
        .write_o(write),
        .write_addr_o(write_addr)
    );

    always @($global_clock) begin
        clk <= !clk;
        formal_step <= formal_step + 1'b1;
        if (formal_step >= 1) begin
            rst_n <= 1'b1;
        end
        past_valid <= 1'b1;

        assert(write == (busy || start));
        if (busy) begin
            assert(write_addr != 0);
        end else begin
            assert(write_addr == 0);
        end
        if (done) begin
            assert(!busy);
        end

        if (past_valid && clk && !$past(clk)) begin
            if (!$past(rst_n)) begin
                assert(!busy);
                assert(!done);
                assert(write_addr == 0);
            end else if ($past(busy)) begin
                if ($past(write_addr) == LAST_ADDR) begin
                    assert(!busy);
                    assert(done);
                    assert(write_addr == 0);
                end else begin
                    assert(busy);
                    assert(!done);
                    assert(write_addr == $past(write_addr) + 1'b1);
                end
            end else if ($past(start)) begin
                assert(busy);
                assert(!done);
                assert(write_addr == {{(ADDR_WIDTH - 1){1'b0}}, 1'b1});
            end else begin
                assert(!busy);
                assert(!done);
                assert(write_addr == 0);
            end
        end
    end
endmodule
