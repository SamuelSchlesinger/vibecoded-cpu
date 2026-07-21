module c256_register_file_write_logic_formal;
    (* anyconst *) logic write;
    (* anyconst *) logic [4:0] write_addr;
    (* anyconst *) logic [255:0] write_data;
    (* anyconst *) logic wipe_write;
    (* anyconst *) logic [4:0] wipe_write_addr;

    logic [31:0] register_write_enable;
    logic [255:0] effective_write_data;
    logic [55:0] effective_write_check;
    logic [55:0] expected_write_check;
    integer register_index;

    c256_register_file_write_logic dut (
        .write_i(write),
        .write_addr_i(write_addr),
        .write_data_i(write_data),
        .wipe_write_i(wipe_write),
        .wipe_write_addr_i(wipe_write_addr),
        .register_write_enable_o(register_write_enable),
        .effective_write_data_o(effective_write_data),
        .effective_write_check_o(effective_write_check)
    );

    c256_wide_integrity_encode expected_integrity (
        .data_i(write_data),
        .check_o(expected_write_check)
    );

    always_comb begin
        for (register_index = 0; register_index < 32;
             register_index = register_index + 1) begin
            assert(register_write_enable[register_index] ==
                   ((wipe_write || write) &&
                    (wipe_write ? wipe_write_addr : write_addr) ==
                        register_index[4:0]));
        end

        if (wipe_write) begin
            assert(effective_write_data == '0);
            assert(effective_write_check == '0);
        end else begin
            assert(effective_write_data == write_data);
            assert(effective_write_check == expected_write_check);
        end
    end
endmodule
