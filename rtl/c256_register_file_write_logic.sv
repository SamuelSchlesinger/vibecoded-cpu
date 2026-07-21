module c256_register_file_write_logic (
    input  logic         write_i,
    input  logic [4:0]   write_addr_i,
    input  logic [255:0] write_data_i,
    input  logic         wipe_write_i,
    input  logic [4:0]   wipe_write_addr_i,
    output logic [31:0]  register_write_enable_o,
    output logic [255:0] effective_write_data_o,
    output logic [55:0]  effective_write_check_o
);
    logic [55:0] write_check;
    logic effective_write;
    logic [4:0] effective_write_addr;
    genvar register_index;

    c256_wide_integrity_encode write_integrity (
        .data_i(write_data_i),
        .check_o(write_check)
    );

    assign effective_write = wipe_write_i || write_i;
    assign effective_write_addr = wipe_write_i ? wipe_write_addr_i :
                                  write_addr_i;
    assign effective_write_data_o = wipe_write_i ? 256'b0 : write_data_i;
    assign effective_write_check_o = wipe_write_i ? 56'b0 : write_check;

    generate
        for (register_index = 0; register_index < 32;
             register_index = register_index + 1) begin : write_decode
            assign register_write_enable_o[register_index] =
                effective_write &&
                effective_write_addr == register_index[4:0];
        end
    endgenerate
endmodule
