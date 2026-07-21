module c256_machine (
    input  logic        clk_i,
    input  logic        rst_ni,
    input  logic        program_write_i,
    input  logic [7:0]  program_write_addr_i,
    input  logic [31:0] program_write_data_i,
    output logic        program_write_ready_o,
    input  logic        start_i,
    input  logic [8:0]  program_length_i,
    output logic        start_ready_o,
    input  logic        secure_wipe_i,
    output logic        running_o,
    output logic        halted_o,
    output logic        fault_o,
    output logic        wipe_busy_o,
    output logic        wipe_done_o,
    output logic [31:0] pc_o,
    output logic [31:0] instruction_count_o
`ifdef C256_VERIFICATION
    , input  logic [4:0]   verify_register_addr_i
    , output logic [255:0] verify_register_data_o
    , output logic [55:0]  verify_register_check_o
    , output logic         verify_carry_o
    , output logic         verify_borrow_o
    , output logic         verify_zero_o
    , input  logic [7:0]   verify_data_addr_i
    , output logic [255:0] verify_data_data_o
    , output logic [55:0]  verify_data_check_o
    , output logic         verify_data_initialized_o
`endif
`ifdef C256_FAULT_INJECTION
    , input logic         verify_register_corrupt_valid_i
    , input logic [4:0]   verify_register_corrupt_register_i
    , input logic [8:0]   verify_register_corrupt_bit_i
    , input logic         verify_program_corrupt_valid_i
    , input logic [7:0]   verify_program_corrupt_addr_i
    , input logic [5:0]   verify_program_corrupt_bit_i
    , input logic         verify_data_corrupt_valid_i
    , input logic [7:0]   verify_data_corrupt_addr_i
    , input logic [8:0]   verify_data_corrupt_bit_i
`endif
);
    logic running_q;
    logic [8:0] program_length_q;
    logic program_read;
    logic [7:0] program_read_addr;
    logic program_read_valid;
    logic [31:0] program_read_data;
    logic program_read_error;
    logic core_ready;
    logic core_slot_ready;
    logic core_retire;
    logic core_instruction_valid;
    logic core_external_fault;
    logic pc_in_range;
    logic fetch_boundary_fault;
    logic invalid_start;
    logic start_accepted;
    logic core_data_request;
    logic core_data_write;
    logic [7:0] core_data_addr;
    logic [255:0] core_data_write_data;
    logic data_response_valid;
    logic [255:0] data_response_data;
    logic data_response_error;
    logic core_wipe_busy;
    logic core_wipe_done;
    logic core_wipe_start;
    logic data_wipe_busy;
    logic data_wipe_done;

    assign running_o = running_q && !halted_o && !fault_o;
    assign start_ready_o = rst_ni && !running_q && !halted_o && !fault_o &&
                           !wipe_busy_o && !secure_wipe_i;
    assign program_write_ready_o = start_ready_o && !start_i;
    assign start_accepted = start_i && start_ready_o;
    assign invalid_start = start_accepted &&
                           (program_length_i == 0 || program_length_i > 9'd256);

    assign program_read_addr = pc_o[9:2];
    assign pc_in_range = pc_o[1:0] == 0 && pc_o[31:10] == 0 &&
                         {1'b0, program_read_addr} < program_length_q;
    assign program_read = running_o && core_slot_ready && !program_read_valid &&
                          pc_in_range;
    assign fetch_boundary_fault = running_o && core_slot_ready &&
                                  !program_read_valid && !pc_in_range;
    assign core_instruction_valid = running_o && core_slot_ready &&
                                    program_read_valid &&
                                    !program_read_error;
    assign core_external_fault = invalid_start || fetch_boundary_fault ||
                                 (running_o && program_read_valid &&
                                  program_read_error);
    assign wipe_busy_o = core_wipe_busy || data_wipe_busy;
    assign wipe_done_o = data_wipe_done && !core_wipe_busy;

    c256_program_memory program_memory (
        .clk_i(clk_i),
        .rst_ni(rst_ni),
        .write_i(program_write_i && program_write_ready_o),
        .write_addr_i(program_write_addr_i),
        .write_data_i(program_write_data_i),
        .read_i(program_read),
        .read_addr_i(program_read_addr),
        .read_valid_o(program_read_valid),
        .read_data_o(program_read_data),
        .read_error_o(program_read_error)
`ifdef C256_FAULT_INJECTION
        , .verify_corrupt_valid_i(verify_program_corrupt_valid_i)
        , .verify_corrupt_addr_i(verify_program_corrupt_addr_i)
        , .verify_corrupt_bit_i(verify_program_corrupt_bit_i)
`endif
    );

    c256_data_memory data_memory (
        .clk_i(clk_i),
        .rst_ni(rst_ni),
        .request_i(core_data_request),
        .write_i(core_data_write),
        .addr_i(core_data_addr),
        .write_data_i(core_data_write_data),
        .response_valid_o(data_response_valid),
        .response_data_o(data_response_data),
        .response_error_o(data_response_error),
        .wipe_start_i(core_wipe_start),
        .wipe_busy_o(data_wipe_busy),
        .wipe_done_o(data_wipe_done)
`ifdef C256_VERIFICATION
        , .verify_addr_i(verify_data_addr_i)
        , .verify_data_o(verify_data_data_o)
        , .verify_check_o(verify_data_check_o)
        , .verify_initialized_o(verify_data_initialized_o)
`endif
`ifdef C256_FAULT_INJECTION
        , .verify_corrupt_valid_i(verify_data_corrupt_valid_i)
        , .verify_corrupt_addr_i(verify_data_corrupt_addr_i)
        , .verify_corrupt_bit_i(verify_data_corrupt_bit_i)
`endif
    );

    c256_core core (
        .clk_i(clk_i),
        .rst_ni(rst_ni),
        .secure_wipe_i(secure_wipe_i),
        .external_fault_i(core_external_fault),
        .data_request_o(core_data_request),
        .data_write_o(core_data_write),
        .data_addr_o(core_data_addr),
        .data_write_data_o(core_data_write_data),
        .data_response_valid_i(data_response_valid),
        .data_response_data_i(data_response_data),
        .data_response_error_i(data_response_error),
        .instruction_valid_i(core_instruction_valid),
        .instruction_i(program_read_data),
        .instruction_ready_o(core_ready),
        .instruction_slot_ready_o(core_slot_ready),
        .retire_o(core_retire),
        .halted_o(halted_o),
        .fault_o(fault_o),
        .wipe_busy_o(core_wipe_busy),
        .wipe_done_o(core_wipe_done),
        .wipe_start_o(core_wipe_start),
        .pc_o(pc_o),
        .instruction_count_o(instruction_count_o)
`ifdef C256_VERIFICATION
        , .verify_register_addr_i(verify_register_addr_i)
        , .verify_register_data_o(verify_register_data_o)
        , .verify_register_check_o(verify_register_check_o)
        , .verify_carry_o(verify_carry_o)
        , .verify_borrow_o(verify_borrow_o)
        , .verify_zero_o(verify_zero_o)
`endif
`ifdef C256_FAULT_INJECTION
        , .verify_corrupt_valid_i(verify_register_corrupt_valid_i)
        , .verify_corrupt_register_i(verify_register_corrupt_register_i)
        , .verify_corrupt_bit_i(verify_register_corrupt_bit_i)
`endif
    );

    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            running_q <= 1'b0;
            program_length_q <= '0;
        end else begin
            if (secure_wipe_i || halted_o || fault_o || invalid_start) begin
                running_q <= 1'b0;
            end else if (start_accepted) begin
                running_q <= 1'b1;
                program_length_q <= program_length_i;
            end
        end
    end

    wire _unused = &{1'b0, core_ready, core_retire, core_wipe_done};
endmodule
