module c256_wipe_control #(
    parameter integer ADDR_WIDTH = 5
) (
    input  logic       clk_i,
    input  logic       rst_ni,
    input  logic       start_i,
    output logic       busy_o,
    output logic       done_o,
    output logic       write_o,
    output logic [ADDR_WIDTH-1:0] write_addr_o
);
    localparam logic [ADDR_WIDTH-1:0] LAST_ADDR = {ADDR_WIDTH{1'b1}};
    logic [ADDR_WIDTH-1:0] index_q;

    assign write_o = busy_o || start_i;
    assign write_addr_o = busy_o ? index_q : '0;

    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            busy_o <= 1'b0;
            done_o <= 1'b0;
            index_q <= '0;
        end else begin
            done_o <= 1'b0;
            if (busy_o) begin
                if (index_q == LAST_ADDR) begin
                    busy_o <= 1'b0;
                    done_o <= 1'b1;
                    index_q <= '0;
                end else begin
                    index_q <= index_q + 1'b1;
                end
            end else if (start_i) begin
                busy_o <= 1'b1;
                index_q <= {{(ADDR_WIDTH - 1){1'b0}}, 1'b1};
            end
        end
    end
endmodule
