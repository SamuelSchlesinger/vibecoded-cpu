module c256_integrity_check (
    input  logic [31:0] data_i,
    input  logic [6:0]  check_i,
    output logic [6:0]  syndrome_o,
    output logic        error_o
);
    logic [6:0] expected_check;

    c256_integrity encode (
        .data_i(data_i),
        .check_o(expected_check)
    );

    assign syndrome_o = expected_check ^ check_i;
    assign error_o = |syndrome_o;
endmodule
