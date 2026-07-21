module c256_masked_register_file (
    input  logic         clk_i,
    input  logic         rst_ni,
    input  logic [4:0]   lhs_addr_i,
    input  logic [4:0]   rhs_addr_i,
    output logic [255:0] lhs_share0_o,
    output logic [255:0] lhs_share1_o,
    output logic [255:0] rhs_share0_o,
    output logic [255:0] rhs_share1_o,
    output logic         lhs_integrity_error_o,
    output logic         rhs_integrity_error_o,
    input  logic         write_i,
    input  logic [4:0]   write_addr_i,
    input  logic [255:0] write_share0_i,
    input  logic [255:0] write_share1_i,
    input  logic         wipe_start_i,
    output logic         wipe_busy_o,
    output logic         wipe_done_o
`ifdef C256_VERIFICATION
    , input  logic [4:0]   verify_register_addr_i
    , output logic [255:0] verify_share0_data_o
    , output logic [55:0]  verify_share0_check_o
    , output logic [255:0] verify_share1_data_o
    , output logic [55:0]  verify_share1_check_o
    , output logic         verify_share0_wipe_busy_o
    , output logic         verify_share0_wipe_done_o
    , output logic         verify_share1_wipe_busy_o
    , output logic         verify_share1_wipe_done_o
    , output logic         verify_share0_wipe_write_o
    , output logic [4:0]   verify_share0_wipe_write_addr_o
    , output logic         verify_share1_wipe_write_o
    , output logic [4:0]   verify_share1_wipe_write_addr_o
`endif
`ifdef C256_FAULT_INJECTION
    , input logic         verify_corrupt_valid_i
    , input logic         verify_corrupt_share_i
    , input logic [4:0]   verify_corrupt_register_i
    , input logic [8:0]   verify_corrupt_bit_i
`endif
);
    logic share0_lhs_error;
    logic share0_rhs_error;
    logic share1_lhs_error;
    logic share1_rhs_error;
    logic share0_wipe_busy;
    logic share0_wipe_done;
    logic share1_wipe_busy;
    logic share1_wipe_done;
`ifdef C256_VERIFICATION
    logic share0_wipe_write;
    logic [4:0] share0_wipe_write_addr;
    logic share1_wipe_write;
    logic [4:0] share1_wipe_write_addr;
`endif

    assign lhs_integrity_error_o = share0_lhs_error || share1_lhs_error;
    assign rhs_integrity_error_o = share0_rhs_error || share1_rhs_error;
    assign wipe_busy_o = share0_wipe_busy || share1_wipe_busy;
    assign wipe_done_o = share0_wipe_done && share1_wipe_done;

`ifdef C256_VERIFICATION
    assign verify_share0_wipe_busy_o = share0_wipe_busy;
    assign verify_share0_wipe_done_o = share0_wipe_done;
    assign verify_share1_wipe_busy_o = share1_wipe_busy;
    assign verify_share1_wipe_done_o = share1_wipe_done;
    assign verify_share0_wipe_write_o = share0_wipe_write;
    assign verify_share0_wipe_write_addr_o = share0_wipe_write_addr;
    assign verify_share1_wipe_write_o = share1_wipe_write;
    assign verify_share1_wipe_write_addr_o = share1_wipe_write_addr;
`endif

    // These named hierarchy boundaries are the logical anchors for later
    // share-specific synthesis and placement constraints. They are not by
    // themselves a physical-separation guarantee.
    (* keep_hierarchy = "yes" *) c256_register_file share0_bank (
        .clk_i(clk_i),
        .rst_ni(rst_ni),
        .lhs_addr_i(lhs_addr_i),
        .rhs_addr_i(rhs_addr_i),
        .lhs_data_o(lhs_share0_o),
        .rhs_data_o(rhs_share0_o),
        .lhs_integrity_error_o(share0_lhs_error),
        .rhs_integrity_error_o(share0_rhs_error),
        .write_i(write_i),
        .write_addr_i(write_addr_i),
        .write_data_i(write_share0_i),
        .wipe_start_i(wipe_start_i),
        .wipe_busy_o(share0_wipe_busy),
        .wipe_done_o(share0_wipe_done)
`ifdef C256_VERIFICATION
        , .verify_register_addr_i(verify_register_addr_i)
        , .verify_register_data_o(verify_share0_data_o)
        , .verify_register_check_o(verify_share0_check_o)
        , .verify_wipe_write_o(share0_wipe_write)
        , .verify_wipe_write_addr_o(share0_wipe_write_addr)
`endif
`ifdef C256_FAULT_INJECTION
        , .verify_corrupt_valid_i(
            verify_corrupt_valid_i && !verify_corrupt_share_i
        )
        , .verify_corrupt_register_i(verify_corrupt_register_i)
        , .verify_corrupt_bit_i(verify_corrupt_bit_i)
`endif
    );

    (* keep_hierarchy = "yes" *) c256_register_file share1_bank (
        .clk_i(clk_i),
        .rst_ni(rst_ni),
        .lhs_addr_i(lhs_addr_i),
        .rhs_addr_i(rhs_addr_i),
        .lhs_data_o(lhs_share1_o),
        .rhs_data_o(rhs_share1_o),
        .lhs_integrity_error_o(share1_lhs_error),
        .rhs_integrity_error_o(share1_rhs_error),
        .write_i(write_i),
        .write_addr_i(write_addr_i),
        .write_data_i(write_share1_i),
        .wipe_start_i(wipe_start_i),
        .wipe_busy_o(share1_wipe_busy),
        .wipe_done_o(share1_wipe_done)
`ifdef C256_VERIFICATION
        , .verify_register_addr_i(verify_register_addr_i)
        , .verify_register_data_o(verify_share1_data_o)
        , .verify_register_check_o(verify_share1_check_o)
        , .verify_wipe_write_o(share1_wipe_write)
        , .verify_wipe_write_addr_o(share1_wipe_write_addr)
`endif
`ifdef C256_FAULT_INJECTION
        , .verify_corrupt_valid_i(
            verify_corrupt_valid_i && verify_corrupt_share_i
        )
        , .verify_corrupt_register_i(verify_corrupt_register_i)
        , .verify_corrupt_bit_i(verify_corrupt_bit_i)
`endif
    );
endmodule
