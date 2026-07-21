module c256_decode (
    input  logic [31:0] instruction_i,
    output logic [5:0]  opcode_o,
    output logic [4:0]  rd_o,
    output logic [4:0]  rs1_o,
    output logic [4:0]  rs2_o,
    output logic [7:0]  imm_o,
    output logic        legal_o
);
    localparam logic [5:0] OP_NOP   = 6'h00;
    localparam logic [5:0] OP_WXOR  = 6'h01;
    localparam logic [5:0] OP_WAND  = 6'h02;
    localparam logic [5:0] OP_WOR   = 6'h03;
    localparam logic [5:0] OP_WNOT  = 6'h04;
    localparam logic [5:0] OP_WLI   = 6'h05;
    localparam logic [5:0] OP_WADD  = 6'h08;
    localparam logic [5:0] OP_WADDC = 6'h09;
    localparam logic [5:0] OP_WSUB  = 6'h0a;
    localparam logic [5:0] OP_WSUBB = 6'h0b;
    localparam logic [5:0] OP_WROL  = 6'h10;
    localparam logic [5:0] OP_WROR  = 6'h11;
    localparam logic [5:0] OP_WLD   = 6'h12;
    localparam logic [5:0] OP_WST   = 6'h13;
    localparam logic [5:0] OP_HALT  = 6'h3f;

    always_comb begin
        opcode_o = instruction_i[31:26];
        rd_o = instruction_i[25:21];
        rs1_o = instruction_i[20:16];
        rs2_o = instruction_i[15:11];
        imm_o = instruction_i[7:0];
        legal_o = instruction_i[10:8] == 3'b000;

        unique case (instruction_i[31:26])
            OP_NOP, OP_HALT:
                legal_o = legal_o && instruction_i[25:0] == 26'b0;
            OP_WNOT:
                legal_o = legal_o && instruction_i[15:0] == 16'b0;
            OP_WLI:
                legal_o = legal_o && instruction_i[20:8] == 13'b0;
            OP_WROL, OP_WROR:
                legal_o = legal_o && instruction_i[15:8] == 8'b0;
            OP_WLD:
                legal_o = legal_o && instruction_i[20:8] == 13'b0;
            OP_WST:
                legal_o = legal_o && instruction_i[25:21] == 5'b0 &&
                          instruction_i[15:8] == 8'b0;
            OP_WXOR, OP_WAND, OP_WOR, OP_WADD, OP_WADDC, OP_WSUB, OP_WSUBB:
                legal_o = legal_o && instruction_i[10:0] == 11'b0;
            default:
                legal_o = 1'b0;
        endcase
    end
endmodule
