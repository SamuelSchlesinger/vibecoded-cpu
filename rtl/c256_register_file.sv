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
    , output logic         verify_wipe_write_o
    , output logic [4:0]   verify_wipe_write_addr_o
`endif
`ifdef C256_FAULT_INJECTION
    , input logic         verify_corrupt_valid_i
    , input logic [4:0]   verify_corrupt_register_i
    , input logic [8:0]   verify_corrupt_bit_i
`endif
);
    logic [8191:0] register_data;
    logic [1791:0] register_check;
    logic [1023:0] register_data_lane [0:7];
    logic [55:0] lhs_check;
    logic [55:0] rhs_check;
    logic [31:0] register_write_enable;
    logic [255:0] effective_write_data;
    logic [55:0] effective_write_check;
    logic wipe_write;
    logic [4:0] wipe_write_addr;
    genvar lane_index;
    genvar pack_index;
    genvar storage_index;

    generate
        for (lane_index = 0; lane_index < 8;
             lane_index = lane_index + 1) begin : read_lanes
            for (pack_index = 0; pack_index < 32;
                 pack_index = pack_index + 1) begin : pack_registers
                assign register_data_lane[lane_index]
                    [pack_index * 32 +: 32] = register_data[
                        pack_index * 256 + lane_index * 32 +: 32
                    ];
            end

            (* keep_hierarchy = "yes" *) c256_register_file_select_data
                lhs_select (
                    .words_i(register_data_lane[lane_index]),
                    .addr_i(lhs_addr_i),
                    .word_o(lhs_data_o[lane_index * 32 +: 32])
                );

            (* keep_hierarchy = "yes" *) c256_register_file_select_data
                rhs_select (
                    .words_i(register_data_lane[lane_index]),
                    .addr_i(rhs_addr_i),
                    .word_o(rhs_data_o[lane_index * 32 +: 32])
                );
        end
    endgenerate

    (* keep_hierarchy = "yes" *) c256_register_file_select_check
        lhs_check_select (
            .words_i(register_check),
            .addr_i(lhs_addr_i),
            .word_o(lhs_check)
        );

    (* keep_hierarchy = "yes" *) c256_register_file_select_check
        rhs_check_select (
            .words_i(register_check),
            .addr_i(rhs_addr_i),
            .word_o(rhs_check)
        );

    (* keep_hierarchy = "yes" *) c256_wide_integrity_check lhs_integrity (
        .data_i(lhs_data_o),
        .check_i(lhs_check),
        .error_o(lhs_integrity_error_o)
    );

    (* keep_hierarchy = "yes" *) c256_wide_integrity_check rhs_integrity (
        .data_i(rhs_data_o),
        .check_i(rhs_check),
        .error_o(rhs_integrity_error_o)
    );

    (* keep_hierarchy = "yes" *) c256_register_file_write_logic write_logic (
        .write_i(write_i),
        .write_addr_i(write_addr_i),
        .write_data_i(write_data_i),
        .wipe_write_i(wipe_write),
        .wipe_write_addr_i(wipe_write_addr),
        .register_write_enable_o(register_write_enable),
        .effective_write_data_o(effective_write_data),
        .effective_write_check_o(effective_write_check)
    );

    (* keep_hierarchy = "yes" *) c256_wipe_control wipe_control (
        .clk_i(clk_i),
        .rst_ni(rst_ni),
        .start_i(wipe_start_i),
        .busy_o(wipe_busy_o),
        .done_o(wipe_done_o),
        .write_o(wipe_write),
        .write_addr_o(wipe_write_addr)
    );

`ifdef C256_VERIFICATION
    assign verify_wipe_write_o = wipe_write;
    assign verify_wipe_write_addr_o = wipe_write_addr;

    generate
        for (lane_index = 0; lane_index < 8;
             lane_index = lane_index + 1) begin : verify_lanes
            c256_register_file_select_data verify_select (
                .words_i(register_data_lane[lane_index]),
                .addr_i(verify_register_addr_i),
                .word_o(verify_register_data_o[lane_index * 32 +: 32])
            );
        end
    endgenerate

    c256_register_file_select_check verify_check_select (
        .words_i(register_check),
        .addr_i(verify_register_addr_i),
        .word_o(verify_register_check_o)
    );
`endif

    generate
        for (storage_index = 0; storage_index < 32;
             storage_index = storage_index + 1) begin : registers
            (* keep_hierarchy = "yes" *) c256_protected_register storage (
                .clk_i(clk_i),
                .rst_ni(rst_ni),
                .write_i(register_write_enable[storage_index]),
                .write_data_i(effective_write_data),
                .write_check_i(effective_write_check),
                .data_o(register_data[storage_index * 256 +: 256]),
                .check_o(register_check[storage_index * 56 +: 56])
`ifdef C256_FAULT_INJECTION
                , .verify_corrupt_valid_i(
                    verify_corrupt_valid_i &&
                    !wipe_write &&
                    verify_corrupt_register_i == storage_index[4:0]
                )
                , .verify_corrupt_bit_i(verify_corrupt_bit_i)
`endif
            );
        end
    endgenerate
endmodule
