module c256_exec_formal;
    (* anyconst *) logic [5:0]   opcode;
    (* anyconst *) logic [255:0] lhs;
    (* anyconst *) logic [255:0] rhs;
    (* anyconst *) logic [7:0]   imm;
    (* anyconst *) logic         carry_in;
    (* anyconst *) logic         borrow_in;

    logic [255:0] result;
    logic carry_out;
    logic borrow_out;
    logic zero;
    logic legal;
    logic write_rd;
    logic halt;
    logic [256:0] extended;
    logic [511:0] doubled;
    logic [511:0] shifted_left;
    logic [511:0] shifted_right;

    c256_exec dut (
        .opcode_i(opcode), .lhs_i(lhs), .rhs_i(rhs), .imm_i(imm),
        .carry_i(carry_in), .borrow_i(borrow_in), .result_o(result),
        .carry_o(carry_out), .borrow_o(borrow_out), .zero_o(zero),
        .legal_o(legal), .write_o(write_rd), .halt_o(halt)
    );

    always_comb begin
        extended = {1'b0, lhs} + {1'b0, rhs};
        doubled = {lhs, lhs};
        shifted_left = doubled << imm;
        shifted_right = doubled >> imm;
        assert(zero == (result == 256'b0));
        case (opcode)
            6'h00: assert(legal && !write_rd && !halt && result == 0 &&
                           !carry_out && !borrow_out);
            6'h01: assert(legal && write_rd && !halt && result == (lhs ^ rhs) &&
                           !carry_out && !borrow_out);
            6'h02: assert(legal && write_rd && !halt && result == (lhs & rhs) &&
                           !carry_out && !borrow_out);
            6'h03: assert(legal && write_rd && !halt && result == (lhs | rhs) &&
                           !carry_out && !borrow_out);
            6'h04: assert(legal && write_rd && !halt && result == ~lhs &&
                           !carry_out && !borrow_out);
            6'h05: assert(legal && write_rd && !halt && result == {{248{1'b0}}, imm} &&
                           !carry_out && !borrow_out);
            6'h08: assert(legal && write_rd && !halt && {carry_out, result} == extended &&
                           !borrow_out);
            6'h09: assert(legal && write_rd && !halt && {carry_out, result} == extended + carry_in &&
                           !borrow_out);
            6'h0a: assert(legal && write_rd && !halt && result == lhs - rhs &&
                           borrow_out == (lhs < rhs) && !carry_out);
            6'h0b: assert(legal && write_rd && !halt && result == lhs - rhs - borrow_in &&
                           borrow_out == ({1'b0, lhs} < ({1'b0, rhs} + borrow_in)) && !carry_out);
            6'h10: assert(legal && write_rd && !halt && result == shifted_left[511:256] &&
                           !carry_out && !borrow_out);
            6'h11: assert(legal && write_rd && !halt && result == shifted_right[255:0] &&
                           !carry_out && !borrow_out);
            6'h12, 6'h13: assert(legal && !write_rd && !halt && result == 0 &&
                                  !carry_out && !borrow_out);
            6'h3f: assert(legal && !write_rd && halt && result == 0 &&
                           !carry_out && !borrow_out);
            default: assert(!legal && !write_rd && !halt && result == 0 &&
                            !carry_out && !borrow_out);
        endcase
    end
endmodule
