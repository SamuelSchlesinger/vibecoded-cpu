module c256_board_transport_control (
    input  logic        rst_ni,
    input  logic        request_valid_i,
    output logic        request_ready_o,
    input  logic [7:0]  request_byte_i,
    output logic        response_valid_o,
    input  logic        response_ready_i,
    output logic [7:0]  response_byte_o,
    input  logic        shell_instruction_ready_i,
    output logic        shell_instruction_valid_o,
    output logic [31:0] shell_instruction_o,
    input  logic        shell_provision_start_ready_i,
    output logic        shell_provision_start_valid_o,
    output logic [4:0]  shell_provision_addr_o,
    output logic        shell_provision_abort_o,
    output logic        shell_secure_wipe_o,
    input  logic        shell_retire_i,
    input  logic        shell_halted_i,
    input  logic        shell_fault_i,
    input  logic        shell_wipe_busy_i,
    input  logic        shell_wipe_done_i,
    input  logic [31:0] shell_pc_i,
    input  logic [31:0] shell_instruction_count_i,
    input  logic [2:0]  state_q_i,
    output logic [2:0]  state_d_o,
    input  logic [1:0]  payload_count_q_i,
    output logic [1:0]  payload_count_d_o,
    input  logic [31:0] instruction_q_i,
    output logic [31:0] instruction_d_o,
    input  logic [4:0]  provision_addr_q_i,
    output logic [4:0]  provision_addr_d_o,
    input  logic [31:0] response_q_i,
    output logic [31:0] response_d_o,
    input  logic [2:0]  response_length_q_i,
    output logic [2:0]  response_length_d_o,
    input  logic [1:0]  response_index_q_i,
    output logic [1:0]  response_index_d_o,
    input  logic        retire_sticky_q_i,
    output logic        retire_sticky_d_o,
    input  logic        wipe_done_sticky_q_i,
    output logic        wipe_done_sticky_d_o,
    input  logic        transport_fault_q_i,
    output logic        transport_fault_d_o
);
    localparam logic [2:0] STATE_COMMAND = 3'd0;
    localparam logic [2:0] STATE_INSTRUCTION = 3'd1;
    localparam logic [2:0] STATE_INSTRUCTION_WAIT = 3'd2;
    localparam logic [2:0] STATE_PROVISION_ADDRESS = 3'd3;
    localparam logic [2:0] STATE_PROVISION_WAIT = 3'd4;
    localparam logic [2:0] STATE_RESPONSE = 3'd5;

    localparam logic [7:0] COMMAND_INSTRUCTION = 8'h01;
    localparam logic [7:0] COMMAND_PROVISION_START = 8'h02;
    localparam logic [7:0] COMMAND_PROVISION_ABORT = 8'h03;
    localparam logic [7:0] COMMAND_SECURE_WIPE = 8'h04;
    localparam logic [7:0] COMMAND_READ_STATUS = 8'h80;
    localparam logic [7:0] COMMAND_READ_PC = 8'h81;
    localparam logic [7:0] COMMAND_READ_INSTRUCTION_COUNT = 8'h82;

    logic request_accept;
    logic response_accept;
    logic healthy;
    logic terminal;
    logic read_command;
    logic known_command;
    logic invalid_state;
    logic [7:0] status_snapshot;

    assign request_accept = request_valid_i && request_ready_o;
    assign response_accept = response_valid_o && response_ready_i;
    assign terminal = shell_halted_i || shell_fault_i || shell_wipe_busy_i;
    assign healthy = rst_ni && !terminal && !transport_fault_q_i;
    assign read_command =
        request_byte_i == COMMAND_READ_STATUS ||
        request_byte_i == COMMAND_READ_PC ||
        request_byte_i == COMMAND_READ_INSTRUCTION_COUNT;
    assign known_command =
        request_byte_i == COMMAND_INSTRUCTION ||
        request_byte_i == COMMAND_PROVISION_START ||
        request_byte_i == COMMAND_PROVISION_ABORT ||
        request_byte_i == COMMAND_SECURE_WIPE || read_command;
    assign invalid_state = state_q_i > STATE_RESPONSE;
    assign status_snapshot = {
        shell_provision_start_ready_i,
        shell_instruction_ready_i,
        transport_fault_q_i,
        wipe_done_sticky_q_i || shell_wipe_done_i,
        shell_wipe_busy_i,
        shell_fault_i,
        shell_halted_i,
        retire_sticky_q_i || shell_retire_i
    };

    assign request_ready_o = rst_ni && (
        (state_q_i == STATE_COMMAND && (healthy || read_command)) ||
        (state_q_i == STATE_INSTRUCTION && healthy) ||
        (state_q_i == STATE_PROVISION_ADDRESS && healthy)
    );
    assign response_valid_o = rst_ni && state_q_i == STATE_RESPONSE;
    assign response_byte_o = response_q_i[response_index_q_i * 8 +: 8];
    assign shell_instruction_valid_o =
        healthy && state_q_i == STATE_INSTRUCTION_WAIT;
    assign shell_instruction_o = instruction_q_i;
    assign shell_provision_start_valid_o =
        healthy && state_q_i == STATE_PROVISION_WAIT;
    assign shell_provision_addr_o = provision_addr_q_i;
    assign shell_provision_abort_o =
        state_q_i == STATE_COMMAND && request_accept &&
        request_byte_i == COMMAND_PROVISION_ABORT;
    assign shell_secure_wipe_o = rst_ni && (
        invalid_state ||
        (state_q_i == STATE_COMMAND && request_accept &&
         (request_byte_i == COMMAND_SECURE_WIPE || !known_command)) ||
        (state_q_i == STATE_PROVISION_ADDRESS && request_accept &&
         request_byte_i[7:5] != 3'b000)
    );

    always_comb begin
        state_d_o = state_q_i;
        payload_count_d_o = payload_count_q_i;
        instruction_d_o = instruction_q_i;
        provision_addr_d_o = provision_addr_q_i;
        response_d_o = response_q_i;
        response_length_d_o = response_length_q_i;
        response_index_d_o = response_index_q_i;
        retire_sticky_d_o = retire_sticky_q_i || shell_retire_i;
        wipe_done_sticky_d_o =
            wipe_done_sticky_q_i || shell_wipe_done_i;
        transport_fault_d_o = transport_fault_q_i;

        // A terminal core state cancels an incomplete request or an operation
        // waiting for the inner shell. Completed public responses may drain so
        // the host can still inspect the terminal snapshot.
        if (terminal && state_q_i != STATE_COMMAND &&
            state_q_i != STATE_RESPONSE) begin
            state_d_o = STATE_COMMAND;
            payload_count_d_o = '0;
            instruction_d_o = '0;
            provision_addr_d_o = '0;
        end else begin
            case (state_q_i)
                STATE_COMMAND: begin
                    // After a core or transport fault, only public reads remain
                    // admissible. This prevents a command from waiting forever
                    // on a terminal inner shell.
                    if (request_accept) begin
                        case (request_byte_i)
                            COMMAND_INSTRUCTION: begin
                                state_d_o = STATE_INSTRUCTION;
                                payload_count_d_o = '0;
                                instruction_d_o = '0;
                            end
                            COMMAND_PROVISION_START: begin
                                state_d_o = STATE_PROVISION_ADDRESS;
                                provision_addr_d_o = '0;
                            end
                            COMMAND_PROVISION_ABORT: begin end
                            COMMAND_SECURE_WIPE: begin end
                            COMMAND_READ_STATUS: begin
                                state_d_o = STATE_RESPONSE;
                                response_d_o = {24'b0, status_snapshot};
                                response_length_d_o = 3'd1;
                                response_index_d_o = '0;
                                // The snapshot owns every event observed up to
                                // this edge. Later pulses accumulate afresh.
                                retire_sticky_d_o = 1'b0;
                                wipe_done_sticky_d_o = 1'b0;
                            end
                            COMMAND_READ_PC: begin
                                state_d_o = STATE_RESPONSE;
                                response_d_o = shell_pc_i;
                                response_length_d_o = 3'd4;
                                response_index_d_o = '0;
                            end
                            COMMAND_READ_INSTRUCTION_COUNT: begin
                                state_d_o = STATE_RESPONSE;
                                response_d_o = shell_instruction_count_i;
                                response_length_d_o = 3'd4;
                                response_index_d_o = '0;
                            end
                            default: begin
                                // Unknown commands are fail-closed. The parser
                                // remains available for public status reads.
`ifdef C256_TRANSPORT_FORMAL_MUTATION
                                transport_fault_d_o = transport_fault_q_i;
`else
                                transport_fault_d_o = 1'b1;
`endif
                                payload_count_d_o = '0;
                                instruction_d_o = '0;
                                provision_addr_d_o = '0;
                            end
                        endcase
                    end
                end
                STATE_INSTRUCTION: begin
                    if (request_accept) begin
                        instruction_d_o[payload_count_q_i * 8 +: 8] =
                            request_byte_i;
                        if (payload_count_q_i == 2'd3) begin
                            state_d_o = STATE_INSTRUCTION_WAIT;
                            payload_count_d_o = '0;
                        end else begin
                            payload_count_d_o = payload_count_q_i + 1'b1;
                        end
                    end
                end
                STATE_INSTRUCTION_WAIT: begin
                    if (shell_instruction_valid_o &&
                        shell_instruction_ready_i) begin
                        state_d_o = STATE_COMMAND;
                        instruction_d_o = '0;
                    end
                end
                STATE_PROVISION_ADDRESS: begin
                    if (request_accept) begin
                        if (request_byte_i[7:5] != 3'b000) begin
                            state_d_o = STATE_COMMAND;
                            provision_addr_d_o = '0;
                            transport_fault_d_o = 1'b1;
                        end else begin
                            state_d_o = STATE_PROVISION_WAIT;
                            provision_addr_d_o = request_byte_i[4:0];
                        end
                    end
                end
                STATE_PROVISION_WAIT: begin
                    if (shell_provision_start_valid_o &&
                        shell_provision_start_ready_i) begin
                        state_d_o = STATE_COMMAND;
                        provision_addr_d_o = '0;
                    end
                end
                STATE_RESPONSE: begin
                    if (response_accept) begin
                        if ({1'b0, response_index_q_i} + 3'd1 >=
                            response_length_q_i) begin
                            state_d_o = STATE_COMMAND;
                            response_d_o = '0;
                            response_length_d_o = '0;
                            response_index_d_o = '0;
                        end else begin
                            response_index_d_o = response_index_q_i + 1'b1;
                        end
                    end
                end
                default: begin
                    // Invalid encoded state is also a fail-closed protocol
                    // fault. State and all transaction buffers recover to the
                    // command boundary while the inner shell begins wiping.
                    state_d_o = STATE_COMMAND;
                    payload_count_d_o = '0;
                    instruction_d_o = '0;
                    provision_addr_d_o = '0;
                    response_d_o = '0;
                    response_length_d_o = '0;
                    response_index_d_o = '0;
                    transport_fault_d_o = 1'b1;
                end
            endcase
        end
    end
endmodule
