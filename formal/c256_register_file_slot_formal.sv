module c256_register_file_slot_formal;
    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic [2:0] formal_step = '0;
    logic past_valid = 1'b0;

    (* anyseq *) logic user_write;
    (* anyseq *) logic [255:0] user_write_data;
    (* anyseq *) logic [55:0] user_write_check;
    (* anyseq *) logic wipe_start;
    (* anyconst *) logic [4:0] slot_addr;

    logic wipe_busy;
    logic wipe_done;
    logic wipe_write;
    logic [4:0] wipe_write_addr;
    logic slot_write;
    logic [255:0] slot_write_data;
    logic [55:0] slot_write_check;
    logic [255:0] slot_data;
    logic [55:0] slot_check;

    assign slot_write = (wipe_write && wipe_write_addr == slot_addr) ||
                        (!wipe_write && user_write);
    assign slot_write_data = wipe_write ? '0 : user_write_data;
    assign slot_write_check = wipe_write ? '0 : user_write_check;

    c256_wipe_control wipe_control (
        .clk_i(clk),
        .rst_ni(rst_n),
        .start_i(wipe_start),
        .busy_o(wipe_busy),
        .done_o(wipe_done),
        .write_o(wipe_write),
        .write_addr_o(wipe_write_addr)
    );

    c256_protected_register slot (
        .clk_i(clk),
        .rst_ni(rst_n),
        .write_i(slot_write),
        .write_data_i(slot_write_data),
        .write_check_i(slot_write_check),
        .data_o(slot_data),
        .check_o(slot_check)
    );

    always @($global_clock) begin
        clk <= !clk;
        formal_step <= formal_step + 1'b1;
        if (formal_step >= 1) begin
            rst_n <= 1'b1;
        end
        past_valid <= 1'b1;

        if (wipe_busy && slot_addr < wipe_write_addr) begin
            assert(slot_data == '0);
            assert(slot_check == '0);
        end
        if (wipe_done) begin
            assert(slot_data == '0);
            assert(slot_check == '0);
        end

        if (past_valid && clk && !$past(clk)) begin
            if (!$past(rst_n)) begin
                assert(slot_data == '0);
                assert(slot_check == '0);
            end else if ($past(slot_write)) begin
                assert(slot_data == $past(slot_write_data));
                assert(slot_check == $past(slot_write_check));
            end else begin
                assert($stable(slot_data));
                assert($stable(slot_check));
            end
        end
    end
endmodule
