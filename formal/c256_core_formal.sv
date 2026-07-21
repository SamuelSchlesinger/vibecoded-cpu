module c256_core_formal;
    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic [3:0] formal_step = 4'b0;
    logic past_valid = 1'b0;
    (* anyseq *) logic instruction_valid;
    (* anyseq *) logic [31:0] instruction;

    logic ready;
    logic slot_ready;
    logic retire;
    logic halted;
    logic fault;
    logic wipe_busy;
    logic wipe_done;
    logic wipe_start;
    logic data_request;
    logic data_write;
    logic [7:0] data_addr;
    logic [255:0] data_write_data;
    logic [31:0] pc;
    logic [31:0] instruction_count;
    logic [5:0] decoded_opcode;
    logic [4:0] decoded_rd;
    logic [4:0] decoded_rs1;
    logic [4:0] decoded_rs2;
    logic [7:0] decoded_imm;
    logic decoded_legal;

    c256_core dut (
        .clk_i(clk), .rst_ni(rst_n),
        .secure_wipe_i(1'b0),
        .external_fault_i(1'b0),
        .data_request_o(data_request), .data_write_o(data_write),
        .data_addr_o(data_addr), .data_write_data_o(data_write_data),
        .data_response_valid_i(1'b0), .data_response_data_i(256'b0),
        .data_response_error_i(1'b0),
        .instruction_valid_i(instruction_valid), .instruction_i(instruction),
        .instruction_ready_o(ready), .instruction_slot_ready_o(slot_ready),
        .retire_o(retire), .halted_o(halted),
        .fault_o(fault), .wipe_busy_o(wipe_busy), .wipe_done_o(wipe_done),
        .wipe_start_o(wipe_start),
        .pc_o(pc), .instruction_count_o(instruction_count)
    );

    c256_decode specification_decode (
        .instruction_i(instruction), .opcode_o(decoded_opcode),
        .rd_o(decoded_rd), .rs1_o(decoded_rs1), .rs2_o(decoded_rs2),
        .imm_o(decoded_imm), .legal_o(decoded_legal)
    );

    always @($global_clock) begin
        clk <= !clk;
        formal_step <= formal_step + 1'b1;
        if (formal_step >= 1) begin
            rst_n <= 1'b1;
        end
        past_valid <= 1'b1;

        assert(!(halted && fault));
        assert(!wipe_busy);
        assert(!wipe_done);
        assert(!data_request);
        assume(decoded_opcode != 6'h12 && decoded_opcode != 6'h13);
        assert(ready == (rst_n && !halted && !fault));
        assert(slot_ready == ready);

        if (past_valid && rst_n && $past(rst_n) && clk && !$past(clk)) begin
            if ($past(halted || fault)) begin
                assert($stable(halted));
                assert($stable(fault));
                assert($stable(pc));
                assert($stable(instruction_count));
                assert(!retire);
            end else if ($past(instruction_valid && ready)) begin
                if (!$past(decoded_legal) || $past(pc) > 32'hffff_fffb ||
                    $past(instruction_count) == 32'hffff_ffff) begin
                    assert(fault);
                    assert(!halted);
                    assert(!retire);
                    assert($stable(pc));
                    assert($stable(instruction_count));
                end else begin
                    assert(!fault);
                    assert(retire);
                    assert(pc == $past(pc) + 4);
                    assert(instruction_count == $past(instruction_count) + 1);
                    assert(halted == ($past(decoded_opcode) == 6'h3f));
                end
            end else begin
                assert(!retire);
                assert($stable(pc));
                assert($stable(instruction_count));
            end
        end
    end
endmodule
