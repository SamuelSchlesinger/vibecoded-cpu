module c256_program_memory (
    input  logic        clk_i,
    input  logic        rst_ni,
    input  logic        write_i,
    input  logic [7:0]  write_addr_i,
    input  logic [31:0] write_data_i,
    input  logic        read_i,
    input  logic [7:0]  read_addr_i,
    output logic        read_valid_o,
    output logic [31:0] read_data_o,
    output logic        read_error_o
`ifdef C256_FAULT_INJECTION
    , input logic        verify_corrupt_valid_i
    , input logic [7:0]  verify_corrupt_addr_i
    , input logic [5:0]  verify_corrupt_bit_i
`endif
);
    logic [31:0] memory_data [0:255];
    logic [6:0] memory_check [0:255];
    logic [255:0] initialized_q;
    logic [6:0] write_check;
    logic [6:0] read_check_q;
    logic read_initialized_q;
    logic [6:0] read_syndrome;
    logic read_integrity_error;

    c256_integrity write_integrity (
        .data_i(write_data_i),
        .check_o(write_check)
    );

    c256_integrity_check read_integrity (
        .data_i(read_data_o),
        .check_i(read_check_q),
        .syndrome_o(read_syndrome),
        .error_o(read_integrity_error)
    );

    assign read_error_o = read_valid_o &&
                          (!read_initialized_q || read_integrity_error);

    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            initialized_q <= '0;
            read_valid_o <= 1'b0;
            read_data_o <= '0;
            read_check_q <= '0;
            read_initialized_q <= 1'b0;
        end else begin
            read_valid_o <= read_i;
            if (read_i) begin
                read_data_o <= memory_data[read_addr_i];
                read_check_q <= memory_check[read_addr_i];
                read_initialized_q <= initialized_q[read_addr_i];
            end

`ifdef C256_FAULT_INJECTION
            if (verify_corrupt_valid_i) begin
                if (verify_corrupt_bit_i < 6'd32) begin
                    memory_data[verify_corrupt_addr_i][verify_corrupt_bit_i[4:0]] <=
                        ~memory_data[verify_corrupt_addr_i][verify_corrupt_bit_i[4:0]];
                end else if (verify_corrupt_bit_i < 6'd39) begin
                    memory_check[verify_corrupt_addr_i][verify_corrupt_bit_i[2:0]] <=
                        ~memory_check[verify_corrupt_addr_i][verify_corrupt_bit_i[2:0]];
                end
            end else begin
`endif
            if (write_i) begin
                memory_data[write_addr_i] <= write_data_i;
                memory_check[write_addr_i] <= write_check;
                initialized_q[write_addr_i] <= 1'b1;
            end
`ifdef C256_FAULT_INJECTION
            end
`endif
        end
    end

    wire _unused = &{1'b0, read_syndrome};
endmodule
