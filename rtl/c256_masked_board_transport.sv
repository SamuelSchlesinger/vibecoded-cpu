module c256_masked_board_transport (
    input  logic       clk_i,
    input  logic       rst_ni,
    input  logic       request_valid_i,
    output logic       request_ready_o,
    input  logic [7:0] request_byte_i,
    output logic       response_valid_o,
    input  logic       response_ready_i,
    output logic [7:0] response_byte_o,
    input  logic       provision_byte_valid_i,
    output logic       provision_byte_ready_o,
    input  logic [7:0] provision_share0_byte_i,
    input  logic [7:0] provision_share1_byte_i,
    input  logic       random_byte_valid_i,
    output logic       random_byte_ready_o,
    input  logic [7:0] random_byte_i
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
    , output logic [2:0]   verify_transport_state_o
    , output logic [1:0]   verify_payload_count_o
    , output logic [31:0]  verify_instruction_buffer_o
    , output logic [4:0]   verify_transport_provision_addr_o
    , output logic [31:0]  verify_response_buffer_o
    , output logic [2:0]   verify_response_length_o
    , output logic [1:0]   verify_response_index_o
    , output logic         verify_retire_sticky_o
    , output logic         verify_wipe_done_sticky_o
    , output logic         verify_transport_fault_o
    , output logic         verify_shell_halted_o
    , output logic         verify_shell_fault_o
    , output logic         verify_shell_wipe_busy_o
    , output logic         verify_shell_wipe_done_o
    , output logic [31:0]  verify_shell_pc_o
    , output logic [31:0]  verify_shell_instruction_count_o
`endif
`ifdef C256_FAULT_INJECTION
    , input logic         verify_corrupt_valid_i
    , input logic         verify_corrupt_share_i
    , input logic [4:0]   verify_corrupt_register_i
    , input logic [8:0]   verify_corrupt_bit_i
`endif
`ifdef FORMAL
    , output logic [2:0]  formal_state_o
    , output logic [1:0]  formal_payload_count_o
    , output logic [31:0] formal_instruction_o
    , output logic [4:0]  formal_provision_addr_o
    , output logic [31:0] formal_response_o
    , output logic [2:0]  formal_response_length_o
    , output logic [1:0]  formal_response_index_o
    , output logic        formal_retire_sticky_o
    , output logic        formal_wipe_done_sticky_o
    , output logic        formal_transport_fault_o
    , output logic        formal_shell_instruction_valid_o
    , output logic        formal_shell_provision_start_valid_o
    , output logic        formal_shell_provision_abort_o
    , output logic        formal_shell_secure_wipe_o
    , output logic        formal_shell_instruction_ready_o
    , output logic        formal_shell_provision_start_ready_o
    , output logic        formal_shell_retire_o
    , output logic        formal_shell_halted_o
    , output logic        formal_shell_fault_o
    , output logic        formal_shell_wipe_busy_o
    , output logic        formal_shell_wipe_done_o
    , output logic [31:0] formal_shell_pc_o
    , output logic [31:0] formal_shell_instruction_count_o
`endif
);
    logic [2:0] state_q;
    logic [2:0] state_d;
    logic [1:0] payload_count_q;
    logic [1:0] payload_count_d;
    logic [31:0] instruction_q;
    logic [31:0] instruction_d;
    logic [4:0] provision_addr_q;
    logic [4:0] provision_addr_d;
    logic [31:0] response_q;
    logic [31:0] response_d;
    logic [2:0] response_length_q;
    logic [2:0] response_length_d;
    logic [1:0] response_index_q;
    logic [1:0] response_index_d;
    logic retire_sticky_q;
    logic retire_sticky_d;
    logic wipe_done_sticky_q;
    logic wipe_done_sticky_d;
    logic transport_fault_q;
    logic transport_fault_d;

    logic shell_instruction_valid;
    logic shell_instruction_ready;
    logic [31:0] shell_instruction;
    logic shell_provision_start_valid;
    logic shell_provision_start_ready;
    logic [4:0] shell_provision_addr;
    logic shell_provision_abort;
    logic shell_secure_wipe;
    logic shell_retire;
    logic shell_halted;
    logic shell_fault;
    logic shell_wipe_busy;
    logic shell_wipe_done;
    logic [31:0] shell_pc;
    logic [31:0] shell_instruction_count;

    c256_board_transport_control control (
        .rst_ni(rst_ni),
        .request_valid_i(request_valid_i),
        .request_ready_o(request_ready_o),
        .request_byte_i(request_byte_i),
        .response_valid_o(response_valid_o),
        .response_ready_i(response_ready_i),
        .response_byte_o(response_byte_o),
        .shell_instruction_ready_i(shell_instruction_ready),
        .shell_instruction_valid_o(shell_instruction_valid),
        .shell_instruction_o(shell_instruction),
        .shell_provision_start_ready_i(shell_provision_start_ready),
        .shell_provision_start_valid_o(shell_provision_start_valid),
        .shell_provision_addr_o(shell_provision_addr),
        .shell_provision_abort_o(shell_provision_abort),
        .shell_secure_wipe_o(shell_secure_wipe),
        .shell_retire_i(shell_retire),
        .shell_halted_i(shell_halted),
        .shell_fault_i(shell_fault),
        .shell_wipe_busy_i(shell_wipe_busy),
        .shell_wipe_done_i(shell_wipe_done),
        .shell_pc_i(shell_pc),
        .shell_instruction_count_i(shell_instruction_count),
        .state_q_i(state_q),
        .state_d_o(state_d),
        .payload_count_q_i(payload_count_q),
        .payload_count_d_o(payload_count_d),
        .instruction_q_i(instruction_q),
        .instruction_d_o(instruction_d),
        .provision_addr_q_i(provision_addr_q),
        .provision_addr_d_o(provision_addr_d),
        .response_q_i(response_q),
        .response_d_o(response_d),
        .response_length_q_i(response_length_q),
        .response_length_d_o(response_length_d),
        .response_index_q_i(response_index_q),
        .response_index_d_o(response_index_d),
        .retire_sticky_q_i(retire_sticky_q),
        .retire_sticky_d_o(retire_sticky_d),
        .wipe_done_sticky_q_i(wipe_done_sticky_q),
        .wipe_done_sticky_d_o(wipe_done_sticky_d),
        .transport_fault_q_i(transport_fault_q),
        .transport_fault_d_o(transport_fault_d)
    );

    c256_board_transport_state state (
        .clk_i(clk_i),
        .rst_ni(rst_ni),
        .state_d_i(state_d),
        .state_q_o(state_q),
        .payload_count_d_i(payload_count_d),
        .payload_count_q_o(payload_count_q),
        .instruction_d_i(instruction_d),
        .instruction_q_o(instruction_q),
        .provision_addr_d_i(provision_addr_d),
        .provision_addr_q_o(provision_addr_q),
        .response_d_i(response_d),
        .response_q_o(response_q),
        .response_length_d_i(response_length_d),
        .response_length_q_o(response_length_q),
        .response_index_d_i(response_index_d),
        .response_index_q_o(response_index_q),
        .retire_sticky_d_i(retire_sticky_d),
        .retire_sticky_q_o(retire_sticky_q),
        .wipe_done_sticky_d_i(wipe_done_sticky_d),
        .wipe_done_sticky_q_o(wipe_done_sticky_q),
        .transport_fault_d_i(transport_fault_d),
        .transport_fault_q_o(transport_fault_q)
    );

    c256_masked_fpga_shell shell (
        .clk_i(clk_i),
        .rst_ni(rst_ni),
        .secure_wipe_i(shell_secure_wipe),
        .instruction_valid_i(shell_instruction_valid),
        .instruction_i(shell_instruction),
        .instruction_ready_o(shell_instruction_ready),
        .retire_o(shell_retire),
        .provision_start_valid_i(shell_provision_start_valid),
        .provision_start_ready_o(shell_provision_start_ready),
        .provision_addr_i(shell_provision_addr),
        .provision_abort_i(shell_provision_abort),
        .provision_byte_valid_i(provision_byte_valid_i),
        .provision_byte_ready_o(provision_byte_ready_o),
        .provision_share0_byte_i(provision_share0_byte_i),
        .provision_share1_byte_i(provision_share1_byte_i),
        .random_byte_valid_i(random_byte_valid_i),
        .random_byte_ready_o(random_byte_ready_o),
        .random_byte_i(random_byte_i),
        .halted_o(shell_halted),
        .fault_o(shell_fault),
        .wipe_busy_o(shell_wipe_busy),
        .wipe_done_o(shell_wipe_done),
        .pc_o(shell_pc),
        .instruction_count_o(shell_instruction_count)
`ifdef C256_VERIFICATION
        , .verify_register_addr_i(verify_register_addr_i)
        , .verify_share0_data_o(verify_share0_data_o)
        , .verify_share0_check_o(verify_share0_check_o)
        , .verify_share1_data_o(verify_share1_data_o)
        , .verify_share1_check_o(verify_share1_check_o)
        , .verify_provision_active_o(verify_provision_active_o)
        , .verify_provision_addr_o(verify_provision_addr_o)
        , .verify_provision_byte_count_o(verify_provision_byte_count_o)
        , .verify_provision_word_valid_o(verify_provision_word_valid_o)
        , .verify_provision_share0_buffer_o(
            verify_provision_share0_buffer_o
        )
        , .verify_provision_share1_buffer_o(
            verify_provision_share1_buffer_o
        )
        , .verify_random_byte_count_o(verify_random_byte_count_o)
        , .verify_random_word_valid_o(verify_random_word_valid_o)
        , .verify_random_buffer_o(verify_random_buffer_o)
`endif
`ifdef C256_FAULT_INJECTION
        , .verify_corrupt_valid_i(verify_corrupt_valid_i)
        , .verify_corrupt_share_i(verify_corrupt_share_i)
        , .verify_corrupt_register_i(verify_corrupt_register_i)
        , .verify_corrupt_bit_i(verify_corrupt_bit_i)
`endif
    );

`ifdef C256_VERIFICATION
    assign verify_transport_state_o = state_q;
    assign verify_payload_count_o = payload_count_q;
    assign verify_instruction_buffer_o = instruction_q;
    assign verify_transport_provision_addr_o = provision_addr_q;
    assign verify_response_buffer_o = response_q;
    assign verify_response_length_o = response_length_q;
    assign verify_response_index_o = response_index_q;
    assign verify_retire_sticky_o = retire_sticky_q;
    assign verify_wipe_done_sticky_o = wipe_done_sticky_q;
    assign verify_transport_fault_o = transport_fault_q;
    assign verify_shell_halted_o = shell_halted;
    assign verify_shell_fault_o = shell_fault;
    assign verify_shell_wipe_busy_o = shell_wipe_busy;
    assign verify_shell_wipe_done_o = shell_wipe_done;
    assign verify_shell_pc_o = shell_pc;
    assign verify_shell_instruction_count_o = shell_instruction_count;
`endif

`ifdef FORMAL
    assign formal_state_o = state_q;
    assign formal_payload_count_o = payload_count_q;
    assign formal_instruction_o = instruction_q;
    assign formal_provision_addr_o = provision_addr_q;
    assign formal_response_o = response_q;
    assign formal_response_length_o = response_length_q;
    assign formal_response_index_o = response_index_q;
    assign formal_retire_sticky_o = retire_sticky_q;
    assign formal_wipe_done_sticky_o = wipe_done_sticky_q;
    assign formal_transport_fault_o = transport_fault_q;
    assign formal_shell_instruction_valid_o = shell_instruction_valid;
    assign formal_shell_provision_start_valid_o =
        shell_provision_start_valid;
    assign formal_shell_provision_abort_o = shell_provision_abort;
    assign formal_shell_secure_wipe_o = shell_secure_wipe;
    assign formal_shell_instruction_ready_o = shell_instruction_ready;
    assign formal_shell_provision_start_ready_o =
        shell_provision_start_ready;
    assign formal_shell_retire_o = shell_retire;
    assign formal_shell_halted_o = shell_halted;
    assign formal_shell_fault_o = shell_fault;
    assign formal_shell_wipe_busy_o = shell_wipe_busy;
    assign formal_shell_wipe_done_o = shell_wipe_done;
    assign formal_shell_pc_o = shell_pc;
    assign formal_shell_instruction_count_o = shell_instruction_count;
`endif
endmodule
