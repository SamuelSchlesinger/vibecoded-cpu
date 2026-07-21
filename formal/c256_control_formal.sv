module c256_control_formal;
    (* anyconst *) logic active;
    (* anyconst *) logic instruction_valid;
    (* anyconst *) logic decode_legal;
    (* anyconst *) logic exec_legal;
    (* anyconst *) logic exec_write;
    (* anyconst *) logic exec_halt;
    (* anyconst *) logic lhs_integrity_error;
    (* anyconst *) logic rhs_integrity_error;
    (* anyconst *) logic halted_q;
    (* anyconst *) logic fault_q;
    (* anyconst *) logic [31:0] pc_q;
    (* anyconst *) logic [31:0] instruction_count_q;

    logic ready;
    logic retire_d;
    logic halted_d;
    logic fault_d;
    logic [31:0] pc_d;
    logic [31:0] instruction_count_d;
    logic register_write;
    logic accepted;
    logic accepted_fault;

    c256_control dut (
        .active_i(active),
        .instruction_valid_i(instruction_valid),
        .decode_legal_i(decode_legal),
        .exec_legal_i(exec_legal),
        .exec_write_i(exec_write),
        .exec_halt_i(exec_halt),
        .lhs_integrity_error_i(lhs_integrity_error),
        .rhs_integrity_error_i(rhs_integrity_error),
        .halted_q_i(halted_q),
        .fault_q_i(fault_q),
        .pc_q_i(pc_q),
        .instruction_count_q_i(instruction_count_q),
        .instruction_ready_o(ready),
        .retire_d_o(retire_d),
        .halted_d_o(halted_d),
        .fault_d_o(fault_d),
        .pc_d_o(pc_d),
        .instruction_count_d_o(instruction_count_d),
        .register_write_o(register_write)
    );

    always_comb begin
        accepted = active && instruction_valid && !halted_q && !fault_q;
        accepted_fault = !decode_legal || !exec_legal ||
                         pc_q > 32'hffff_fffb ||
                         instruction_count_q == 32'hffff_ffff ||
                         lhs_integrity_error || rhs_integrity_error;

        assert(ready == (active && !halted_q && !fault_q));

        if (!accepted) begin
            assert(!retire_d);
            assert(halted_d == halted_q);
            assert(fault_d == fault_q);
            assert(pc_d == pc_q);
            assert(instruction_count_d == instruction_count_q);
            assert(!register_write);
        end else if (accepted_fault) begin
            assert(!retire_d);
            assert(!halted_d);
            assert(fault_d);
            assert(pc_d == pc_q);
            assert(instruction_count_d == instruction_count_q);
            assert(!register_write);
        end else begin
            assert(retire_d);
            assert(halted_d == exec_halt);
            assert(!fault_d);
            assert(pc_d == pc_q + 32'd4);
            assert(instruction_count_d == instruction_count_q + 32'd1);
            assert(register_write == exec_write);
        end

        if (halted_q || fault_q) begin
            assert(!ready);
            assert(!retire_d);
            assert(halted_d == halted_q);
            assert(fault_d == fault_q);
            assert(pc_d == pc_q);
            assert(instruction_count_d == instruction_count_q);
            assert(!register_write);
        end
    end
endmodule
