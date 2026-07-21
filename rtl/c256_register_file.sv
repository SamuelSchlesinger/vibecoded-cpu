module c256_register_file (
    input  logic         clk_i,
    input  logic         rst_ni,
    input  logic [4:0]   lhs_addr_i,
    input  logic [4:0]   rhs_addr_i,
    output logic [255:0] lhs_data_o,
    output logic [255:0] rhs_data_o,
    output logic         lhs_integrity_error_o,
    output logic         rhs_integrity_error_o,
    input  logic         write_i,
    input  logic [4:0]   write_addr_i,
    input  logic [255:0] write_data_i,
    input  logic         wipe_start_i,
    output logic         wipe_busy_o,
    output logic         wipe_done_o
`ifdef C256_VERIFICATION
    , input  logic [4:0]   verify_register_addr_i
    , output logic [255:0] verify_register_data_o
    , output logic [55:0]  verify_register_check_o
`endif
`ifdef C256_FAULT_INJECTION
    , input logic         verify_corrupt_valid_i
    , input logic [4:0]   verify_corrupt_register_i
    , input logic [8:0]   verify_corrupt_bit_i
`endif
);
    logic [255:0] register_data [0:31];
    logic [55:0] register_checks [0:31];
    logic [55:0] write_check;
    logic wipe_write;
    logic [4:0] wipe_write_addr;
    logic effective_write;
    logic [4:0] effective_write_addr;
    logic [255:0] effective_write_data;
    logic [55:0] effective_write_check;
    genvar register_index;

    assign lhs_data_o = register_data[lhs_addr_i];
    assign rhs_data_o = register_data[rhs_addr_i];

    c256_wide_integrity_check lhs_integrity (
        .data_i(lhs_data_o),
        .check_i(register_checks[lhs_addr_i]),
        .error_o(lhs_integrity_error_o)
    );

    c256_wide_integrity_check rhs_integrity (
        .data_i(rhs_data_o),
        .check_i(register_checks[rhs_addr_i]),
        .error_o(rhs_integrity_error_o)
    );

    c256_wide_integrity_encode write_integrity (
        .data_i(write_data_i),
        .check_o(write_check)
    );

    c256_wipe_control wipe_control (
        .clk_i(clk_i),
        .rst_ni(rst_ni),
        .start_i(wipe_start_i),
        .busy_o(wipe_busy_o),
        .done_o(wipe_done_o),
        .write_o(wipe_write),
        .write_addr_o(wipe_write_addr)
    );

    assign effective_write = wipe_write || write_i;
    assign effective_write_addr = wipe_write ? wipe_write_addr : write_addr_i;
    assign effective_write_data = wipe_write ? 256'b0 : write_data_i;
    assign effective_write_check = wipe_write ? 56'b0 : write_check;

`ifdef C256_VERIFICATION
    assign verify_register_data_o = register_data[verify_register_addr_i];
    assign verify_register_check_o = register_checks[verify_register_addr_i];
`endif

    generate
        for (register_index = 0; register_index < 32; register_index = register_index + 1) begin : registers
            c256_protected_register storage (
                .clk_i(clk_i),
                .rst_ni(rst_ni),
                .write_i(
                    effective_write &&
                    effective_write_addr == register_index[4:0]
                ),
                .write_data_i(effective_write_data),
                .write_check_i(effective_write_check),
                .data_o(register_data[register_index]),
                .check_o(register_checks[register_index])
`ifdef C256_FAULT_INJECTION
                , .verify_corrupt_valid_i(
                    verify_corrupt_valid_i &&
                    !wipe_write &&
                    verify_corrupt_register_i == register_index[4:0]
                )
                , .verify_corrupt_bit_i(verify_corrupt_bit_i)
`endif
            );
        end
    endgenerate
endmodule
