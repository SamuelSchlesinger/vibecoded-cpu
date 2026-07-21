module c256_masked_core_formal;
    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic [3:0] formal_step = '0;
    logic past_valid = 1'b0;
    (* anyseq *) logic instruction_valid;
    (* anyseq *) logic [31:0] instruction;
    (* anyseq *) logic random_valid;
    (* anyseq *) logic [255:0] random;

    logic ready;
    logic retire;
    logic random_ready;
    logic halted;
    logic fault;
    logic wipe_busy;
    logic wipe_done;
    logic [31:0] pc;
    logic [31:0] instruction_count;
    logic pending;
    logic and_issue_eligible;
    logic [5:0] decoded_opcode;
    logic [4:0] decoded_rd;
    logic [4:0] decoded_rs1;
    logic [4:0] decoded_rs2;
    logic [7:0] decoded_imm;
    logic decoded_legal;
    logic decoded_uses_lhs;
    logic decoded_uses_rhs;
    logic accepted;
    logic counter_safe;

    assign accepted = instruction_valid && ready;
    assign counter_safe = pc <= 32'hffff_fffb &&
                          instruction_count != 32'hffff_ffff;

    c256_masked_core dut (
        .clk_i(clk), .rst_ni(rst_n), .secure_wipe_i(1'b0),
        .instruction_valid_i(instruction_valid),
        .instruction_i(instruction), .instruction_ready_o(ready),
        .retire_o(retire),
        .provision_valid_i(1'b0), .provision_ready_o(),
        .provision_addr_i(5'b0), .provision_share0_i(256'b0),
        .provision_share1_i(256'b0),
        .random_valid_i(random_valid), .random_ready_o(random_ready),
        .random_i(random),
        .halted_o(halted), .fault_o(fault),
        .wipe_busy_o(wipe_busy), .wipe_done_o(wipe_done),
        .pc_o(pc), .instruction_count_o(instruction_count),
        .formal_pending_o(pending),
        .formal_and_issue_eligible_o(and_issue_eligible)
    );

    c256_masked_decode specification_decode (
        .instruction_i(instruction), .opcode_o(decoded_opcode),
        .rd_o(decoded_rd), .rs1_o(decoded_rs1), .rs2_o(decoded_rs2),
        .imm_o(decoded_imm), .legal_o(decoded_legal),
        .uses_lhs_o(decoded_uses_lhs), .uses_rhs_o(decoded_uses_rhs)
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
        assert(ready == (!pending && rst_n && !halted && !fault &&
                         (!and_issue_eligible || random_valid)));
        assert(random_ready ==
               (rst_n && !pending && !halted && !fault &&
                and_issue_eligible));

        if (past_valid && rst_n && $past(rst_n) && clk && !$past(clk)) begin
            if ($past(halted || fault)) begin
                assert($stable(halted));
                assert($stable(fault));
                assert($stable(pc));
                assert($stable(instruction_count));
                assert(!retire);
                assert(!pending);
            end else if ($past(pending)) begin
                assert(retire);
                assert(!fault);
                assert(!halted);
                assert(!pending);
                assert(pc == $past(pc) + 4);
                assert(instruction_count == $past(instruction_count) + 1);
            end else if ($past(accepted)) begin
                if (!$past(decoded_legal) || !$past(counter_safe)) begin
                    assert(fault);
                    assert(!halted);
                    assert(!retire);
                    assert(!pending);
                    assert($stable(pc));
                    assert($stable(instruction_count));
                end else if ($past(decoded_opcode) == 6'h02) begin
                    assert(!fault);
                    assert(!halted);
                    assert(!retire);
                    assert(pending);
                    assert($stable(pc));
                    assert($stable(instruction_count));
                end else begin
                    assert(!fault);
                    assert(retire);
                    assert(!pending);
                    assert(pc == $past(pc) + 4);
                    assert(instruction_count == $past(instruction_count) + 1);
                    assert(halted == ($past(decoded_opcode) == 6'h3f));
                end
            end else begin
                assert(!retire);
                assert($stable(pc));
                assert($stable(instruction_count));
                assert(!pending);
            end
        end
    end

    wire _unused = &{1'b0, decoded_rd, decoded_rs1, decoded_rs2, decoded_imm,
                     decoded_uses_lhs, decoded_uses_rhs, random};
endmodule
