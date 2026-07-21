module c256_masked_decode (
    input  logic [31:0] instruction_i,
    output logic [5:0]  opcode_o,
    output logic [4:0]  rd_o,
    output logic [4:0]  rs1_o,
    output logic [4:0]  rs2_o,
    output logic [7:0]  imm_o,
    output logic        legal_o,
    output logic        uses_lhs_o,
    output logic        uses_rhs_o
);
    logic base_legal;
    logic supported;

    c256_decode canonical_decode (
        .instruction_i(instruction_i),
        .opcode_o(opcode_o),
        .rd_o(rd_o),
        .rs1_o(rs1_o),
        .rs2_o(rs2_o),
        .imm_o(imm_o),
        .legal_o(base_legal)
    );

    always_comb begin
        supported = 1'b1;
        uses_lhs_o = 1'b0;
        uses_rhs_o = 1'b0;
        unique case (opcode_o)
            6'h00, 6'h3f: begin
            end
            6'h01, 6'h02: begin
                uses_lhs_o = 1'b1;
                uses_rhs_o = 1'b1;
            end
            6'h04, 6'h10, 6'h11: begin
                uses_lhs_o = 1'b1;
            end
            default: supported = 1'b0;
        endcase
        legal_o = base_legal && supported;
    end
endmodule
