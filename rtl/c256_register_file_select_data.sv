module c256_register_file_select_data (
    input  logic [1023:0] words_i,
    input  logic [4:0]    addr_i,
    output logic [31:0]   word_o
);
    logic [31:0] words [0:31];
    genvar word_index;

    generate
        for (word_index = 0; word_index < 32;
             word_index = word_index + 1) begin : unpack_words
            assign words[word_index] = words_i[word_index * 32 +: 32];
        end
    endgenerate

    assign word_o = words[addr_i];
endmodule
