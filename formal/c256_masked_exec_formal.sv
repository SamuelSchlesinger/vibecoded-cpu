module c256_masked_exec_formal;
    (* anyconst *) logic [5:0] opcode;
    (* anyconst *) logic [255:0] lhs_share0;
    (* anyconst *) logic [255:0] lhs_share1;
    (* anyconst *) logic [255:0] rhs_share0;
    (* anyconst *) logic [255:0] rhs_share1;
    (* anyconst *) logic [7:0] imm;
    logic [255:0] result_share0;
    logic [255:0] result_share1;
    logic legal;
    logic write;
    logic halt;
    logic entropy;
    logic [255:0] lhs;
    logic [255:0] rhs;
    logic [255:0] result;
    logic [511:0] doubled;
    logic [511:0] shifted_left;
    logic [511:0] shifted_right;

    c256_masked_exec dut (
        .opcode_i(opcode),
        .lhs_share0_i(lhs_share0), .lhs_share1_i(lhs_share1),
        .rhs_share0_i(rhs_share0), .rhs_share1_i(rhs_share1),
        .imm_i(imm),
        .result_share0_o(result_share0), .result_share1_o(result_share1),
        .legal_o(legal), .write_o(write), .halt_o(halt),
        .requires_entropy_o(entropy)
    );

    always_comb begin
        lhs = lhs_share0 ^ lhs_share1;
        rhs = rhs_share0 ^ rhs_share1;
        result = result_share0 ^ result_share1;
        doubled = {lhs, lhs};
        shifted_left = doubled << imm;
        shifted_right = doubled >> imm;
        case (opcode)
            6'h00:
                assert(legal && !write && !halt && !entropy && result == 0);
            6'h01:
                assert(legal && write && !halt && !entropy &&
                       result == (lhs ^ rhs));
            6'h02:
                assert(legal && !write && !halt && entropy && result == 0);
            6'h04:
                assert(legal && write && !halt && !entropy && result == ~lhs);
            6'h10:
                assert(legal && write && !halt && !entropy &&
                       result == shifted_left[511:256]);
            6'h11:
                assert(legal && write && !halt && !entropy &&
                       result == shifted_right[255:0]);
            6'h3f:
                assert(legal && !write && halt && !entropy && result == 0);
            default:
                assert(!legal && !write && !halt && !entropy && result == 0);
        endcase
    end
endmodule
