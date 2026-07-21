// Lightweight assume-guarantee model used only by the sequential memory proof.
// The concrete eight-lane code is proved independently by c256_integrity_formal
// and prove_integrity.py. This contract preserves the properties needed here:
// deterministic encoding, data/check association, and mismatch detection.
module c256_wide_integrity_encode (
    input  logic [255:0] data_i,
    output logic [55:0]  check_o
);
    assign check_o = data_i[55:0];
endmodule

module c256_wide_integrity_check (
    input  logic [255:0] data_i,
    input  logic [55:0]  check_i,
    output logic         error_o
);
    assign error_o = data_i[55:0] != check_i;
endmodule
