// Formal abstraction of c256_exec for sequential-core proofs.
//
// formal/c256_exec_formal.sv exhaustively proves that the concrete execution
// unit has this control contract and separately proves its result semantics.
// Keeping the 256-bit result symbolic here prevents the sequential solver from
// repeatedly expanding the already-proved datapath across every time step.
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
    (* anyseq *) logic [255:0] symbolic_result;
    (* anyseq *) logic symbolic_carry;
    (* anyseq *) logic symbolic_borrow;

    // Data inputs are intentionally unused by this compositional contract.
    // Their concrete behavior is covered by c256_exec_formal.
    wire _unused = &{1'b0, lhs_i, rhs_i, imm_i, carry_i, borrow_i};

    always_comb begin
        result_o = symbolic_result;
        carry_o = symbolic_carry;
        borrow_o = symbolic_borrow;
        legal_o = 1'b1;
        write_o = 1'b1;
        halt_o = 1'b0;

        case (opcode_i)
            6'h00: begin
                result_o = '0;
                carry_o = 1'b0;
                borrow_o = 1'b0;
                write_o = 1'b0;
            end
            6'h01, 6'h02, 6'h03, 6'h04, 6'h05,
            6'h08, 6'h09, 6'h0a, 6'h0b, 6'h10, 6'h11: begin
            end
            6'h12, 6'h13: begin
                result_o = '0;
                carry_o = 1'b0;
                borrow_o = 1'b0;
                write_o = 1'b0;
            end
            6'h3f: begin
                result_o = '0;
                carry_o = 1'b0;
                borrow_o = 1'b0;
                write_o = 1'b0;
                halt_o = 1'b1;
            end
            default: begin
                result_o = '0;
                carry_o = 1'b0;
                borrow_o = 1'b0;
                legal_o = 1'b0;
                write_o = 1'b0;
            end
        endcase
    end

    assign zero_o = result_o == '0;
endmodule
