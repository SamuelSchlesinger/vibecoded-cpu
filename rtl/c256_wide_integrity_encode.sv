module c256_wide_integrity_encode (
    input  logic [255:0] data_i,
    output logic [55:0]  check_o
);
    genvar lane;
    generate
        for (lane = 0; lane < 8; lane = lane + 1) begin : generate_lane
            c256_integrity encode (
                .data_i(data_i[lane * 32 +: 32]),
                .check_o(check_o[lane * 7 +: 7])
            );
        end
    endgenerate
endmodule
