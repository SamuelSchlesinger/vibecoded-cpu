module c256_masked_fpga_shell_formal;
    logic clk = 1'b0;
    logic rst_n = 1'b0;
    logic [3:0] formal_step = '0;
    logic past_valid = 1'b0;
    (* anyseq *) logic secure_wipe;
    (* anyseq *) logic instruction_valid;
    (* anyseq *) logic [31:0] instruction;
    (* anyseq *) logic provision_start_valid;
    (* anyseq *) logic [4:0] provision_addr;
    (* anyseq *) logic provision_abort;
    (* anyseq *) logic provision_byte_valid;
    (* anyseq *) logic [7:0] provision_share0_byte;
    (* anyseq *) logic [7:0] provision_share1_byte;
    (* anyseq *) logic random_byte_valid;
    (* anyseq *) logic [7:0] random_byte;

    logic instruction_ready;
    logic retire;
    logic provision_start_ready;
    logic provision_byte_ready;
    logic random_byte_ready;
    logic halted;
    logic fault;
    logic wipe_busy;
    logic wipe_done;
    logic [31:0] pc;
    logic [31:0] instruction_count;
    logic shell_clear;
    logic provision_clear;
    logic provision_active;
    logic [4:0] captured_provision_addr;
    logic [4:0] provision_share0_count;
    logic [4:0] provision_share1_count;
    logic provision_share0_valid;
    logic provision_share1_valid;
    logic [255:0] provision_share0_word;
    logic [255:0] provision_share1_word;
    logic [4:0] random_count;
    logic random_valid;
    logic [255:0] random_word;
    logic core_instruction_valid;
    logic core_provision_valid;
    logic provision_accept;
    logic provision_start_accept;

    c256_masked_fpga_shell dut (
        .clk_i(clk),
        .rst_ni(rst_n),
        .secure_wipe_i(secure_wipe),
        .instruction_valid_i(instruction_valid),
        .instruction_i(instruction),
        .instruction_ready_o(instruction_ready),
        .retire_o(retire),
        .provision_start_valid_i(provision_start_valid),
        .provision_start_ready_o(provision_start_ready),
        .provision_addr_i(provision_addr),
        .provision_abort_i(provision_abort),
        .provision_byte_valid_i(provision_byte_valid),
        .provision_byte_ready_o(provision_byte_ready),
        .provision_share0_byte_i(provision_share0_byte),
        .provision_share1_byte_i(provision_share1_byte),
        .random_byte_valid_i(random_byte_valid),
        .random_byte_ready_o(random_byte_ready),
        .random_byte_i(random_byte),
        .halted_o(halted),
        .fault_o(fault),
        .wipe_busy_o(wipe_busy),
        .wipe_done_o(wipe_done),
        .pc_o(pc),
        .instruction_count_o(instruction_count),
        .formal_shell_clear_o(shell_clear),
        .formal_provision_clear_o(provision_clear),
        .formal_provision_active_o(provision_active),
        .formal_provision_addr_o(captured_provision_addr),
        .formal_provision_share0_count_o(provision_share0_count),
        .formal_provision_share1_count_o(provision_share1_count),
        .formal_provision_share0_valid_o(provision_share0_valid),
        .formal_provision_share1_valid_o(provision_share1_valid),
        .formal_provision_share0_word_o(provision_share0_word),
        .formal_provision_share1_word_o(provision_share1_word),
        .formal_random_count_o(random_count),
        .formal_random_valid_o(random_valid),
        .formal_random_word_o(random_word),
        .formal_core_instruction_valid_o(core_instruction_valid),
        .formal_core_provision_valid_o(core_provision_valid),
        .formal_provision_start_accept_o(provision_start_accept),
        .formal_provision_accept_o(provision_accept)
    );

    always @($global_clock) begin
        clk <= !clk;
        formal_step <= formal_step + 1'b1;
        if (formal_step >= 1) begin
            rst_n <= 1'b1;
        end
        past_valid <= 1'b1;

        assert(provision_share0_count == provision_share1_count);
        assert(provision_share0_valid == provision_share1_valid);
        assert(
            core_provision_valid ==
            (provision_active && provision_share0_valid &&
             provision_share1_valid && !provision_clear)
        );
        assert(!(core_instruction_valid && core_provision_valid));
        assert(
            provision_start_accept ==
            (provision_start_valid && provision_start_ready)
        );
        if (instruction_ready) begin
            assert(!provision_active);
            assert(!provision_start_valid);
            assert(!provision_clear);
        end
        if (provision_byte_ready) begin
            assert(provision_active);
            assert(!provision_clear);
        end
        if (provision_share0_valid) begin
            assert(provision_active);
            assert(provision_share0_count == 0);
            assert(provision_share1_count == 0);
        end

        if (past_valid && rst_n && $past(rst_n) &&
            clk && !$past(clk)) begin
            if ($past(provision_clear)) begin
                assert(!provision_active);
                assert(captured_provision_addr == 0);
                assert(provision_share0_count == 0);
                assert(provision_share1_count == 0);
                assert(!provision_share0_valid);
                assert(!provision_share1_valid);
                assert(provision_share0_word == 0);
                assert(provision_share1_word == 0);
            end else if ($past(provision_start_accept)) begin
                assert(provision_active);
                assert(
                    captured_provision_addr == $past(provision_addr)
                );
            end else if ($past(provision_accept)) begin
                assert(!provision_active);
                assert(captured_provision_addr == 0);
                assert(!provision_share0_valid);
                assert(!provision_share1_valid);
                assert(provision_share0_word == 0);
                assert(provision_share1_word == 0);
            end else if ($past(provision_active)) begin
                assert(provision_active);
                assert($stable(captured_provision_addr));
            end

            if ($past(shell_clear)) begin
                assert(random_count == 0);
                assert(!random_valid);
                assert(random_word == 0);
            end
        end
    end

    wire _unused = &{1'b0, retire, random_byte_ready, halted, fault,
                     wipe_busy, wipe_done, pc, instruction_count,
                     instruction, provision_share0_byte,
                     provision_share1_byte, random_byte};
endmodule
