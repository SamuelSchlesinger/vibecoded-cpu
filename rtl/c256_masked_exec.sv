module c256_masked_exec (
    input  logic [5:0]   opcode_i,
    input  logic [255:0] lhs_share0_i,
    input  logic [255:0] lhs_share1_i,
    input  logic [255:0] rhs_share0_i,
    input  logic [255:0] rhs_share1_i,
    input  logic [7:0]   imm_i,
    output logic [255:0] result_share0_o,
    output logic [255:0] result_share1_o,
    output logic         legal_o,
    output logic         write_o,
    output logic         halt_o,
    output logic         requires_entropy_o
);
    logic [511:0] share0_double;
    logic [511:0] share1_double;
    logic [511:0] share0_shifted;
    logic [511:0] share1_shifted;

    always_comb begin
        result_share0_o = '0;
        result_share1_o = '0;
        legal_o = 1'b1;
        write_o = 1'b1;
        halt_o = 1'b0;
        requires_entropy_o = 1'b0;
        share0_double = {lhs_share0_i, lhs_share0_i};
        share1_double = {lhs_share1_i, lhs_share1_i};
        share0_shifted = '0;
        share1_shifted = '0;

        unique case (opcode_i)
            6'h00: write_o = 1'b0;
            6'h01: begin
                result_share0_o = lhs_share0_i ^ rhs_share0_i;
                result_share1_o = lhs_share1_i ^ rhs_share1_i;
            end
            6'h02: begin
                write_o = 1'b0;
                requires_entropy_o = 1'b1;
            end
            6'h04: begin
                result_share0_o = ~lhs_share0_i;
                result_share1_o = lhs_share1_i;
            end
            6'h10: begin
                share0_shifted = share0_double << imm_i;
                share1_shifted = share1_double << imm_i;
                result_share0_o = share0_shifted[511:256];
                result_share1_o = share1_shifted[511:256];
            end
            6'h11: begin
                share0_shifted = share0_double >> imm_i;
                share1_shifted = share1_double >> imm_i;
                result_share0_o = share0_shifted[255:0];
                result_share1_o = share1_shifted[255:0];
            end
            6'h3f: begin
                write_o = 1'b0;
                halt_o = 1'b1;
            end
            default: begin
                legal_o = 1'b0;
                write_o = 1'b0;
            end
        endcase
    end
endmodule
