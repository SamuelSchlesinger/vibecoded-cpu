module c256_masked_fpga_shell (
    input  logic        clk_i,
    input  logic        rst_ni,
    input  logic        secure_wipe_i,
    input  logic        instruction_valid_i,
    input  logic [31:0] instruction_i,
    output logic        instruction_ready_o,
    output logic        retire_o,
    input  logic        provision_start_valid_i,
    output logic        provision_start_ready_o,
    input  logic [4:0]  provision_addr_i,
    input  logic        provision_abort_i,
    input  logic        provision_byte_valid_i,
    output logic        provision_byte_ready_o,
    input  logic [7:0]  provision_share0_byte_i,
    input  logic [7:0]  provision_share1_byte_i,
    input  logic        random_byte_valid_i,
    output logic        random_byte_ready_o,
    input  logic [7:0]  random_byte_i,
    output logic        halted_o,
    output logic        fault_o,
    output logic        wipe_busy_o,
    output logic        wipe_done_o,
    output logic [31:0] pc_o,
    output logic [31:0] instruction_count_o
`ifdef C256_VERIFICATION
    , input  logic [4:0]   verify_register_addr_i
    , output logic [255:0] verify_share0_data_o
    , output logic [55:0]  verify_share0_check_o
    , output logic [255:0] verify_share1_data_o
    , output logic [55:0]  verify_share1_check_o
    , output logic         verify_provision_active_o
    , output logic [4:0]   verify_provision_addr_o
    , output logic [4:0]   verify_provision_byte_count_o
    , output logic         verify_provision_word_valid_o
    , output logic [255:0] verify_provision_share0_buffer_o
    , output logic [255:0] verify_provision_share1_buffer_o
    , output logic [4:0]   verify_random_byte_count_o
    , output logic         verify_random_word_valid_o
    , output logic [255:0] verify_random_buffer_o
`endif
`ifdef C256_FAULT_INJECTION
    , input logic         verify_corrupt_valid_i
    , input logic         verify_corrupt_share_i
    , input logic [4:0]   verify_corrupt_register_i
    , input logic [8:0]   verify_corrupt_bit_i
`endif
`ifdef FORMAL
    , output logic         formal_shell_clear_o
    , output logic         formal_provision_clear_o
    , output logic         formal_provision_active_o
    , output logic [4:0]   formal_provision_addr_o
    , output logic [4:0]   formal_provision_share0_count_o
    , output logic [4:0]   formal_provision_share1_count_o
    , output logic         formal_provision_share0_valid_o
    , output logic         formal_provision_share1_valid_o
    , output logic [255:0] formal_provision_share0_word_o
    , output logic [255:0] formal_provision_share1_word_o
    , output logic [4:0]   formal_random_count_o
    , output logic         formal_random_valid_o
    , output logic [255:0] formal_random_word_o
    , output logic         formal_core_instruction_valid_o
    , output logic         formal_core_provision_valid_o
    , output logic         formal_provision_start_accept_o
    , output logic         formal_provision_accept_o
`endif
);
    logic shell_clear;
    logic provision_clear;
    logic provision_active_q;
    logic provision_active_d;
    logic [4:0] provision_addr_q;
    logic [4:0] provision_addr_d;
    logic provision_byte_accept;
    logic provision_share0_byte_ready;
    logic provision_share1_byte_ready;
    logic provision_share0_word_valid;
    logic provision_share1_word_valid;
    logic [255:0] provision_share0_word;
    logic [255:0] provision_share1_word;
    logic provision_word_ready;
    logic random_word_valid;
    logic random_word_ready;
    logic [255:0] random_word;
    logic core_instruction_valid;
    logic core_instruction_ready;
    logic core_provision_valid;
    logic core_provision_ready;
    logic core_random_valid;
    logic core_random_ready;

    // These signals are intentionally observable only in verification/formal
    // builds. They remain connected in production builds so the operational
    // modules have one interface in every configuration.
    /* verilator lint_off UNUSEDSIGNAL */
    logic provision_start_accept;
    logic [4:0] provision_share0_byte_count;
    logic [4:0] provision_share1_byte_count;
    logic provision_accept;
    logic [4:0] random_byte_count;
    /* verilator lint_on UNUSEDSIGNAL */

    c256_masked_fpga_shell_control control (
        .rst_ni(rst_ni),
        .secure_wipe_i(secure_wipe_i),
        .instruction_valid_i(instruction_valid_i),
        .instruction_ready_o(instruction_ready_o),
        .provision_start_valid_i(provision_start_valid_i),
        .provision_start_ready_o(provision_start_ready_o),
        .provision_addr_i(provision_addr_i),
        .provision_abort_i(provision_abort_i),
        .provision_byte_valid_i(provision_byte_valid_i),
        .provision_byte_ready_o(provision_byte_ready_o),
        .random_word_valid_i(random_word_valid),
        .provision_share0_byte_ready_i(provision_share0_byte_ready),
        .provision_share1_byte_ready_i(provision_share1_byte_ready),
        .provision_share0_word_valid_i(provision_share0_word_valid),
        .provision_share1_word_valid_i(provision_share1_word_valid),
        .core_instruction_ready_i(core_instruction_ready),
        .core_provision_ready_i(core_provision_ready),
        .core_random_ready_i(core_random_ready),
        .halted_i(halted_o),
        .fault_i(fault_o),
        .wipe_busy_i(wipe_busy_o),
        .provision_active_q_i(provision_active_q),
        .provision_addr_q_i(provision_addr_q),
        .shell_clear_o(shell_clear),
        .provision_clear_o(provision_clear),
        .provision_start_accept_o(provision_start_accept),
        .provision_byte_accept_o(provision_byte_accept),
        .provision_word_ready_o(provision_word_ready),
        .provision_accept_o(provision_accept),
        .random_word_ready_o(random_word_ready),
        .core_instruction_valid_o(core_instruction_valid),
        .core_provision_valid_o(core_provision_valid),
        .core_random_valid_o(core_random_valid),
        .provision_active_d_o(provision_active_d),
        .provision_addr_d_o(provision_addr_d)
    );

    c256_masked_fpga_shell_state state (
        .clk_i(clk_i),
        .rst_ni(rst_ni),
        .provision_active_d_i(provision_active_d),
        .provision_active_q_o(provision_active_q),
        .provision_addr_d_i(provision_addr_d),
        .provision_addr_q_o(provision_addr_q)
    );

    c256_byte_assembler provision_share0_assembler (
        .clk_i(clk_i),
        .rst_ni(rst_ni),
        .clear_i(provision_clear),
        .byte_valid_i(provision_byte_accept),
        .byte_ready_o(provision_share0_byte_ready),
        .byte_i(provision_share0_byte_i),
        .word_valid_o(provision_share0_word_valid),
        .word_ready_i(provision_word_ready),
        .word_o(provision_share0_word),
        .byte_count_o(provision_share0_byte_count)
    );

    c256_byte_assembler provision_share1_assembler (
        .clk_i(clk_i),
        .rst_ni(rst_ni),
        .clear_i(provision_clear),
        .byte_valid_i(provision_byte_accept),
        .byte_ready_o(provision_share1_byte_ready),
        .byte_i(provision_share1_byte_i),
        .word_valid_o(provision_share1_word_valid),
        .word_ready_i(provision_word_ready),
        .word_o(provision_share1_word),
        .byte_count_o(provision_share1_byte_count)
    );

    c256_byte_assembler random_assembler (
        .clk_i(clk_i),
        .rst_ni(rst_ni),
        .clear_i(shell_clear),
        .byte_valid_i(random_byte_valid_i),
        .byte_ready_o(random_byte_ready_o),
        .byte_i(random_byte_i),
        .word_valid_o(random_word_valid),
        .word_ready_i(random_word_ready),
        .word_o(random_word),
        .byte_count_o(random_byte_count)
    );

    c256_masked_core core (
        .clk_i(clk_i),
        .rst_ni(rst_ni),
        .secure_wipe_i(secure_wipe_i),
        .instruction_valid_i(core_instruction_valid),
        .instruction_i(instruction_i),
        .instruction_ready_o(core_instruction_ready),
        .retire_o(retire_o),
        .provision_valid_i(core_provision_valid),
        .provision_ready_o(core_provision_ready),
        .provision_addr_i(provision_addr_q),
        .provision_share0_i(provision_share0_word),
        .provision_share1_i(provision_share1_word),
        .random_valid_i(core_random_valid),
        .random_ready_o(core_random_ready),
        .random_i(random_word),
        .halted_o(halted_o),
        .fault_o(fault_o),
        .wipe_busy_o(wipe_busy_o),
        .wipe_done_o(wipe_done_o),
        .pc_o(pc_o),
        .instruction_count_o(instruction_count_o)
`ifdef C256_VERIFICATION
        , .verify_register_addr_i(verify_register_addr_i)
        , .verify_share0_data_o(verify_share0_data_o)
        , .verify_share0_check_o(verify_share0_check_o)
        , .verify_share1_data_o(verify_share1_data_o)
        , .verify_share1_check_o(verify_share1_check_o)
`endif
`ifdef C256_FAULT_INJECTION
        , .verify_corrupt_valid_i(verify_corrupt_valid_i)
        , .verify_corrupt_share_i(verify_corrupt_share_i)
        , .verify_corrupt_register_i(verify_corrupt_register_i)
        , .verify_corrupt_bit_i(verify_corrupt_bit_i)
`endif
    );

