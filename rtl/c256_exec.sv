module c256_exec (
    input  logic [5:0]   opcode_i,
    input  logic [255:0] lhs_i,
    input  logic [255:0] rhs_i,
    input  logic [7:0]   imm_i,
    input  logic         carry_i,
    input  logic         borrow_i,
    output logic [255:0] result_o,
    output logic         carry_o,
    output logic         borrow_o,
    output logic         zero_o,
    output logic         legal_o,
    output logic         write_o,
    output logic         halt_o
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

    logic [256:0] arithmetic_ext;
    logic [511:0] rotate_double;
    logic [511:0] rotate_shifted;

    always_comb begin
        result_o      = '0;
        carry_o       = 1'b0;
        borrow_o      = 1'b0;
        legal_o       = 1'b1;
        write_o       = 1'b1;
        halt_o        = 1'b0;
        arithmetic_ext = '0;
        rotate_double  = {lhs_i, lhs_i};
        rotate_shifted = '0;

        unique case (opcode_i)
            OP_NOP: begin
                write_o = 1'b0;
            end
            OP_WXOR: result_o = lhs_i ^ rhs_i;
            OP_WAND: result_o = lhs_i & rhs_i;
            OP_WOR:  result_o = lhs_i | rhs_i;
            OP_WNOT: result_o = ~lhs_i;
            OP_WLI:  result_o = {{248{1'b0}}, imm_i};
            OP_WADD: begin
                arithmetic_ext = {1'b0, lhs_i} + {1'b0, rhs_i};
                result_o = arithmetic_ext[255:0];
                carry_o = arithmetic_ext[256];
            end
            OP_WADDC: begin
                arithmetic_ext = {1'b0, lhs_i} + {1'b0, rhs_i} + carry_i;
                result_o = arithmetic_ext[255:0];
                carry_o = arithmetic_ext[256];
            end
            OP_WSUB: begin
                result_o = lhs_i - rhs_i;
                borrow_o = lhs_i < rhs_i;
            end
            OP_WSUBB: begin
                result_o = lhs_i - rhs_i - borrow_i;
                borrow_o = {1'b0, lhs_i} < ({1'b0, rhs_i} + borrow_i);
            end
            OP_WROL: begin
                rotate_shifted = rotate_double << imm_i;
                result_o = rotate_shifted[511:256];
            end
            OP_WROR: begin
                rotate_shifted = rotate_double >> imm_i;
                result_o = rotate_shifted[255:0];
            end
            OP_WLD, OP_WST: begin
                write_o = 1'b0;
            end
            OP_HALT: begin
                write_o = 1'b0;
                halt_o = 1'b1;
            end
            default: begin
                legal_o = 1'b0;
                write_o = 1'b0;
            end
        endcase
    end

    assign zero_o = result_o == '0;
endmodule
