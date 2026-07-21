module c256_masked_and_formal;
    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic [3:0] formal_step = '0;
    logic past_valid = 1'b0;

    (* anyseq *) logic wipe;
    (* anyseq *) logic request_valid;
    (* anyseq *) logic random_valid;
    (* anyseq *) logic [255:0] a_share0;
    (* anyseq *) logic [255:0] a_share1;
    (* anyseq *) logic [255:0] b_share0;
    (* anyseq *) logic [255:0] b_share1;
    (* anyseq *) logic [255:0] random;

    logic request_ready;
    logic random_ready;
    logic response_valid;
    logic [255:0] result_share0;
    logic [255:0] result_share1;

    c256_masked_and dut (
        .clk_i(clk),
        .rst_ni(rst_n),
        .wipe_i(wipe),
        .request_valid_i(request_valid),
        .request_ready_o(request_ready),
        .a_share0_i(a_share0),
        .a_share1_i(a_share1),
        .b_share0_i(b_share0),
        .b_share1_i(b_share1),
        .random_valid_i(random_valid),
        .random_ready_o(random_ready),
        .random_i(random),
        .response_valid_o(response_valid),
        .result_share0_o(result_share0),
        .result_share1_o(result_share1)
    );

    always_comb begin
        assert(request_ready == (rst_n && !wipe && random_valid));
        assert(random_ready == (rst_n && !wipe && request_valid));
    end

    always @($global_clock) begin
        clk <= !clk;
        formal_step <= formal_step + 1'b1;
        if (formal_step >= 1) begin
            rst_n <= 1'b1;
        end
        past_valid <= 1'b1;

        if (past_valid && clk && !$past(clk)) begin
            if (!$past(rst_n) || $past(wipe)) begin
                assert(!response_valid);
                assert(result_share0 == '0);
                assert(result_share1 == '0);
            end else begin
                assert(response_valid == $past(request_valid && random_valid));
                if ($past(request_valid && random_valid)) begin
                    assert(result_share0 ==
                           (($past(a_share0) & $past(b_share0)) ^ $past(random)));
                    assert(result_share1 ==
                           ($past(random) ^
                            ($past(a_share0) & $past(b_share1)) ^
                            ($past(a_share1) & $past(b_share0)) ^
                            ($past(a_share1) & $past(b_share1))));
                    assert((result_share0 ^ result_share1) ==
                           (($past(a_share0) ^ $past(a_share1)) &
                            ($past(b_share0) ^ $past(b_share1))));
                end else begin
                    assert(result_share0 == $past(result_share0));
                    assert(result_share1 == $past(result_share1));
                end
            end
        end
    end
endmodule
