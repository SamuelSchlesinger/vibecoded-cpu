module c256_integrity_formal;
    (* anyconst *) logic [31:0] data;
    (* anyconst *) logic [38:0] corruption;
    logic [6:0] clean_check;
    logic [31:0] corrupted_data;
    logic [6:0] corrupted_check;
    logic [6:0] clean_syndrome;
    logic [6:0] corrupted_syndrome;
    logic clean_error;
    logic corrupted_error;
    logic [5:0] corruption_weight;
    integer bit_index;

    c256_integrity encode (
        .data_i(data),
        .check_o(clean_check)
    );

    assign corrupted_data = data ^ corruption[31:0];
    assign corrupted_check = clean_check ^ corruption[38:32];

    c256_integrity_check clean (
        .data_i(data),
        .check_i(clean_check),
        .syndrome_o(clean_syndrome),
        .error_o(clean_error)
    );

    c256_integrity_check corrupted (
        .data_i(corrupted_data),
        .check_i(corrupted_check),
        .syndrome_o(corrupted_syndrome),
        .error_o(corrupted_error)
    );

    always_comb begin
        corruption_weight = '0;
        for (bit_index = 0; bit_index < 39; bit_index = bit_index + 1) begin
            corruption_weight = corruption_weight + corruption[bit_index];
        end
        assume(corruption_weight >= 1 && corruption_weight <= 3);
        assert(!clean_error);
        assert(clean_syndrome == 7'b0);
        assert(corrupted_error);
        assert(corrupted_syndrome != 7'b0);
    end
endmodule
