// Timing/entropy contract for c256_masked_and in the masked-core proof. The
// concrete gadget's data equation and this transition relation are proved by
// c256_masked_and_{comb_,}formal.sv.
module c256_masked_and (
    input  logic         clk_i,
    input  logic         rst_ni,
    input  logic         wipe_i,
    input  logic         request_valid_i,
    output logic         request_ready_o,
    input  logic [255:0] a_share0_i,
    input  logic [255:0] a_share1_i,
    input  logic [255:0] b_share0_i,
    input  logic [255:0] b_share1_i,
    input  logic         random_valid_i,
    output logic         random_ready_o,
    input  logic [255:0] random_i,
    output logic         response_valid_o,
    output logic [255:0] result_share0_o,
    output logic [255:0] result_share1_o
);
    (* anyseq *) logic [255:0] symbolic_next_share0;
    (* anyseq *) logic [255:0] symbolic_next_share1;
    logic accept;

    wire _unused = &{1'b0, a_share0_i, a_share1_i, b_share0_i, b_share1_i,
                     random_i};
    assign request_ready_o = rst_ni && !wipe_i && random_valid_i;
    assign random_ready_o = rst_ni && !wipe_i && request_valid_i;
    assign accept = request_valid_i && request_ready_o;
    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            response_valid_o <= 1'b0;
            result_share0_o <= '0;
            result_share1_o <= '0;
        end else if (wipe_i) begin
            response_valid_o <= 1'b0;
            result_share0_o <= '0;
            result_share1_o <= '0;
        end else begin
            response_valid_o <= accept;
            if (accept) begin
                result_share0_o <= symbolic_next_share0;
                result_share1_o <= symbolic_next_share1;
            end
        end
    end
endmodule
