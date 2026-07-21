module c256_wide_integrity_check (
    input  logic [255:0] data_i,
    input  logic [55:0]  check_i,
    output logic         error_o
);
    logic [55:0] expected_check;

    c256_wide_integrity_encode encode (
        .data_i(data_i),
        .check_o(expected_check)
    );

    assign error_o = expected_check != check_i;
endmodule
