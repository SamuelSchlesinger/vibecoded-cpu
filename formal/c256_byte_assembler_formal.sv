module c256_byte_assembler_formal;
    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic [3:0] formal_step = '0;
    logic past_valid = 1'b0;
    (* anyseq *) logic clear;
    (* anyseq *) logic byte_valid;
    (* anyseq *) logic [7:0] byte_value;
    (* anyseq *) logic word_ready;
    (* anyconst *) logic [4:0] watched_byte;

    logic byte_ready;
    logic word_valid;
    logic [255:0] word;
    logic [4:0] byte_count;

    c256_byte_assembler dut (
        .clk_i(clk),
        .rst_ni(rst_n),
        .clear_i(clear),
        .byte_valid_i(byte_valid),
        .byte_ready_o(byte_ready),
        .byte_i(byte_value),
        .word_valid_o(word_valid),
        .word_ready_i(word_ready),
        .word_o(word),
        .byte_count_o(byte_count)
    );

    always @($global_clock) begin
        clk <= !clk;
        formal_step <= formal_step + 1'b1;
        if (formal_step >= 1) begin
            rst_n <= 1'b1;
        end
        past_valid <= 1'b1;

        assert(byte_ready == (rst_n && !clear && !word_valid));
        if (word_valid) begin
            assert(byte_count == 0);
            assert(!byte_ready);
        end

        if (past_valid && rst_n && $past(rst_n) &&
            clk && !$past(clk)) begin
            if ($past(clear)) begin
                assert(!word_valid);
                assert(word == 0);
                assert(byte_count == 0);
            end else if ($past(word_valid)) begin
                if ($past(word_ready)) begin
                    assert(!word_valid);
                    assert(word == 0);
                    assert(byte_count == 0);
                end else begin
                    assert(word_valid);
                    assert($stable(word));
                    assert($stable(byte_count));
                end
            end else if ($past(byte_valid && byte_ready)) begin
                assert(
                    word[$past(byte_count) * 8 +: 8] ==
                    $past(byte_value)
                );
                if (watched_byte != $past(byte_count)) begin
                    assert(
                        word[watched_byte * 8 +: 8] ==
                        $past(word[watched_byte * 8 +: 8])
                    );
                end
                if ($past(byte_count) == 31) begin
                    assert(word_valid);
                    assert(byte_count == 0);
                end else begin
                    assert(!word_valid);
                    assert(byte_count == $past(byte_count) + 1'b1);
                end
            end else begin
                assert($stable(word_valid));
                assert($stable(word));
                assert($stable(byte_count));
            end
        end
    end
endmodule
