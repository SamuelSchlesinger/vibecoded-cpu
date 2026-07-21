module c256_integrity (
    input  logic [31:0] data_i,
    output logic [6:0]  check_o
);
    integer bit_index;

    function automatic logic [6:0] data_column(input logic [4:0] index);
        case (index)
            5'd0:  data_column = 7'h07;
            5'd1:  data_column = 7'h0b;
            5'd2:  data_column = 7'h0d;
            5'd3:  data_column = 7'h0e;
            5'd4:  data_column = 7'h13;
            5'd5:  data_column = 7'h15;
            5'd6:  data_column = 7'h16;
            5'd7:  data_column = 7'h19;
            5'd8:  data_column = 7'h1a;
            5'd9:  data_column = 7'h1c;
            5'd10: data_column = 7'h1f;
            5'd11: data_column = 7'h23;
            5'd12: data_column = 7'h25;
            5'd13: data_column = 7'h26;
            5'd14: data_column = 7'h29;
            5'd15: data_column = 7'h2a;
            5'd16: data_column = 7'h2c;
            5'd17: data_column = 7'h2f;
            5'd18: data_column = 7'h31;
            5'd19: data_column = 7'h32;
            5'd20: data_column = 7'h34;
            5'd21: data_column = 7'h37;
            5'd22: data_column = 7'h38;
            5'd23: data_column = 7'h3b;
            5'd24: data_column = 7'h3d;
            5'd25: data_column = 7'h3e;
            5'd26: data_column = 7'h43;
            5'd27: data_column = 7'h45;
            5'd28: data_column = 7'h46;
            5'd29: data_column = 7'h49;
            5'd30: data_column = 7'h4a;
            5'd31: data_column = 7'h4c;
        endcase
    endfunction

    always_comb begin
        check_o = 7'b0;
        for (bit_index = 0; bit_index < 32; bit_index = bit_index + 1) begin
            if (data_i[bit_index]) begin
                check_o = check_o ^ data_column(bit_index[4:0]);
            end
        end
    end
endmodule
