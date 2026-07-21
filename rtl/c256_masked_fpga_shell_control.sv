module c256_masked_fpga_shell_control (
    input  logic       rst_ni,
    input  logic       secure_wipe_i,
    input  logic       instruction_valid_i,
    output logic       instruction_ready_o,
    input  logic       provision_start_valid_i,
    output logic       provision_start_ready_o,
    input  logic [4:0] provision_addr_i,
    input  logic       provision_abort_i,
    input  logic       provision_byte_valid_i,
    output logic       provision_byte_ready_o,
    input  logic       random_word_valid_i,
    input  logic       provision_share0_byte_ready_i,
    input  logic       provision_share1_byte_ready_i,
    input  logic       provision_share0_word_valid_i,
    input  logic       provision_share1_word_valid_i,
    input  logic       core_instruction_ready_i,
    input  logic       core_provision_ready_i,
    input  logic       core_random_ready_i,
    input  logic       halted_i,
    input  logic       fault_i,
    input  logic       wipe_busy_i,
    input  logic       provision_active_q_i,
    input  logic [4:0] provision_addr_q_i,
    output logic       shell_clear_o,
    output logic       provision_clear_o,
    output logic       provision_start_accept_o,
    output logic       provision_byte_accept_o,
    output logic       provision_word_ready_o,
    output logic       provision_accept_o,
    output logic       random_word_ready_o,
    output logic       core_instruction_valid_o,
    output logic       core_provision_valid_o,
    output logic       core_random_valid_o,
    output logic       provision_active_d_o,
    output logic [4:0] provision_addr_d_o
);
    assign shell_clear_o =
        secure_wipe_i || halted_i || fault_i || wipe_busy_i;
    assign provision_clear_o = shell_clear_o || provision_abort_i;

    assign provision_start_ready_o =
        rst_ni && !provision_clear_o && !provision_active_q_i &&
        core_provision_ready_i;
    assign provision_start_accept_o =
        provision_start_valid_i && provision_start_ready_o;

    // Provisioning has priority if both transactions are presented together.
    assign core_instruction_valid_o =
        instruction_valid_i && !provision_active_q_i &&
        !provision_start_valid_i && !provision_clear_o;
    assign instruction_ready_o =
        core_instruction_ready_i && !provision_active_q_i &&
        !provision_start_valid_i && !provision_clear_o;

    assign provision_byte_ready_o =
        provision_active_q_i && provision_share0_byte_ready_i &&
        provision_share1_byte_ready_i && !provision_clear_o;
    assign provision_byte_accept_o =
        provision_byte_valid_i && provision_byte_ready_o;

    assign core_provision_valid_o =
        provision_active_q_i && provision_share0_word_valid_i &&
        provision_share1_word_valid_i && !provision_clear_o;
    assign provision_word_ready_o =
        core_provision_ready_i && provision_active_q_i &&
        !provision_clear_o;
    assign provision_accept_o =
        core_provision_valid_o && core_provision_ready_i;

    assign core_random_valid_o = random_word_valid_i && !shell_clear_o;
    assign random_word_ready_o = core_random_ready_i && !shell_clear_o;

    always_comb begin
        provision_active_d_o = provision_active_q_i;
        provision_addr_d_o = provision_addr_q_i;
        if (provision_clear_o) begin
            provision_active_d_o = 1'b0;
            provision_addr_d_o = '0;
        end else if (provision_start_accept_o) begin
            provision_active_d_o = 1'b1;
            provision_addr_d_o = provision_addr_i;
        end else if (provision_accept_o) begin
            provision_active_d_o = 1'b0;
            provision_addr_d_o = '0;
        end
    end
endmodule
