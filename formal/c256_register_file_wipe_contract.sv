// Wipe-control contract used only by the masked-register-file composition
// proof. Data-path behavior is proved by the arbitrary-slot harness and the
// concrete register-file synthesis-equivalence gate.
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
);
    logic controller_done;
    logic controller_write;
    logic [4:0] controller_write_addr;

    wire _unused = &{1'b0, lhs_addr_i, rhs_addr_i, write_i, write_addr_i,
                     write_data_i
`ifdef C256_VERIFICATION
                     , verify_register_addr_i
`endif
    };

    assign lhs_data_o = '0;
    assign rhs_data_o = '0;
    assign lhs_integrity_error_o = 1'b0;
    assign rhs_integrity_error_o = 1'b0;
`ifdef C256_VERIFICATION
    assign verify_register_data_o = '0;
    assign verify_register_check_o = '0;
    assign verify_wipe_write_o = controller_write;
    assign verify_wipe_write_addr_o = controller_write_addr;
`endif

`ifdef C256_FORMAL_MUTATION
    assign wipe_done_o = controller_done || (wipe_busy_o && write_data_i[0]);
`else
    assign wipe_done_o = controller_done;
`endif

    c256_wipe_control wipe_control (
        .clk_i(clk_i),
        .rst_ni(rst_ni),
        .start_i(wipe_start_i),
        .busy_o(wipe_busy_o),
        .done_o(controller_done),
        .write_o(controller_write),
        .write_addr_o(controller_write_addr)
    );
endmodule
