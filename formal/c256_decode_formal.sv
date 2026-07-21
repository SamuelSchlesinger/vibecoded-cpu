module c256_decode_formal;
    (* anyconst *) logic [31:0] instruction;
    logic [5:0] opcode;
    logic [4:0] rd;
    logic [4:0] rs1;
    logic [4:0] rs2;
    logic [7:0] imm;
    logic legal;
    logic expected_legal;

    c256_decode dut (
        .instruction_i(instruction), .opcode_o(opcode), .rd_o(rd),
        .rs1_o(rs1), .rs2_o(rs2), .imm_o(imm), .legal_o(legal)
    );

    always_comb begin
        expected_legal = instruction[10:8] == 3'b000;
        case (instruction[31:26])
            6'h00, 6'h3f: expected_legal = expected_legal && instruction[25:0] == 0;
            6'h04: expected_legal = expected_legal && instruction[15:0] == 0;
            6'h05: expected_legal = expected_legal && instruction[20:8] == 0;
            6'h10, 6'h11: expected_legal = expected_legal && instruction[15:8] == 0;
            6'h12: expected_legal = expected_legal && instruction[20:8] == 0;
            6'h13: expected_legal = expected_legal && instruction[25:21] == 0 &&
                                               instruction[15:8] == 0;
            6'h01, 6'h02, 6'h03, 6'h08, 6'h09, 6'h0a, 6'h0b:
                expected_legal = expected_legal && instruction[10:0] == 0;
            default: expected_legal = 1'b0;
        endcase
        assert(opcode == instruction[31:26]);
        assert(rd == instruction[25:21]);
        assert(rs1 == instruction[20:16]);
        assert(rs2 == instruction[15:11]);
        assert(imm == instruction[7:0]);
        assert(legal == expected_legal);
    end
endmodule
