module c256_masked_and_comb_formal;
    (* anyseq *) logic [255:0] a_share0;
    (* anyseq *) logic [255:0] a_share1;
    (* anyseq *) logic [255:0] b_share0;
    (* anyseq *) logic [255:0] b_share1;
    (* anyseq *) logic [255:0] random;
    logic [255:0] result_share0;
    logic [255:0] result_share1;

    c256_masked_and_comb dut (
        .a_share0_i(a_share0),
        .a_share1_i(a_share1),
        .b_share0_i(b_share0),
        .b_share1_i(b_share1),
        .random_i(random),
        .result_share0_o(result_share0),
        .result_share1_o(result_share1)
    );

    always_comb begin
        assert((result_share0 ^ result_share1) ==
               ((a_share0 ^ a_share1) & (b_share0 ^ b_share1)));
        assert(result_share0 == ((a_share0 & b_share0) ^ random));
        assert(result_share1 == (random ^ (a_share0 & b_share1) ^
                                 (a_share1 & b_share0) ^
                                 (a_share1 & b_share1)));
    end
endmodule
