module c256_masked_board_transport_formal;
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

    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic [3:0] formal_step = '0;
    logic past_valid = 1'b0;
    (* anyseq *) logic request_valid;
    (* anyseq *) logic [7:0] request_byte;
    (* anyseq *) logic response_ready;
    (* anyseq *) logic provision_byte_valid;
    (* anyseq *) logic [7:0] provision_share0_byte;
    (* anyseq *) logic [7:0] provision_share1_byte;
    (* anyseq *) logic random_byte_valid;
    (* anyseq *) logic [7:0] random_byte;
    (* anyconst *) logic [1:0] watched_instruction_byte;

    logic request_ready;
    logic response_valid;
    logic [7:0] response_byte;
    logic provision_byte_ready;
    logic random_byte_ready;
    logic [2:0] state;
    logic [1:0] payload_count;
    logic [31:0] instruction;
    logic [4:0] provision_addr;
    logic [31:0] response;
    logic [2:0] response_length;
    logic [1:0] response_index;
    logic retire_sticky;
    logic wipe_done_sticky;
    logic transport_fault;
    logic shell_instruction_valid;
    logic shell_provision_start_valid;
    logic shell_provision_abort;
    logic shell_secure_wipe;
    logic shell_instruction_ready;
    logic shell_provision_start_ready;
    logic shell_retire;
    logic shell_halted;
    logic shell_fault;
    logic shell_wipe_busy;
    logic shell_wipe_done;
    logic [31:0] shell_pc;
    logic [31:0] shell_instruction_count;

    logic terminal;
    logic healthy;
    logic read_command;
    logic known_command;
    logic request_accept;
    logic response_accept;
    logic [7:0] status_snapshot;

    assign terminal = shell_halted || shell_fault || shell_wipe_busy;
    assign healthy = rst_n && !terminal && !transport_fault;
    assign read_command =
        request_byte == COMMAND_READ_STATUS ||
        request_byte == COMMAND_READ_PC ||
        request_byte == COMMAND_READ_INSTRUCTION_COUNT;
    assign known_command =
        request_byte == COMMAND_INSTRUCTION ||
        request_byte == COMMAND_PROVISION_START ||
        request_byte == COMMAND_PROVISION_ABORT ||
        request_byte == COMMAND_SECURE_WIPE || read_command;
    assign request_accept = request_valid && request_ready;
    assign response_accept = response_valid && response_ready;
    assign status_snapshot = {
        shell_provision_start_ready,
        shell_instruction_ready,
        transport_fault,
        wipe_done_sticky || shell_wipe_done,
        shell_wipe_busy,
        shell_fault,
        shell_halted,
        retire_sticky || shell_retire
    };

    c256_masked_board_transport dut (
        .clk_i(clk),
        .rst_ni(rst_n),
        .request_valid_i(request_valid),
        .request_ready_o(request_ready),
        .request_byte_i(request_byte),
        .response_valid_o(response_valid),
        .response_ready_i(response_ready),
        .response_byte_o(response_byte),
        .provision_byte_valid_i(provision_byte_valid),
        .provision_byte_ready_o(provision_byte_ready),
        .provision_share0_byte_i(provision_share0_byte),
        .provision_share1_byte_i(provision_share1_byte),
        .random_byte_valid_i(random_byte_valid),
        .random_byte_ready_o(random_byte_ready),
        .random_byte_i(random_byte),
        .formal_state_o(state),
        .formal_payload_count_o(payload_count),
        .formal_instruction_o(instruction),
        .formal_provision_addr_o(provision_addr),
        .formal_response_o(response),
        .formal_response_length_o(response_length),
        .formal_response_index_o(response_index),
        .formal_retire_sticky_o(retire_sticky),
        .formal_wipe_done_sticky_o(wipe_done_sticky),
        .formal_transport_fault_o(transport_fault),
        .formal_shell_instruction_valid_o(shell_instruction_valid),
        .formal_shell_provision_start_valid_o(
            shell_provision_start_valid
        ),
        .formal_shell_provision_abort_o(shell_provision_abort),
        .formal_shell_secure_wipe_o(shell_secure_wipe),
        .formal_shell_instruction_ready_o(shell_instruction_ready),
        .formal_shell_provision_start_ready_o(
            shell_provision_start_ready
        ),
        .formal_shell_retire_o(shell_retire),
        .formal_shell_halted_o(shell_halted),
        .formal_shell_fault_o(shell_fault),
        .formal_shell_wipe_busy_o(shell_wipe_busy),
        .formal_shell_wipe_done_o(shell_wipe_done),
        .formal_shell_pc_o(shell_pc),
        .formal_shell_instruction_count_o(shell_instruction_count)
    );

    always @($global_clock) begin
        clk <= !clk;
        formal_step <= formal_step + 1'b1;
        if (formal_step >= 1) begin
            rst_n <= 1'b1;
        end
        past_valid <= 1'b1;

        assert(state <= STATE_RESPONSE);
        assert(
            request_ready ==
            (rst_n && (
                (state == STATE_COMMAND && (healthy || read_command)) ||
                (state == STATE_INSTRUCTION && healthy) ||
                (state == STATE_PROVISION_ADDRESS && healthy)
            ))
        );
        assert(response_valid == (rst_n && state == STATE_RESPONSE));
        if (state == STATE_RESPONSE) begin
            assert(response_length == 1 || response_length == 4);
            assert({1'b0, response_index} < response_length);
            assert(
                response_byte == response[response_index * 8 +: 8]
            );
        end
        assert(
            shell_instruction_valid ==
            (healthy && state == STATE_INSTRUCTION_WAIT)
        );
        assert(
            shell_provision_start_valid ==
            (healthy && state == STATE_PROVISION_WAIT)
        );
        assert(
            shell_provision_abort ==
            (state == STATE_COMMAND && request_accept &&
             request_byte == COMMAND_PROVISION_ABORT)
        );
        if (shell_secure_wipe) begin
            assert(
                (state == STATE_COMMAND && request_accept &&
                 (request_byte == COMMAND_SECURE_WIPE || !known_command)) ||
                (state == STATE_PROVISION_ADDRESS && request_accept &&
                 request_byte[7:5] != 0)
            );
        end

        case (state)
            STATE_COMMAND: begin
                assert(payload_count == 0);
                assert(instruction == 0);
                assert(provision_addr == 0);
                assert(response == 0);
                assert(response_length == 0);
                assert(response_index == 0);
            end
            STATE_INSTRUCTION: begin
                assert(response == 0);
                assert(response_length == 0);
                assert(response_index == 0);
                assert(provision_addr == 0);
            end
            STATE_INSTRUCTION_WAIT: begin
                assert(payload_count == 0);
                assert(response == 0);
                assert(response_length == 0);
                assert(response_index == 0);
                assert(provision_addr == 0);
            end
            STATE_PROVISION_ADDRESS, STATE_PROVISION_WAIT: begin
                assert(payload_count == 0);
                assert(instruction == 0);
                assert(response == 0);
                assert(response_length == 0);
                assert(response_index == 0);
            end
            STATE_RESPONSE: begin
                assert(payload_count == 0);
                assert(instruction == 0);
                assert(provision_addr == 0);
            end
            default: assert(1'b0);
        endcase
        if (transport_fault) begin
            assert(state == STATE_COMMAND || state == STATE_RESPONSE);
        end

        if (!rst_n) begin
            assert(state == STATE_COMMAND);
            assert(payload_count == 0);
            assert(instruction == 0);
            assert(provision_addr == 0);
            assert(response == 0);
            assert(response_length == 0);
            assert(response_index == 0);
            assert(!retire_sticky);
            assert(!wipe_done_sticky);
            assert(!transport_fault);
        end

        if (past_valid && rst_n && $past(rst_n) &&
            clk && !$past(clk)) begin
            if ($past(state == STATE_RESPONSE && !response_ready)) begin
                assert(state == STATE_RESPONSE);
                assert($stable(response));
                assert($stable(response_length));
                assert($stable(response_index));
            end

            if ($past(state == STATE_INSTRUCTION && request_accept)) begin
                assert(
                    instruction[$past(payload_count) * 8 +: 8] ==
                    $past(request_byte)
                );
                if (watched_instruction_byte != $past(payload_count)) begin
                    assert(
                        instruction[watched_instruction_byte * 8 +: 8] ==
                        $past(
                            instruction[
                                watched_instruction_byte * 8 +: 8
                            ]
                        )
                    );
                end
                if ($past(payload_count) == 3) begin
                    assert(state == STATE_INSTRUCTION_WAIT);
                    assert(payload_count == 0);
                end else begin
                    assert(state == STATE_INSTRUCTION);
                    assert(payload_count == $past(payload_count) + 1'b1);
                end
            end

            if ($past(state == STATE_INSTRUCTION_WAIT &&
                      shell_instruction_valid &&
                      shell_instruction_ready)) begin
                assert(state == STATE_COMMAND);
                assert(instruction == 0);
            end
            if ($past(state == STATE_PROVISION_WAIT &&
                      shell_provision_start_valid &&
                      shell_provision_start_ready)) begin
                assert(state == STATE_COMMAND);
                assert(provision_addr == 0);
            end

            if ($past(state == STATE_COMMAND && request_accept)) begin
                case ($past(request_byte))
                    COMMAND_INSTRUCTION: begin
                        assert(state == STATE_INSTRUCTION);
                        assert(instruction == 0);
                    end
                    COMMAND_PROVISION_START: begin
                        assert(state == STATE_PROVISION_ADDRESS);
                    end
                    COMMAND_READ_STATUS: begin
                        assert(state == STATE_RESPONSE);
                        assert(response_length == 1);
                        assert(response[7:0] == $past(status_snapshot));
                        assert(!retire_sticky);
                        assert(!wipe_done_sticky);
                    end
                    COMMAND_READ_PC: begin
                        assert(state == STATE_RESPONSE);
                        assert(response_length == 4);
                        assert(response == $past(shell_pc));
                    end
                    COMMAND_READ_INSTRUCTION_COUNT: begin
                        assert(state == STATE_RESPONSE);
                        assert(response_length == 4);
                        assert(response == $past(shell_instruction_count));
                    end
                    COMMAND_PROVISION_ABORT: begin
                        assert(state == STATE_COMMAND);
                    end
                    COMMAND_SECURE_WIPE: begin
                        assert(state == STATE_COMMAND);
                    end
                    default: begin
                        assert(state == STATE_COMMAND);
                        assert(transport_fault);
                        assert($past(shell_secure_wipe));
                    end
                endcase
            end

            if ($past(state == STATE_PROVISION_ADDRESS && request_accept)) begin
                if ($past(request_byte[7:5]) != 0) begin
                    assert(state == STATE_COMMAND);
                    assert(provision_addr == 0);
                    assert(transport_fault);
                    assert($past(shell_secure_wipe));
                end else begin
                    assert(state == STATE_PROVISION_WAIT);
                    assert(provision_addr == $past(request_byte[4:0]));
                end
            end

            if ($past(terminal && state != STATE_COMMAND &&
                      state != STATE_RESPONSE)) begin
                assert(state == STATE_COMMAND);
                assert(payload_count == 0);
                assert(instruction == 0);
                assert(provision_addr == 0);
            end

            if (!$past(state == STATE_COMMAND && request_accept &&
                       request_byte == COMMAND_READ_STATUS)) begin
                assert(
                    retire_sticky ==
                    $past(retire_sticky || shell_retire)
                );
                assert(
                    wipe_done_sticky ==
                    $past(wipe_done_sticky || shell_wipe_done)
                );
            end
            if ($past(transport_fault)) begin
                assert(transport_fault);
            end
        end
    end

    wire _unused = &{1'b0, provision_byte_ready, random_byte_ready,
                     provision_byte_valid, provision_share0_byte,
                     provision_share1_byte, random_byte_valid, random_byte};
endmodule
