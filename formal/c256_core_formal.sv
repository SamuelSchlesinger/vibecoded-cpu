module c256_core_formal;
    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic [3:0] formal_step = 4'b0;
    logic past_valid = 1'b0;
    (* anyseq *) logic instruction_valid;
    (* anyseq *) logic [31:0] instruction;
    (* anyconst *) logic [4:0] observed_register;

    logic ready;
    logic retire;
    logic halted;
    logic fault;
    logic [31:0] pc;
    logic [31:0] instruction_count;
    logic [255:0] register_data;
    logic [55:0] register_check;
    logic carry;
    logic borrow;
    logic zero;
    logic [5:0] decoded_opcode;
    logic [4:0] decoded_rd;
    logic [4:0] decoded_rs1;
    logic [4:0] decoded_rs2;
    logic [7:0] decoded_imm;
    logic decoded_legal;

    c256_core dut (
        .clk_i(clk), .rst_ni(rst_n),
        .instruction_valid_i(instruction_valid), .instruction_i(instruction),
        .instruction_ready_o(ready), .retire_o(retire), .halted_o(halted),
        .fault_o(fault), .pc_o(pc), .instruction_count_o(instruction_count),
        .verify_register_addr_i(observed_register),
        .verify_register_data_o(register_data), .verify_register_check_o(register_check),
        .verify_carry_o(carry),
        .verify_borrow_o(borrow), .verify_zero_o(zero)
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
        assert(ready == (rst_n && !halted && !fault));

        if (past_valid && rst_n && $past(rst_n) && clk && !$past(clk)) begin
            if ($past(halted || fault)) begin
                assert($stable(halted));
                assert($stable(fault));
                assert($stable(pc));
                assert($stable(instruction_count));
                assert($stable(register_data));
                assert($stable(register_check));
                assert($stable(carry));
                assert($stable(borrow));
                assert($stable(zero));
                assert(!retire);
            end else if ($past(instruction_valid && ready)) begin
                if (!$past(decoded_legal)) begin
                    assert(fault);
                    assert(!halted);
                    assert(!retire);
                    assert($stable(pc));
                    assert($stable(instruction_count));
                    assert($stable(register_data));
                    assert($stable(register_check));
                    assert($stable(carry));
                    assert($stable(borrow));
                    assert($stable(zero));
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
                assert($stable(register_data));
                assert($stable(register_check));
                assert($stable(carry));
                assert($stable(borrow));
                assert($stable(zero));
            end
        end
    end
endmodule
