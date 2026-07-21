module c256_data_memory #(
    parameter integer ADDR_WIDTH = 8,
    parameter integer DEPTH = 1 << ADDR_WIDTH
) (
    input  logic         clk_i,
    input  logic         rst_ni,
    input  logic         request_i,
    input  logic         write_i,
    input  logic [ADDR_WIDTH-1:0] addr_i,
    input  logic [255:0] write_data_i,
    output logic         response_valid_o,
    output logic [255:0] response_data_o,
    output logic         response_error_o,
    input  logic         wipe_start_i,
    output logic         wipe_busy_o,
    output logic         wipe_done_o
`ifdef C256_VERIFICATION
    , input  logic [ADDR_WIDTH-1:0] verify_addr_i
    , output logic [255:0] verify_data_o
    , output logic [55:0]  verify_check_o
    , output logic         verify_initialized_o
`endif
`ifdef C256_FAULT_INJECTION
    , input logic         verify_corrupt_valid_i
    , input logic [ADDR_WIDTH-1:0] verify_corrupt_addr_i
    , input logic [8:0]   verify_corrupt_bit_i
`endif
);
    logic [255:0] memory_data [0:DEPTH-1];
    logic [55:0] memory_check [0:DEPTH-1];
    logic [DEPTH-1:0] initialized_q;
    logic [55:0] write_check;
    logic [55:0] response_check_q;
    logic response_initialized_q;
    logic response_was_write_q;
    logic response_integrity_error;
    logic wipe_write;
    logic [ADDR_WIDTH-1:0] wipe_write_addr;

    c256_wide_integrity_encode write_integrity (
        .data_i(write_data_i),
        .check_o(write_check)
    );

    c256_wide_integrity_check response_integrity (
        .data_i(response_data_o),
        .check_i(response_check_q),
        .error_o(response_integrity_error)
    );

    c256_wipe_control #(.ADDR_WIDTH(ADDR_WIDTH)) wipe_control (
        .clk_i(clk_i),
        .rst_ni(rst_ni),
        .start_i(wipe_start_i),
        .busy_o(wipe_busy_o),
        .done_o(wipe_done_o),
        .write_o(wipe_write),
        .write_addr_o(wipe_write_addr)
    );

    assign response_error_o = response_valid_o && !response_was_write_q &&
                              (!response_initialized_q ||
                               response_integrity_error);

`ifdef C256_VERIFICATION
    assign verify_data_o = memory_data[verify_addr_i];
    assign verify_check_o = memory_check[verify_addr_i];
    assign verify_initialized_o = initialized_q[verify_addr_i];
`endif

    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            initialized_q <= '0;
            response_valid_o <= 1'b0;
            response_data_o <= '0;
            response_check_q <= '0;
            response_initialized_q <= 1'b0;
            response_was_write_q <= 1'b0;
        end else begin
            response_valid_o <= request_i && !wipe_write;
            if (wipe_write) begin
                memory_data[wipe_write_addr] <= '0;
                memory_check[wipe_write_addr] <= '0;
                initialized_q[wipe_write_addr] <= 1'b0;
`ifdef C256_FAULT_INJECTION
            end else if (verify_corrupt_valid_i) begin
                if (verify_corrupt_bit_i < 9'd256) begin
                    memory_data[verify_corrupt_addr_i][verify_corrupt_bit_i[7:0]] <=
                        ~memory_data[verify_corrupt_addr_i][verify_corrupt_bit_i[7:0]];
                end else if (verify_corrupt_bit_i < 9'd312) begin
                    memory_check[verify_corrupt_addr_i][verify_corrupt_bit_i[5:0]] <=
                        ~memory_check[verify_corrupt_addr_i][verify_corrupt_bit_i[5:0]];
                end
`endif
            end else if (request_i) begin
                response_was_write_q <= write_i;
                if (write_i) begin
                    memory_data[addr_i] <= write_data_i;
                    memory_check[addr_i] <= write_check;
                    initialized_q[addr_i] <= 1'b1;
                    response_data_o <= '0;
                    response_check_q <= '0;
                    response_initialized_q <= 1'b1;
                end else begin
                    response_data_o <= memory_data[addr_i];
                    response_check_q <= memory_check[addr_i];
                    response_initialized_q <= initialized_q[addr_i];
                end
            end
        end
    end
endmodule
