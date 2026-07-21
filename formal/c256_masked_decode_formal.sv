module c256_masked_decode_formal;
    (* anyconst *) logic [31:0] instruction;
    logic [5:0] opcode;
    logic [4:0] rd;
    logic [4:0] rs1;
    logic [4:0] rs2;
    logic [7:0] imm;
    logic legal;
    logic uses_lhs;
    logic uses_rhs;
    logic expected_legal;

    c256_masked_decode dut (
        .instruction_i(instruction),
        .opcode_o(opcode), .rd_o(rd), .rs1_o(rs1), .rs2_o(rs2),
        .imm_o(imm), .legal_o(legal),
        .uses_lhs_o(uses_lhs), .uses_rhs_o(uses_rhs)
    );

    always_comb begin
        expected_legal = instruction[10:8] == 3'b000;
        case (instruction[31:26])
            6'h00, 6'h3f:
                expected_legal = expected_legal && instruction[25:0] == 0;
            6'h01, 6'h02:
                expected_legal = expected_legal && instruction[10:0] == 0;
            6'h04:
                expected_legal = expected_legal && instruction[15:0] == 0;
            6'h10, 6'h11:
                expected_legal = expected_legal && instruction[15:8] == 0;
            default: expected_legal = 1'b0;
        endcase
        assert(opcode == instruction[31:26]);
        assert(rd == instruction[25:21]);
        assert(rs1 == instruction[20:16]);
        assert(rs2 == instruction[15:11]);
        assert(imm == instruction[7:0]);
        assert(legal == expected_legal);
        assert(uses_lhs == (opcode == 6'h01 || opcode == 6'h02 ||
                            opcode == 6'h04 || opcode == 6'h10 ||
                            opcode == 6'h11));
        assert(uses_rhs == (opcode == 6'h01 || opcode == 6'h02));
    end
endmodule