`ifdef C256_VERIFICATION
    assign verify_provision_active_o = provision_active_q;
    assign verify_provision_addr_o = provision_addr_q;
    assign verify_provision_byte_count_o = provision_share0_byte_count;
    assign verify_provision_word_valid_o =
        provision_share0_word_valid && provision_share1_word_valid;
    assign verify_provision_share0_buffer_o = provision_share0_word;
    assign verify_provision_share1_buffer_o = provision_share1_word;
    assign verify_random_byte_count_o = random_byte_count;
    assign verify_random_word_valid_o = random_word_valid;
    assign verify_random_buffer_o = random_word;
`endif

`ifdef FORMAL
    assign formal_shell_clear_o = shell_clear;
    assign formal_provision_clear_o = provision_clear;
    assign formal_provision_active_o = provision_active_q;
    assign formal_provision_addr_o = provision_addr_q;
    assign formal_provision_share0_count_o = provision_share0_byte_count;
    assign formal_provision_share1_count_o = provision_share1_byte_count;
    assign formal_provision_share0_valid_o = provision_share0_word_valid;
    assign formal_provision_share1_valid_o = provision_share1_word_valid;
    assign formal_provision_share0_word_o = provision_share0_word;
    assign formal_provision_share1_word_o = provision_share1_word;
    assign formal_random_count_o = random_byte_count;
    assign formal_random_valid_o = random_word_valid;
    assign formal_random_word_o = random_word;
    assign formal_core_instruction_valid_o = core_instruction_valid;
    assign formal_core_provision_valid_o = core_provision_valid;
    assign formal_provision_start_accept_o = provision_start_accept;
    assign formal_provision_accept_o = provision_accept;
`endif
endmodule
