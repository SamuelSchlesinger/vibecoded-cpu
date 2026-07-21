module c256_masked_register_file_formal;
    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic [2:0] formal_step = '0;
    logic past_valid = 1'b0;

    (* anyseq *) logic [4:0] lhs_addr;
    (* anyseq *) logic [4:0] rhs_addr;
    (* anyseq *) logic write;
    (* anyseq *) logic [4:0] write_addr;
    (* anyseq *) logic [255:0] write_share0;
    (* anyseq *) logic [255:0] write_share1;
    (* anyseq *) logic wipe_start;

    logic [255:0] lhs_share0;
    logic [255:0] lhs_share1;
    logic [255:0] rhs_share0;
    logic [255:0] rhs_share1;
    logic lhs_integrity_error;
    logic rhs_integrity_error;
    logic wipe_busy;
    logic wipe_done;
    logic share0_wipe_busy;
    logic share0_wipe_done;
    logic share1_wipe_busy;
    logic share1_wipe_done;
    logic share0_wipe_write;
    logic [4:0] share0_wipe_write_addr;
    logic share1_wipe_write;
    logic [4:0] share1_wipe_write_addr;

    logic spec_busy = 1'b0;
    logic spec_done = 1'b0;
    logic [4:0] spec_index = '0;

    c256_masked_register_file dut (
        .clk_i(clk),
        .rst_ni(rst_n),
        .lhs_addr_i(lhs_addr),
        .rhs_addr_i(rhs_addr),
        .lhs_share0_o(lhs_share0),
        .lhs_share1_o(lhs_share1),
        .rhs_share0_o(rhs_share0),
        .rhs_share1_o(rhs_share1),
        .lhs_integrity_error_o(lhs_integrity_error),
        .rhs_integrity_error_o(rhs_integrity_error),
        .write_i(write),
        .write_addr_i(write_addr),
        .write_share0_i(write_share0),
        .write_share1_i(write_share1),
        .wipe_start_i(wipe_start),
        .wipe_busy_o(wipe_busy),
        .wipe_done_o(wipe_done),
        .verify_register_addr_i('0),
        .verify_share0_data_o(),
        .verify_share0_check_o(),
        .verify_share1_data_o(),
        .verify_share1_check_o(),
        .verify_share0_wipe_busy_o(share0_wipe_busy),
        .verify_share0_wipe_done_o(share0_wipe_done),
        .verify_share1_wipe_busy_o(share1_wipe_busy),
        .verify_share1_wipe_done_o(share1_wipe_done),
        .verify_share0_wipe_write_o(share0_wipe_write),
        .verify_share0_wipe_write_addr_o(share0_wipe_write_addr),
        .verify_share1_wipe_write_o(share1_wipe_write),
        .verify_share1_wipe_write_addr_o(share1_wipe_write_addr)
    );

    wire _unused = &{1'b0, lhs_share0, lhs_share1, rhs_share0, rhs_share1,
                     lhs_integrity_error, rhs_integrity_error, spec_index};

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            spec_busy <= 1'b0;
            spec_done <= 1'b0;
            spec_index <= '0;
        end else begin
            spec_done <= 1'b0;
            if (spec_busy) begin
                if (spec_index == 5'd31) begin
                    spec_busy <= 1'b0;
                    spec_done <= 1'b1;
                    spec_index <= '0;
                end else begin
                    spec_index <= spec_index + 1'b1;
                end
            end else if (wipe_start) begin
                spec_busy <= 1'b1;
                spec_index <= 5'd1;
            end
        end
    end

    always @($global_clock) begin
        clk <= !clk;
        formal_step <= formal_step + 1'b1;
        if (formal_step >= 1) begin
            rst_n <= 1'b1;
        end
        past_valid <= 1'b1;

        if (rst_n) begin
            assert(share0_wipe_busy == spec_busy);
            assert(share1_wipe_busy == spec_busy);
            assert(share0_wipe_done == spec_done);
            assert(share1_wipe_done == spec_done);
            assert(wipe_busy == spec_busy);
            assert(wipe_done == spec_done);
            assert(share0_wipe_write == (spec_busy || wipe_start));
            assert(share1_wipe_write == (spec_busy || wipe_start));
            assert(share0_wipe_write_addr ==
                   (spec_busy ? spec_index : 5'd0));
            assert(share1_wipe_write_addr ==
                   (spec_busy ? spec_index : 5'd0));
        end

        if (past_valid && clk && !$past(clk) && !$past(rst_n)) begin
            assert(!wipe_busy);
            assert(!wipe_done);
            assert(!share0_wipe_busy);
            assert(!share0_wipe_done);
            assert(!share1_wipe_busy);
            assert(!share1_wipe_done);
        end
    end
endmodule
